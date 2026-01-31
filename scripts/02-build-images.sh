#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

echo "========================================="
echo "  Building Docker Images"
echo "========================================="
echo ""

cd "$PROJECT_DIR"

# Build svc-api
echo "[INFO] Building svc-api..."
docker build -t svc-api:latest ./svc-api

# Build svc-worker
echo ""
echo "[INFO] Building svc-worker..."
docker build -t svc-worker:latest ./svc-worker

# Build loadgen
echo ""
echo "[INFO] Building loadgen..."
docker build -t loadgen:latest ./loadgen

echo ""
echo "[INFO] Built images:"
docker images | grep -E "^(svc-api|svc-worker|loadgen)"

echo ""
echo "========================================="
echo "  Images Built Successfully!"
echo "========================================="
echo ""
echo "Next step: ./scripts/03-deploy-all.sh"
