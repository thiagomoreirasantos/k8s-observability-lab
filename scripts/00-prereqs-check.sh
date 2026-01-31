#!/bin/bash
set -euo pipefail

echo "========================================="
echo "  Checking Prerequisites for Obs Lab"
echo "========================================="
echo ""

MISSING=()

# Check Docker
if command -v docker &> /dev/null; then
    DOCKER_VERSION=$(docker --version | awk '{print $3}' | tr -d ',')
    echo "[OK] Docker: $DOCKER_VERSION"
else
    echo "[MISSING] Docker"
    MISSING+=("docker")
fi

# Check kubectl
if command -v kubectl &> /dev/null; then
    KUBECTL_VERSION=$(kubectl version --client -o json 2>/dev/null | grep -o '"gitVersion": "[^"]*"' | head -1 | cut -d'"' -f4)
    echo "[OK] kubectl: $KUBECTL_VERSION"
else
    echo "[MISSING] kubectl"
    MISSING+=("kubectl")
fi

# Check Helm
if command -v helm &> /dev/null; then
    HELM_VERSION=$(helm version --short 2>/dev/null | head -1)
    echo "[OK] Helm: $HELM_VERSION"
else
    echo "[MISSING] Helm"
    MISSING+=("helm")
fi

# Check k3d
if command -v k3d &> /dev/null; then
    K3D_VERSION=$(k3d version | head -1 | awk '{print $3}')
    echo "[OK] k3d: $K3D_VERSION"
else
    echo "[MISSING] k3d"
    MISSING+=("k3d")
fi

echo ""

if [ ${#MISSING[@]} -gt 0 ]; then
    echo "========================================="
    echo "  Missing Prerequisites"
    echo "========================================="
    echo ""
    echo "Install the missing tools before continuing:"
    echo ""

    for tool in "${MISSING[@]}"; do
        case $tool in
            docker)
                echo "Docker:"
                echo "  curl -fsSL https://get.docker.com | sh"
                echo "  sudo usermod -aG docker \$USER"
                echo "  # Log out and back in for group changes to take effect"
                echo ""
                ;;
            kubectl)
                echo "kubectl:"
                echo "  curl -LO \"https://dl.k8s.io/release/\$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl\""
                echo "  sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl"
                echo ""
                ;;
            helm)
                echo "Helm:"
                echo "  curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash"
                echo ""
                ;;
            k3d)
                echo "k3d:"
                echo "  curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash"
                echo ""
                ;;
        esac
    done

    exit 1
else
    echo "========================================="
    echo "  All Prerequisites Met!"
    echo "========================================="
    echo ""
    echo "You can proceed with: ./scripts/01-cluster-create-k3d.sh"
fi
