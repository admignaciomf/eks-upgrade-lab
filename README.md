# Lab Kubernetes Enterprise — Dell Latitude 7450 / 16 GB RAM

Laboratorio local para validar workflows de upgrade Kubernetes estilo EKS en 3 fases:
- `1.31 → 1.32 → 1.33 → 1.34`

## Estado Actual

✅ **Instalado y ejecutándose:**
- Docker Engine
- Kind (Kubernetes in Docker)
- kubectl (v1.36)
- Helm 3
- Ingress NGINX
- ArgoCD
- Prometheus + Grafana (stack lite)
- Demo app (nginx 3 replicas)
- Pluto (deprecated API detector)

✅ **Scripts creados:**
- `./scripts/day0-checks-kind.sh` — Validaciones pre-upgrade
- `./scripts/backup-kind.sh` — Backup lógico de recursos
- `./scripts/create-kind-cluster.sh` — Recrear cluster por versión
- `./scripts/install-addons.sh` — Reinstalar componentes
- `./scripts/postcheck-kind.sh` — Validaciones post-upgrade
- `./scripts/upgrade-kind-lab.sh` — Orquesta todo el flujo

⏳ **Por hacer:**
- Configurar GitHub self-hosted runner
- Activar workflows GitHub Actions

## Uso Local (sin GitHub Actions)

### Opción 1: Upgrade individual paso a paso

```bash
cd ~/Documentos/Devo/eks-upgrade-lab

# Paso 1: Validar antes de upgrade
./scripts/day0-checks-kind.sh 1.32

# Paso 2: Hacer backup
./scripts/backup-kind.sh

# Paso 3: Recrear cluster con Kubernetes 1.32
./scripts/create-kind-cluster.sh 1.32

# Paso 4: Reinstalar componentes
./scripts/install-addons.sh

# Paso 5: Validar post-upgrade
./scripts/postcheck-kind.sh
```

### Opción 2: Upgrade completo automatizado

```bash
cd ~/Documentos/Devo/eks-upgrade-lab

# Ejecuta todo de una vez
./scripts/upgrade-kind-lab.sh 1.32
./scripts/upgrade-kind-lab.sh 1.33
./scripts/upgrade-kind-lab.sh 1.34
```

## Acceso a Servicios

### ArgoCD

```bash
kubectl port-forward svc/argocd-server -n argocd 8081:443
```

- URL: `https://localhost:8081`
- Usuario: `admin`
- Contraseña:
```bash
kubectl get secret argocd-initial-admin-secret -n argocd -o jsonpath="{.data.password}" | base64 -d
```

### Grafana

```bash
kubectl port-forward svc/kube-prometheus-stack-grafana -n monitoring 3000:80
```

- URL: `http://localhost:3000`
- Usuario: `admin`
- Contraseña: `admin`

### Prometheus

```bash
kubectl port-forward svc/kube-prometheus-stack-prometheus -n monitoring 9090:9090
```

- URL: `http://localhost:9090`

## Setup GitHub Self-Hosted Runner

### 1. En GitHub, crear el runner

```text
https://github.com/YOUR_USERNAME/YOUR_REPO
  → Settings
  → Actions → Runners
  → New self-hosted runner

Seleccionar: Linux x64
```

### 2. Ejecutar en tu máquina

GitHub proporciona comandos similares a:

```bash
mkdir -p ~/github-runner
cd ~/github-runner

curl -o actions-runner-linux-x64.tar.gz -L \
  https://github.com/actions/runner/releases/download/vX.XXX.X/actions-runner-linux-x64-vX.XXX.X.tar.gz

tar xzf ./actions-runner-linux-x64.tar.gz

./config.sh --url https://github.com/YOUR_USERNAME/YOUR_REPO --token XXXX
```

### 3. Instalar como servicio (opcional pero recomendado)

```bash
cd ~/github-runner

sudo ./svc.sh install
sudo ./svc.sh start
sudo ./svc.sh status
```

### 4. Verificar en GitHub

El runner debe aparecer como "Idle" en:

```text
Settings → Actions → Runners
```

## Monitoreo de Recursos

### Ver consumo en tiempo real

```bash
# Docker
docker stats

# Kubernetes (nodos)
kubectl top nodes

# Kubernetes (pods)
kubectl top pods -A
```

### Consumo esperado (~10–13 GB RAM total)

| Componente          | RAM        |
|---------------------|-----------|
| Ubuntu              | 2–3 GB    |
| Docker + Kind       | 4–5 GB    |
| Prometheus          | 1–2 GB    |
| Grafana             | 300–500 MB|
| ArgoCD              | 500–800 MB|
| Ingress + otros     | 500 MB    |
| **Total**           | **10–13 GB** |

## Validaciones de Upgrade

### Antes de cada upgrade

```bash
./scripts/day0-checks-kind.sh 1.32
```

Verifica:
- ✅ API Server disponible
- ✅ Todos los pods en estado correcto
- ✅ No hay PDBs bloqueantes
- ✅ Cantidad de recursos API

### Después de cada upgrade

```bash
./scripts/postcheck-kind.sh
```

Verifica:
- ✅ Control-plane Ready
- ✅ Todos los componentes desplegados
- ✅ Demo app rollout exitoso
- ✅ Sin eventos de error recientes

## Limpieza

### Eliminar cluster

```bash
kind delete cluster --name eks-upgrade-lab
```

### Limpiar Docker

```bash
docker system prune -af
```

### Limpiar GitHub runner (si lo instalaste como servicio)

```bash
cd ~/github-runner
sudo ./svc.sh stop
sudo ./svc.sh uninstall
```

## Versiones soportadas

| Versión | Imagen              | Status |
|---------|-------------------|--------|
| 1.31    | kindest/node:v1.31.2 | ✅ Ready |
| 1.32    | kindest/node:v1.32.2 | ✅ Ready |
| 1.33    | kindest/node:v1.33.1 | ✅ Ready |
| 1.34    | kindest/node:v1.34.0 | ✅ Ready |

Agregar más versiones editando `scripts/create-kind-cluster.sh`.

## Troubleshooting

### Problema: "Pod pending" después de upgrade

```bash
kubectl describe pod <pod-name> -n <namespace>
kubectl logs <pod-name> -n <namespace>
```

### Problema: "Node not ready"

```bash
kubectl describe node eks-upgrade-lab-control-plane
```

### Problema: "Helm chart fails"

```bash
helm status <release> -n <namespace>
helm get values <release> -n <namespace>
```

### Problema: Uso de RAM muy alto

```bash
# Ver consumo
docker stats
kubectl top pods -A

# Opciones
1. Reducir replicas: kubectl scale deployment -n <ns> --replicas=1
2. Esperar a garbage collection
3. Borrar backups viejos: rm -rf backups/
```

## Notas

- **Control-plane only**: Este lab usa un nodo control-plane único para optimizar RAM
- **Upgrades simples**: Kind recrea clusters completos (no son true cluster upgrades, pero validan workflows)
- **Backups lógicos**: Se exportan recursos YAML (no es Velero)
- **Monitoring lite**: Prometheus/Grafana con retención 6h

## Próximas mejoras opcionales

```
- Agregar más workers cuando tengas más RAM
- Integrar Loki para logs centralizados
- Agregar Chaos testing para escenarios de fallo
- Automatizar con Jenkins o GitLab CI
```

---

**Última actualización:** 2026-05-17  
**Estado:** ✅ Laboratorio funcional y listo para upgrades
