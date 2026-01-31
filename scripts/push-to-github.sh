#!/bin/bash
set -euo pipefail

#===============================================================================
# Script para subir o projeto para o GitHub
#===============================================================================
#
# Uso:
#   ./scripts/push-to-github.sh
#
# Pré-requisitos:
#   - Git instalado
#   - GitHub CLI (gh) instalado e autenticado, OU
#   - SSH key configurada para o GitHub
#
#===============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
REPO_NAME="k8s-observability-lab"
GITHUB_USER="thiagomoreirasantos"
GITHUB_URL="https://github.com/${GITHUB_USER}/${REPO_NAME}.git"
GITHUB_SSH="git@github.com:${GITHUB_USER}/${REPO_NAME}.git"

# Cores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_header() {
    echo ""
    echo -e "${BLUE}═══════════════════════════════════════════════════════════════${NC}"
    echo -e "${BLUE}  $1${NC}"
    echo -e "${BLUE}═══════════════════════════════════════════════════════════════${NC}"
    echo ""
}

print_status() {
    echo -e "${GREEN}[✓]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[!]${NC} $1"
}

print_error() {
    echo -e "${RED}[✗]${NC} $1"
}

cd "$PROJECT_DIR"

print_header "SUBINDO PROJETO PARA O GITHUB"

echo "Repositório: ${GITHUB_URL}"
echo "Diretório:   ${PROJECT_DIR}"
echo ""

#-------------------------------------------------------------------------------
# Verificar pré-requisitos
#-------------------------------------------------------------------------------
print_header "Verificando pré-requisitos"

if ! command -v git &> /dev/null; then
    print_error "Git não está instalado!"
    echo "Instale com: sudo apt install git"
    exit 1
fi
print_status "Git instalado: $(git --version)"

# Verificar se gh está instalado (opcional, mas útil para criar repo)
if command -v gh &> /dev/null; then
    print_status "GitHub CLI instalado: $(gh --version | head -1)"
    GH_AVAILABLE=true
else
    print_warning "GitHub CLI (gh) não instalado - será usado git diretamente"
    GH_AVAILABLE=false
fi

#-------------------------------------------------------------------------------
# Criar .gitignore se não existir
#-------------------------------------------------------------------------------
if [ ! -f ".gitignore" ]; then
    print_header "Criando .gitignore"

    cat > .gitignore << 'EOF'
# Binários e builds
bin/
obj/
*.exe
*.dll
*.so
*.dylib

# .NET
*.user
*.userosscache
*.sln.docstates
.vs/
*.nupkg
project.lock.json

# IDEs
.idea/
.vscode/
*.swp
*.swo
*~

# OS
.DS_Store
Thumbs.db

# Logs
*.log
logs/

# Temporários
tmp/
temp/
*.tmp

# Docker
.docker/

# Kubernetes secrets (nunca commitar!)
*-secret.yaml
*.secret.yaml
secrets/

# Arquivos de ambiente
.env
.env.local
.env.*.local

# Arquivos grandes do histórico de conversas (opcional)
# audit/historico.md
EOF

    print_status ".gitignore criado"
else
    print_status ".gitignore já existe"
fi

#-------------------------------------------------------------------------------
# Inicializar repositório Git
#-------------------------------------------------------------------------------
print_header "Inicializando repositório Git"

if [ -d ".git" ]; then
    print_status "Repositório Git já inicializado"
else
    git init
    print_status "Repositório Git inicializado"
fi

# Configurar branch principal como 'main'
git branch -M main 2>/dev/null || true
print_status "Branch principal: main"

#-------------------------------------------------------------------------------
# Adicionar arquivos
#-------------------------------------------------------------------------------
print_header "Adicionando arquivos"

# Mostrar o que será adicionado
echo "Arquivos a serem adicionados:"
git status --short

echo ""
read -p "Continuar com o commit? (Y/n): " -r
if [[ ! $REPLY =~ ^[Yy]?$ ]]; then
    echo "Cancelado."
    exit 0
fi

git add .
print_status "Arquivos adicionados ao staging"

#-------------------------------------------------------------------------------
# Fazer commit
#-------------------------------------------------------------------------------
print_header "Criando commit"

# Verificar se há algo para commitar
if git diff --cached --quiet; then
    print_warning "Nenhuma mudança para commitar"
else
    git commit -m "$(cat <<'EOF'
feat: Laboratório de Observabilidade Kubernetes

Projeto completo de observabilidade local com:

Aplicações:
- svc-api: API .NET com endpoints /health, /orders, /checkout, /metrics
- svc-worker: Worker .NET que processa jobs e expõe métricas
- loadgen: Gerador de carga para simular tráfego

Infraestrutura:
- Cluster k3d local
- Prometheus + Alertmanager via kube-prometheus-stack
- Grafana via Docker com dashboards provisionados
- ServiceMonitors para coleta de métricas
- Alertas configurados (High5xxRate, HighLatencyP95, etc.)

Scripts de automação:
- 00-prereqs-check.sh: Verifica pré-requisitos
- 01-cluster-create-k3d.sh: Cria cluster
- 02-build-images.sh: Build das imagens
- 03-deploy-all.sh: Deploy completo
- 04-port-forward-prometheus.sh: Acesso ao Prometheus
- 05-run-grafana-docker.sh: Inicia Grafana
- 06-cleanup.sh: Limpeza
- run-all.sh: Script master que executa tudo

Documentação:
- README.md com instruções completas
EOF
)"
    print_status "Commit criado"
fi

#-------------------------------------------------------------------------------
# Criar repositório no GitHub (se gh disponível)
#-------------------------------------------------------------------------------
print_header "Configurando repositório remoto"

if [ "$GH_AVAILABLE" = true ]; then
    echo "Verificando se o repositório existe no GitHub..."

    if gh repo view "${GITHUB_USER}/${REPO_NAME}" &>/dev/null; then
        print_status "Repositório já existe no GitHub"
    else
        print_warning "Repositório não encontrado no GitHub"
        echo ""
        read -p "Criar repositório '${REPO_NAME}' no GitHub? (Y/n): " -r
        if [[ $REPLY =~ ^[Yy]?$ ]]; then
            gh repo create "${REPO_NAME}" --public --description "Laboratório de Observabilidade Kubernetes com Prometheus, Grafana e aplicações .NET" --source=. --remote=origin
            print_status "Repositório criado no GitHub"
        else
            print_warning "Repositório não criado. Configure manualmente."
        fi
    fi
fi

# Verificar se remote já está configurado
if git remote get-url origin &>/dev/null; then
    CURRENT_REMOTE=$(git remote get-url origin)
    print_status "Remote 'origin' já configurado: $CURRENT_REMOTE"

    if [ "$CURRENT_REMOTE" != "$GITHUB_URL" ] && [ "$CURRENT_REMOTE" != "$GITHUB_SSH" ]; then
        print_warning "URL do remote é diferente do esperado"
        read -p "Atualizar para ${GITHUB_SSH}? (y/N): " -r
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            git remote set-url origin "$GITHUB_SSH"
            print_status "Remote atualizado"
        fi
    fi
else
    # Tentar SSH primeiro, fallback para HTTPS
    echo "Configurando remote 'origin'..."
    echo ""
    echo "Escolha o método de autenticação:"
    echo "  1) SSH (recomendado se você tem SSH key configurada)"
    echo "  2) HTTPS (usa token ou senha)"
    echo ""
    read -p "Opção [1]: " -r AUTH_METHOD

    if [ "$AUTH_METHOD" = "2" ]; then
        git remote add origin "$GITHUB_URL"
        print_status "Remote configurado (HTTPS): $GITHUB_URL"
    else
        git remote add origin "$GITHUB_SSH"
        print_status "Remote configurado (SSH): $GITHUB_SSH"
    fi
fi

#-------------------------------------------------------------------------------
# Push para o GitHub
#-------------------------------------------------------------------------------
print_header "Enviando para o GitHub"

echo "Enviando branch 'main' para origin..."
echo ""

if git push -u origin main; then
    print_status "Push realizado com sucesso!"
else
    print_error "Falha no push"
    echo ""
    echo "Possíveis soluções:"
    echo ""
    echo "1. Se o repositório não existe, crie-o primeiro:"
    echo "   gh repo create ${REPO_NAME} --public"
    echo ""
    echo "2. Se está usando HTTPS, configure o token:"
    echo "   gh auth login"
    echo ""
    echo "3. Se está usando SSH, verifique sua chave:"
    echo "   ssh -T git@github.com"
    echo ""
    exit 1
fi

#-------------------------------------------------------------------------------
# Resumo final
#-------------------------------------------------------------------------------
print_header "CONCLUÍDO!"

echo -e "${GREEN}Seu projeto está no GitHub:${NC}"
echo ""
echo "  https://github.com/${GITHUB_USER}/${REPO_NAME}"
echo ""
echo "Clone em outra máquina:"
echo "  git clone ${GITHUB_SSH}"
echo ""
echo "Ou via HTTPS:"
echo "  git clone ${GITHUB_URL}"
echo ""
