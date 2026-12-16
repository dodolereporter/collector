#!/usr/bin/env bash
# Test d'intégration du code Terraform, sans VM :
#   - kwok lance un vrai API server Kubernetes (avec Pod Security Admission)
#     et de faux nœuds qui "font tourner" les pods ;
#   - on installe les CRDs de la plateforme (Gateway API, cert-manager) ;
#   - terraform apply des environnements lab puis vps ;
#   - on vérifie : pods acceptés et lancés, pas de dérive (plan vide), destroy propre.
# Prérequis : kwokctl, kubectl, terraform. Usage : infra/tests/kwok-e2e.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CLUSTER="collector-e2e"
GATEWAY_API_VERSION="v1.7.0"
CERT_MANAGER_VERSION="v1.21.3"
TRAEFIK_CHART_VERSION="v43.3.0"
export KUBECONFIG="$(mktemp)"

cleanup() { kwokctl delete cluster --name "$CLUSTER" >/dev/null 2>&1 || true; rm -f "$KUBECONFIG"; }
trap cleanup EXIT

echo "--- 1. Cluster kwok"
kwokctl create cluster --name "$CLUSTER" --runtime binary --wait 2m
kwokctl get kubeconfig --name "$CLUSTER" > "$KUBECONFIG"

for n in k8s-w1 k8s-w2; do
  kubectl apply -f - <<NODE
apiVersion: v1
kind: Node
metadata:
  name: $n
  annotations: {node.alpha.kubernetes.io/ttl: "0", kwok.x-k8s.io/node: fake}
  labels: {kubernetes.io/hostname: $n, kubernetes.io/os: linux, type: kwok}
status:
  allocatable: {cpu: "2", memory: 3Gi, pods: "110"}
  capacity: {cpu: "2", memory: 3Gi, pods: "110"}
NODE
done

echo "--- 2. CRDs de la plateforme (installées par Ansible sur le vrai cluster)"
kubectl apply --server-side -f "https://github.com/kubernetes-sigs/gateway-api/releases/download/${GATEWAY_API_VERSION}/standard-install.yaml" >/dev/null
kubectl apply --server-side -f "https://github.com/cert-manager/cert-manager/releases/download/${CERT_MANAGER_VERSION}/cert-manager.crds.yaml" >/dev/null
kubectl apply --server-side -f "https://raw.githubusercontent.com/traefik/traefik-helm-chart/${TRAEFIK_CHART_VERSION}/traefik/crds/traefik.io_middlewares.yaml" >/dev/null
kubectl create namespace traefik >/dev/null
kubectl wait --for=condition=Established crd --all --timeout=60s >/dev/null

check_env() {
  local env="$1"; shift
  local dir="$ROOT/terraform/envs/$env"
  local state; state="$(mktemp -d)/e2e.tfstate"
  # Volumes pour PostgreSQL et RabbitMQ (sur le vrai cluster : local-path les crée).
  for size in 5Gi 2Gi; do
    kubectl apply -f - >/dev/null <<PV
apiVersion: v1
kind: PersistentVolume
metadata:
  name: e2e-$env-$(echo "$size" | tr '[:upper:]' '[:lower:]')
spec:
  capacity: {storage: $size}
  accessModes: [ReadWriteOnce]
  storageClassName: local-path
  persistentVolumeReclaimPolicy: Delete
  hostPath: {path: /tmp/e2e-$env-$size}
PV
  done

  echo "--- 3. terraform apply ($env)"
  terraform -chdir="$dir" init -input=false >/dev/null
  terraform -chdir="$dir" apply -auto-approve -input=false -state="$state" -var "kubeconfig=$KUBECONFIG" "$@" >/dev/null

  echo "--- 4. Vérifications ($env)"
  kubectl -n collector rollout status sts/postgres sts/rabbitmq --timeout=120s
  kubectl -n collector wait --for=condition=Available \
    deploy/identity deploy/catalog deploy/order deploy/notification deploy/web --timeout=120s
  if kubectl -n collector get events --field-selector reason=FailedCreate -o name | grep -q .; then
    echo "ERREUR : des pods ont été refusés :"; kubectl -n collector get events --field-selector reason=FailedCreate
    exit 1
  fi
  kubectl -n collector get pods -o wide
  kubectl -n collector get gateway,httproute,certificate,networkpolicy,middleware,pvc

  # Un 2e plan doit être vide : sinon Terraform et le cluster ne sont pas d'accord.
  terraform -chdir="$dir" plan -input=false -detailed-exitcode -state="$state" -var "kubeconfig=$KUBECONFIG" "$@" >/dev/null \
    || { echo "ERREUR : dérive détectée après apply ($env)"; exit 1; }
  echo "OK : pas de dérive ($env)"

  terraform -chdir="$dir" destroy -auto-approve -input=false -state="$state" -var "kubeconfig=$KUBECONFIG" "$@" >/dev/null
  kubectl wait --for=delete namespace/collector --timeout=120s >/dev/null 2>&1 || true
}

check_env lab -var monitoring_enabled=false
check_env vps -var app_hostname=collector.example.org -var grafana_hostname=grafana.example.org -var monitoring_enabled=false -var letsencrypt_email=ci@example.org -var letsencrypt_staging=true

echo "=== Test e2e Terraform : OK"
