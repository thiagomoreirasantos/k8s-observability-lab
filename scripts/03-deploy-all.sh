#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
CLUSTER_NAME="obs-lab"

echo "========================================="
echo "  Deploying Observability Lab"
echo "========================================="
echo ""

cd "$PROJECT_DIR"

# Step 1: Import images to k3d
echo "[INFO] Step 1/6: Importing Docker images to k3d..."
k3d image import svc-api:latest svc-worker:latest loadgen:latest -c "$CLUSTER_NAME"

# Step 2: Create namespaces
echo ""
echo "[INFO] Step 2/6: Creating namespaces..."
kubectl apply -f deploy/namespaces.yaml

# Step 3: Add Prometheus Helm repo and install kube-prometheus-stack
echo ""
echo "[INFO] Step 3/6: Installing kube-prometheus-stack via Helm..."
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts 2>/dev/null || true
helm repo update

helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
    --namespace monitoring \
    --create-namespace \
    --values deploy/monitoring-values.yaml \
    --wait \
    --timeout 10m

# Step 4: Deploy applications
echo ""
echo "[INFO] Step 4/6: Deploying applications..."
kubectl apply -f deploy/apps.yaml

# Step 5: Apply ServiceMonitors
echo ""
echo "[INFO] Step 5/6: Applying ServiceMonitors..."
kubectl apply -f deploy/servicemonitors.yaml

# Step 6: Apply alert rules
echo ""
echo "[INFO] Step 6/6: Applying alert rules..."
kubectl apply -f deploy/alerts.yaml

# Wait for pods to be ready
echo ""
echo "[INFO] Waiting for pods to be ready..."

echo "[INFO] Waiting for monitoring namespace pods..."
kubectl wait --for=condition=Ready pods --all -n monitoring --timeout=300s || true

echo "[INFO] Waiting for obs-lab namespace pods..."
kubectl wait --for=condition=Ready pods --all -n obs-lab --timeout=120s || true

# Show status
echo ""
echo "========================================="
echo "  Deployment Status"
echo "========================================="

echo ""
echo "Monitoring namespace:"
kubectl get pods -n monitoring

echo ""
echo "Obs-lab namespace:"
kubectl get pods -n obs-lab

echo ""
echo "========================================="
echo "  Deployment Complete!"
echo "========================================="
echo ""
echo "To discover the Prometheus service name:"
echo "  kubectl get svc -n monitoring | grep prometheus"
echo ""
echo "Next steps:"
echo "  1. ./scripts/04-port-forward-prometheus.sh"
echo "  2. ./scripts/05-run-grafana-docker.sh"
