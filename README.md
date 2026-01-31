# K8s Observability Lab

Laboratório de observabilidade Kubernetes local usando k3d, Prometheus, Alertmanager e Grafana.

## O que é o projeto

Um ambiente de laboratório para aprender e experimentar com observabilidade em Kubernetes:
- **svc-api**: Minimal API .NET com endpoints REST e métricas Prometheus
- **svc-worker**: Worker .NET que processa jobs em background com métricas
- **loadgen**: Gerador de carga para simular tráfego, latência e erros
- **Prometheus + Alertmanager**: Coleta de métricas e alertas (via kube-prometheus-stack)
- **Grafana**: Dashboards de visualização (executado via Docker no host)

## Arquitetura

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           k3d Cluster (obs-lab)                          │
│                                                                          │
│  ┌─────────────────────────────────────────────────────────────────┐    │
│  │                    Namespace: obs-lab                            │    │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐              │    │
│  │  │  svc-api    │  │  svc-api    │  │  svc-worker │              │    │
│  │  │  (replica 1)│  │  (replica 2)│  │             │              │    │
│  │  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘              │    │
│  │         │                │                │                      │    │
│  │         └────────────────┼────────────────┘                      │    │
│  │                          │                                       │    │
│  │                   ┌──────┴──────┐                                │    │
│  │                   │   loadgen   │                                │    │
│  │                   └─────────────┘                                │    │
│  └─────────────────────────────────────────────────────────────────┘    │
│                                                                          │
│  ┌─────────────────────────────────────────────────────────────────┐    │
│  │                    Namespace: monitoring                         │    │
│  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────────────────┐  │    │
│  │  │ Prometheus  │──│Alertmanager │  │  ServiceMonitors        │  │    │
│  │  │             │  │             │  │  - svc-api              │  │    │
│  │  │   :9090     │  │   :9093     │  │  - svc-worker           │  │    │
│  │  └──────┬──────┘  └─────────────┘  └─────────────────────────┘  │    │
│  │         │                                                        │    │
│  │         │ scrape /metrics                                        │    │
│  │         └────────────────────────────────────────────────────────┼────┼─┐
│  └─────────────────────────────────────────────────────────────────┘    │ │
└─────────────────────────────────────────────────────────────────────────┘ │
                                                                            │
┌─────────────────────────────────────────────────────────────────────────┐ │
│                        Host Ubuntu (--network host)                      │ │
│  ┌─────────────────────────────────────────────────────────────────┐    │ │
│  │                     Grafana (Docker)                             │    │ │
│  │                         :3000                                    │◄───┼─┘
│  │                                                                  │    │
│  │   Datasource: http://localhost:9090 (port-forward)               │    │
│  └─────────────────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────────────────┘
```

## Pré-requisitos

- Docker
- kubectl
- Helm
- k3d

## Passo a Passo

### 1. Verificar pré-requisitos

```bash
./scripts/00-prereqs-check.sh
```

Se alguma ferramenta estiver faltando, o script mostrará os comandos para instalação.

### 2. Criar cluster k3d

```bash
./scripts/01-cluster-create-k3d.sh
```

Cria um cluster k3d chamado `obs-lab` com 2 agents.

### 3. Build das imagens Docker

```bash
./scripts/02-build-images.sh
```

Compila as imagens de `svc-api`, `svc-worker` e `loadgen`.

### 4. Deploy completo

```bash
./scripts/03-deploy-all.sh
```

Este script:
1. Importa as imagens Docker para o k3d
2. Cria os namespaces (`obs-lab` e `monitoring`)
3. Instala o kube-prometheus-stack via Helm
4. Deploya as aplicações
5. Aplica ServiceMonitors e alertas

### 5. Port-forward do Prometheus

```bash
./scripts/04-port-forward-prometheus.sh
```

Expõe o Prometheus em `http://localhost:9090`.

**Descobrir o nome do service manualmente:**
```bash
kubectl get svc -n monitoring | grep prometheus
```

### 6. Executar Grafana via Docker

```bash
./scripts/05-run-grafana-docker.sh
```

Inicia o Grafana em `http://localhost:3000` com:
- Datasource Prometheus pré-configurado
- 3 dashboards provisionados automaticamente

**Credenciais padrão:** admin / admin

## Validação

### Prometheus
1. Acesse `http://localhost:9090`
2. Vá em Status > Targets
3. Verifique se `svc-api` e `svc-worker` aparecem como "UP"

### Grafana
1. Acesse `http://localhost:3000`
2. Navegue até Dashboards > Obs Lab
3. Verifique os dashboards:
   - Kubernetes Overview
   - svc-api Dashboard
   - svc-worker Dashboard

### Métricas das Apps

```bash
# Port-forward para svc-api
kubectl port-forward svc/svc-api 8080:8080 -n obs-lab

# Em outro terminal, verificar métricas
curl http://localhost:8080/metrics

# Verificar endpoints
curl http://localhost:8080/health
curl http://localhost:8080/orders
curl "http://localhost:8080/checkout?sleepMs=500"
curl "http://localhost:8080/checkout?fail=true"
```

## Provocar Alertas

Execute o script de load test para disparar alertas:

```bash
./scripts/load-test.sh
```

O script gera:
1. Tráfego normal por 30 segundos
2. Requisições com alta latência
3. Requisições com erros (500) por 2 minutos

**Alertas configurados:**
| Alerta | Condição | Duração |
|--------|----------|---------|
| High5xxRate | >5% de erros 5xx | 5 min |
| HighLatencyP95 | p95 > 2s | 5 min |
| PodRestartingTooMuch | >3 restarts em 10 min | 1 min |
| WorkerFailuresHigh | >0.1 falhas/s | 5 min |

**Verificar alertas:**
```bash
# Prometheus
curl http://localhost:9090/api/v1/alerts

# Alertmanager (precisa de port-forward)
kubectl port-forward svc/alertmanager-operated 9093:9093 -n monitoring
# Acesse http://localhost:9093
```

## Troubleshooting

### Imagem não encontrada no cluster

```bash
# Verificar se as imagens estão no k3d
docker exec -it k3d-obs-lab-server-0 crictl images | grep -E "svc-api|svc-worker|loadgen"

# Reimportar imagens
k3d image import svc-api:latest svc-worker:latest loadgen:latest -c obs-lab
```

### ServiceMonitor não coleta métricas

```bash
# Verificar se o ServiceMonitor foi criado
kubectl get servicemonitor -n monitoring

# Verificar labels do service
kubectl get svc svc-api -n obs-lab --show-labels

# Verificar logs do Prometheus
kubectl logs -n monitoring -l app.kubernetes.io/name=prometheus -c prometheus
```

### Port-forward não funciona

```bash
# Verificar se o pod está running
kubectl get pods -n monitoring

# Descobrir o nome correto do service
kubectl get svc -n monitoring

# Tentar port-forward direto no pod
kubectl port-forward -n monitoring pod/prometheus-kube-prometheus-stack-prometheus-0 9090:9090
```

### Grafana não conecta ao Prometheus

1. Verifique se o port-forward do Prometheus está ativo
2. Reinicie o container do Grafana:
   ```bash
   docker restart obs-lab-grafana
   ```

## Cleanup

```bash
./scripts/06-cleanup.sh
```

Remove:
- Container do Grafana
- Cluster k3d
- (Opcional) Imagens Docker locais

## Próximos Passos

- [ ] Adicionar HPA para svc-api baseado em CPU/RPS
- [ ] Configurar Ingress para acesso externo
- [ ] Adicionar Loki para agregação de logs
- [ ] Implementar tracing com Jaeger/Tempo
