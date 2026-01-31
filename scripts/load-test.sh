#!/bin/bash
set -euo pipefail

echo "========================================="
echo "  Load Test - Trigger Alerts"
echo "========================================="
echo ""

# Get svc-api endpoint
SVC_API_POD=$(kubectl get pods -n obs-lab -l app=svc-api -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")

if [ -z "$SVC_API_POD" ]; then
    echo "[ERROR] svc-api pod not found. Is the application deployed?"
    exit 1
fi

echo "[INFO] Found svc-api pod: $SVC_API_POD"
echo ""

# Port-forward svc-api in background
echo "[INFO] Starting port-forward to svc-api on localhost:8080..."
kubectl port-forward "svc/svc-api" 8080:8080 -n obs-lab &
PF_PID=$!
trap "kill $PF_PID 2>/dev/null" EXIT

sleep 3

echo ""
echo "========================================="
echo "  Phase 1: Normal Traffic"
echo "========================================="
echo "[INFO] Generating normal traffic for 30 seconds..."

for i in $(seq 1 30); do
    curl -s -o /dev/null http://localhost:8080/health
    curl -s -o /dev/null http://localhost:8080/orders
    echo -n "."
    sleep 1
done
echo ""

echo ""
echo "========================================="
echo "  Phase 2: High Latency Traffic"
echo "========================================="
echo "[INFO] Generating high latency requests..."

for i in $(seq 1 20); do
    # Random latency between 1-3 seconds
    LATENCY=$((1000 + RANDOM % 2000))
    curl -s -o /dev/null "http://localhost:8080/checkout?sleepMs=$LATENCY" &
    echo -n "L"
done
wait
echo ""

echo ""
echo "========================================="
echo "  Phase 3: Error Traffic (Trigger Alert)"
echo "========================================="
echo "[INFO] Generating error requests for 2 minutes to trigger High5xxRate alert..."
echo "[INFO] This will generate 500 errors at high rate..."

END_TIME=$((SECONDS + 120))
ERROR_COUNT=0

while [ $SECONDS -lt $END_TIME ]; do
    # Send 5 error requests in parallel
    for j in $(seq 1 5); do
        curl -s -o /dev/null "http://localhost:8080/checkout?fail=true" &
    done
    wait
    ERROR_COUNT=$((ERROR_COUNT + 5))
    echo -ne "\rErrors sent: $ERROR_COUNT"
    sleep 0.5
done

echo ""
echo ""
echo "========================================="
echo "  Load Test Complete!"
echo "========================================="
echo ""
echo "Total errors generated: $ERROR_COUNT"
echo ""
echo "Check alerts in:"
echo "  - Prometheus: http://localhost:9090/alerts"
echo "  - Alertmanager: Run kubectl port-forward svc/alertmanager-operated 9093:9093 -n monitoring"
echo ""
echo "Expected alerts to fire:"
echo "  - High5xxRate (should fire after ~5 minutes of sustained errors)"
echo "  - HighLatencyP95 (may fire due to latency phase)"
