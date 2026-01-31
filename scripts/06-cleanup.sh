#!/bin/bash
set -euo pipefail

CLUSTER_NAME="obs-lab"
CONTAINER_NAME="obs-lab-grafana"

echo "========================================="
echo "  Cleanup Observability Lab"
echo "========================================="
echo ""

# Stop and remove Grafana container
echo "[INFO] Stopping Grafana container..."
if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    docker stop "$CONTAINER_NAME" 2>/dev/null || true
    docker rm "$CONTAINER_NAME" 2>/dev/null || true
    echo "[OK] Grafana container removed."
else
    echo "[INFO] Grafana container not found, skipping."
fi

# Delete k3d cluster
echo ""
echo "[INFO] Deleting k3d cluster: $CLUSTER_NAME..."
if k3d cluster list | grep -q "$CLUSTER_NAME"; then
    k3d cluster delete "$CLUSTER_NAME"
    echo "[OK] Cluster deleted."
else
    echo "[INFO] Cluster not found, skipping."
fi

# Clean up Docker images (optional)
echo ""
read -p "Remove locally built Docker images? (y/N): " -r
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo "[INFO] Removing Docker images..."
    docker rmi svc-api:latest svc-worker:latest loadgen:latest 2>/dev/null || true
    echo "[OK] Images removed."
fi

echo ""
echo "========================================="
echo "  Cleanup Complete!"
echo "========================================="
