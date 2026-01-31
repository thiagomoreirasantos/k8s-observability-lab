#!/bin/bash
set -euo pipefail

# Configuration via environment variables
TARGET_BASE_URL="${TARGET_BASE_URL:-http://svc-api.obs-lab.svc.cluster.local:8080}"
SLEEP_BETWEEN_REQUESTS_MS="${SLEEP_BETWEEN_REQUESTS_MS:-500}"
ERROR_RATE_PERCENT="${ERROR_RATE_PERCENT:-10}"
LATENCY_RATE_PERCENT="${LATENCY_RATE_PERCENT:-20}"

echo "=== Load Generator Started ==="
echo "Target: $TARGET_BASE_URL"
echo "Sleep between requests: ${SLEEP_BETWEEN_REQUESTS_MS}ms"
echo "Error rate: ${ERROR_RATE_PERCENT}%"
echo "Latency rate: ${LATENCY_RATE_PERCENT}%"
echo "=============================="

request_count=0

while true; do
    request_count=$((request_count + 1))
    random_value=$((RANDOM % 100))

    if [ "$random_value" -lt "$ERROR_RATE_PERCENT" ]; then
        # Generate error request
        echo "[#$request_count] Sending error request..."
        curl -s -o /dev/null -w "Status: %{http_code}, Time: %{time_total}s\n" \
            "${TARGET_BASE_URL}/checkout?fail=true" || true

    elif [ "$random_value" -lt "$((ERROR_RATE_PERCENT + LATENCY_RATE_PERCENT))" ]; then
        # Generate high latency request
        sleep_ms=$((500 + RANDOM % 2000))
        echo "[#$request_count] Sending latency request (${sleep_ms}ms)..."
        curl -s -o /dev/null -w "Status: %{http_code}, Time: %{time_total}s\n" \
            "${TARGET_BASE_URL}/checkout?sleepMs=${sleep_ms}" || true

    else
        # Normal traffic
        endpoint=$((RANDOM % 3))
        case $endpoint in
            0)
                echo "[#$request_count] GET /health..."
                curl -s -o /dev/null -w "Status: %{http_code}, Time: %{time_total}s\n" \
                    "${TARGET_BASE_URL}/health" || true
                ;;
            1)
                echo "[#$request_count] GET /orders..."
                curl -s -o /dev/null -w "Status: %{http_code}, Time: %{time_total}s\n" \
                    "${TARGET_BASE_URL}/orders" || true
                ;;
            2)
                echo "[#$request_count] GET /checkout (normal)..."
                curl -s -o /dev/null -w "Status: %{http_code}, Time: %{time_total}s\n" \
                    "${TARGET_BASE_URL}/checkout" || true
                ;;
        esac
    fi

    # Sleep between requests
    sleep_seconds=$(echo "scale=3; $SLEEP_BETWEEN_REQUESTS_MS / 1000" | bc)
    sleep "$sleep_seconds"
done
