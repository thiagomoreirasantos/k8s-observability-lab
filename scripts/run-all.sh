#!/bin/bash
set -euo pipefail

#===============================================================================
# Script Master - Executa todos os scripts em sequência
#===============================================================================
#
# Este script automatiza todo o processo de setup do laboratório de
# observabilidade, executando cada etapa na ordem correta.
#
# Uso:
#   ./scripts/run-all.sh [opções]
#
# Opções:
#   --skip-prereqs    Pula a verificação de pré-requisitos
#   --skip-grafana    Não inicia o Grafana automaticamente
#   --with-loadtest   Executa o load test ao final
#   --cleanup         Executa o cleanup em vez do setup
#   --help            Mostra esta ajuda
#
#===============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Flags
SKIP_PREREQS=false
SKIP_GRAFANA=false
WITH_LOADTEST=false
DO_CLEANUP=false

# Parse argumentos
while [[ $# -gt 0 ]]; do
    case $1 in
        --skip-prereqs)
            SKIP_PREREQS=true
            shift
            ;;
        --skip-grafana)
            SKIP_GRAFANA=true
            shift
            ;;
        --with-loadtest)
            WITH_LOADTEST=true
            shift
            ;;
        --cleanup)
            DO_CLEANUP=true
            shift
            ;;
        --help|-h)
            head -25 "$0" | tail -20
            exit 0
            ;;
        *)
            echo -e "${RED}Opção desconhecida: $1${NC}"
            echo "Use --help para ver as opções disponíveis"
            exit 1
            ;;
    esac
done

# Função para imprimir headers
print_header() {
    echo ""
    echo -e "${BLUE}╔════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║${NC} $1"
    echo -e "${BLUE}╚════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

# Função para imprimir status
print_status() {
    echo -e "${GREEN}[✓]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[!]${NC} $1"
}

print_error() {
    echo -e "${RED}[✗]${NC} $1"
}

# Função para executar um script com tratamento de erro
run_script() {
    local script=$1
    local description=$2

    print_header "$description"

    if [ -x "$script" ]; then
        if "$script"; then
            print_status "Concluído: $description"
            return 0
        else
            print_error "Falhou: $description"
            return 1
        fi
    else
        print_error "Script não encontrado ou não executável: $script"
        return 1
    fi
}

# Função para limpar port-forwards antigos
cleanup_port_forwards() {
    print_warning "Limpando port-forwards antigos..."
    pkill -f "kubectl port-forward" 2>/dev/null || true
    sleep 1
}

#===============================================================================
# MODO CLEANUP
#===============================================================================
if [ "$DO_CLEANUP" = true ]; then
    print_header "MODO CLEANUP - Removendo laboratório"

    cleanup_port_forwards

    run_script "$SCRIPT_DIR/06-cleanup.sh" "Limpeza do ambiente"

    print_header "CLEANUP CONCLUÍDO"
    exit 0
fi

#===============================================================================
# MODO SETUP (padrão)
#===============================================================================

print_header "LABORATÓRIO DE OBSERVABILIDADE KUBERNETES"
echo "Este script vai executar todos os passos automaticamente."
echo ""
echo "Opções ativas:"
echo "  - Pular pré-requisitos: $SKIP_PREREQS"
echo "  - Pular Grafana: $SKIP_GRAFANA"
echo "  - Executar load test: $WITH_LOADTEST"
echo ""

# Confirmação
read -p "Continuar? (Y/n): " -r
if [[ ! $REPLY =~ ^[Yy]?$ ]]; then
    echo "Cancelado."
    exit 0
fi

#-------------------------------------------------------------------------------
# Etapa 1: Verificar pré-requisitos
#-------------------------------------------------------------------------------
if [ "$SKIP_PREREQS" = false ]; then
    run_script "$SCRIPT_DIR/00-prereqs-check.sh" "Etapa 1/6: Verificando pré-requisitos"
else
    print_warning "Pulando verificação de pré-requisitos (--skip-prereqs)"
fi

#-------------------------------------------------------------------------------
# Etapa 2: Criar cluster k3d
#-------------------------------------------------------------------------------
run_script "$SCRIPT_DIR/01-cluster-create-k3d.sh" "Etapa 2/6: Criando cluster Kubernetes"

#-------------------------------------------------------------------------------
# Etapa 3: Build das imagens Docker
#-------------------------------------------------------------------------------
run_script "$SCRIPT_DIR/02-build-images.sh" "Etapa 3/6: Construindo imagens Docker"

#-------------------------------------------------------------------------------
# Etapa 4: Deploy de tudo
#-------------------------------------------------------------------------------
run_script "$SCRIPT_DIR/03-deploy-all.sh" "Etapa 4/6: Fazendo deploy das aplicações"

#-------------------------------------------------------------------------------
# Etapa 5: Port-forward do Prometheus (em background)
#-------------------------------------------------------------------------------
print_header "Etapa 5/6: Iniciando port-forward do Prometheus"

cleanup_port_forwards

# Descobrir o serviço do Prometheus
PROMETHEUS_SVC=$(kubectl get svc -n monitoring -o jsonpath='{.items[*].metadata.name}' | tr ' ' '\n' | grep -E "^kube-prometheus-stack-prometheus$" | head -1 || echo "")

if [ -z "$PROMETHEUS_SVC" ]; then
    # Fallback
    PROMETHEUS_SVC=$(kubectl get svc -n monitoring -o json | jq -r '.items[] | select(.spec.ports[].port == 9090) | select(.metadata.name | contains("prometheus")) | .metadata.name' | grep -v operated | head -1 || echo "")
fi

if [ -n "$PROMETHEUS_SVC" ]; then
    echo "Iniciando port-forward para $PROMETHEUS_SVC em background..."
    kubectl port-forward "svc/$PROMETHEUS_SVC" 9090:9090 -n monitoring &
    PF_PROMETHEUS_PID=$!
    echo "PID do port-forward: $PF_PROMETHEUS_PID"
    sleep 3

    # Verificar se está funcionando
    if curl -s --connect-timeout 5 http://localhost:9090/-/healthy > /dev/null 2>&1; then
        print_status "Prometheus acessível em http://localhost:9090"
    else
        print_warning "Prometheus pode ainda estar iniciando..."
    fi
else
    print_error "Não foi possível descobrir o serviço do Prometheus"
fi

#-------------------------------------------------------------------------------
# Etapa 6: Iniciar Grafana
#-------------------------------------------------------------------------------
if [ "$SKIP_GRAFANA" = false ]; then
    run_script "$SCRIPT_DIR/05-run-grafana-docker.sh" "Etapa 6/6: Iniciando Grafana"
else
    print_warning "Pulando Grafana (--skip-grafana)"
fi

#-------------------------------------------------------------------------------
# Load Test (opcional)
#-------------------------------------------------------------------------------
if [ "$WITH_LOADTEST" = true ]; then
    print_header "BÔNUS: Executando Load Test"
    run_script "$SCRIPT_DIR/load-test.sh" "Gerando tráfego de teste"
fi

#===============================================================================
# RESUMO FINAL
#===============================================================================
print_header "SETUP CONCLUÍDO COM SUCESSO!"

echo -e "${GREEN}Serviços disponíveis:${NC}"
echo ""
echo "  Prometheus:    http://localhost:9090"
echo "  Grafana:       http://localhost:3000  (admin/admin)"
echo ""
echo -e "${YELLOW}Próximos passos sugeridos:${NC}"
echo ""
echo "  1. Verifique os targets no Prometheus:"
echo "     http://localhost:9090/targets"
echo ""
echo "  2. Explore os dashboards no Grafana:"
echo "     - Kubernetes Overview"
echo "     - svc-api Dashboard"
echo "     - svc-worker Dashboard"
echo ""
echo "  3. Gere tráfego para ver métricas:"
echo "     ./scripts/load-test.sh"
echo ""
echo "  4. Para limpar tudo quando terminar:"
echo "     ./scripts/run-all.sh --cleanup"
echo ""
echo -e "${BLUE}═══════════════════════════════════════════════════════════════════${NC}"
echo ""

# Manter o script rodando para manter o port-forward ativo
if [ -n "${PF_PROMETHEUS_PID:-}" ]; then
    echo -e "${YELLOW}NOTA: O port-forward do Prometheus está rodando em background (PID: $PF_PROMETHEUS_PID)${NC}"
    echo "      Para parar, execute: kill $PF_PROMETHEUS_PID"
    echo ""
fi
