#!/bin/bash
set -euo pipefail

echo "========================================="
echo "  Port-Forward Prometheus"
echo "========================================="
echo ""

# Discover the Prometheus service name (kube-prometheus-stack naming convention)
echo "[INFO] Discovering Prometheus service..."
PROMETHEUS_SVC=$(kubectl get svc -n monitoring -o jsonpath='{.items[*].metadata.name}' | tr ' ' '\n' | grep -E "^kube-prometheus-stack-prometheus$" | head -1 || echo "")

if [ -z "$PROMETHEUS_SVC" ]; then
    # Fallback: try to find any service with prometheus in name and port 9090
    PROMETHEUS_SVC=$(kubectl get svc -n monitoring -o json | jq -r '.items[] | select(.spec.ports[].port == 9090) | select(.metadata.name | contains("prometheus")) | .metadata.name' | grep -v operated | head -1 || echo "")
fi

if [ -z "$PROMETHEUS_SVC" ]; then
    echo "[WARN] Could not auto-discover Prometheus service."
    echo ""
    echo "Available services in monitoring namespace:"
    kubectl get svc -n monitoring
    echo ""
    echo "Try running manually:"
    echo "  kubectl port-forward svc/kube-prometheus-stack-prometheus 9090:9090 -n monitoring"
    exit 1
fi

echo "[INFO] Found Prometheus service: $PROMETHEUS_SVC"
echo ""
echo "[INFO] Starting port-forward on localhost:9090..."
echo "[INFO] Press Ctrl+C to stop"
echo ""
echo "Access Prometheus at: http://localhost:9090"
echo ""

kubectl port-forward "svc/$PROMETHEUS_SVC" 9090:9090 -n monitoring
