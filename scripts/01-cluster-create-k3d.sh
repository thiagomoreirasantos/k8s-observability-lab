#!/bin/bash
set -euo pipefail

CLUSTER_NAME="obs-lab"

echo "========================================="
echo "  Creating k3d Cluster: $CLUSTER_NAME"
echo "========================================="
echo ""

# Check if cluster already exists
if k3d cluster list | grep -q "$CLUSTER_NAME"; then
    echo "[INFO] Cluster '$CLUSTER_NAME' already exists."
    read -p "Delete and recreate? (y/N): " -r
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo "[INFO] Deleting existing cluster..."
        k3d cluster delete "$CLUSTER_NAME"
    else
        echo "[INFO] Keeping existing cluster."
        exit 0
    fi
fi

echo "[INFO] Creating k3d cluster..."

k3d cluster create "$CLUSTER_NAME" \
    --agents 2 \
    --port "8080:80@loadbalancer" \
    --port "9090:9090@loadbalancer" \
    --port "9093:9093@loadbalancer" \
    --port "3000:3000@loadbalancer" \
    --k3s-arg "--disable=traefik@server:0" \
    --wait

echo ""
echo "[INFO] Waiting for nodes to be ready..."
kubectl wait --for=condition=Ready nodes --all --timeout=120s

echo ""
echo "[INFO] Cluster nodes:"
kubectl get nodes -o wide

echo ""
echo "========================================="
echo "  Cluster Created Successfully!"
echo "========================================="
echo ""
echo "Next step: ./scripts/02-build-images.sh"
