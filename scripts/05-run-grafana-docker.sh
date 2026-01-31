#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
CONTAINER_NAME="obs-lab-grafana"

echo "========================================="
echo "  Running Grafana via Docker"
echo "========================================="
echo ""

# Check if container already exists
if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo "[INFO] Container '$CONTAINER_NAME' already exists."

    if docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
        echo "[INFO] Container is already running."
        echo ""
        echo "Access Grafana at: http://localhost:3000"
        echo "Default credentials: admin / admin"
        exit 0
    else
        echo "[INFO] Starting existing container..."
        docker start "$CONTAINER_NAME"
        echo ""
        echo "Access Grafana at: http://localhost:3000"
        echo "Default credentials: admin / admin"
        exit 0
    fi
fi

echo "[INFO] Starting Grafana container..."

# Note: Using --network host so Grafana can access localhost:9090 (Prometheus port-forward)
docker run -d \
    --name "$CONTAINER_NAME" \
    --network host \
    -e GF_SECURITY_ADMIN_USER=admin \
    -e GF_SECURITY_ADMIN_PASSWORD=admin \
    -e GF_AUTH_ANONYMOUS_ENABLED=false \
    -v "$PROJECT_DIR/grafana/provisioning/datasources.yaml:/etc/grafana/provisioning/datasources/datasources.yaml:ro" \
    -v "$PROJECT_DIR/grafana/provisioning/dashboards.yaml:/etc/grafana/provisioning/dashboards/default.yaml:ro" \
    -v "$PROJECT_DIR/grafana/dashboards:/var/lib/grafana/dashboards:ro" \
    grafana/grafana:latest

echo ""
echo "[INFO] Waiting for Grafana to start..."
sleep 5

# Check if Grafana is running
if curl -s http://localhost:3000/api/health | grep -q "ok"; then
    echo "[OK] Grafana is running!"
else
    echo "[WARN] Grafana may still be starting. Check with: docker logs $CONTAINER_NAME"
fi

echo ""
echo "========================================="
echo "  Grafana Started Successfully!"
echo "========================================="
echo ""
echo "Access Grafana at: http://localhost:3000"
echo "Default credentials: admin / admin"
echo ""
echo "Pre-configured dashboards:"
echo "  - Kubernetes Overview"
echo "  - svc-api Dashboard"
echo "  - svc-worker Dashboard"
echo ""
echo "IMPORTANT: Make sure Prometheus port-forward is running!"
echo "  ./scripts/04-port-forward-prometheus.sh"
