#!/usr/bin/env bash
# Task: start Minikube, build the webapp image, deploy every Kubernetes file,
# and check that all ConfigMaps, Deployments and Services exist and are ready.
#
# Usage (from the project root):   chmod +x deploy.sh && ./deploy.sh
# Windows: run it from Git Bash or WSL.
# Optional: MINIKUBE_CPUS=4 MINIKUBE_MEMORY=6144 ./deploy.sh

set -euo pipefail
export MSYS_NO_PATHCONV=1        # stop Git Bash on Windows from rewriting /paths

cd "$(dirname "$0")"
K8S_DIR="k8s"
IMAGE="springboot-webapp:1.0"
CPUS="${MINIKUBE_CPUS:-4}"
MEMORY="${MINIKUBE_MEMORY:-6144}"

CONFIGMAPS=(mysql-config)
DEPLOYMENTS=(mysql jenkins nexus webapp)
SERVICES=(mysql-service jenkins nexus webapp-service)
PVCS=(mysql-pvc jenkins-pvc nexus-pvc)

step() { printf '\n==== %s ====\n' "$*"; }
fail() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

# ---------------------------------------------------------------- 1. prerequisites
step "1. Checking tools and files"
for tool in minikube kubectl; do
  command -v "$tool" >/dev/null 2>&1 || fail "$tool is not installed or not on PATH"
  echo "found $tool"
done
for f in mysql-configmap.yaml pv.yaml pvc.yaml mysql-deployment.yaml service.yaml \
         jenkins-deployment.yaml nexus-deployment.yaml webapp-deployment.yaml; do
  [[ -f "$K8S_DIR/$f" ]] || fail "missing $K8S_DIR/$f"
  echo "found $K8S_DIR/$f"
done

# ---------------------------------------------------------------- 2. minikube
step "2. Starting Minikube"
if minikube status >/dev/null 2>&1; then
  echo "Minikube is already running"
else
  minikube start --driver=docker --cpus="$CPUS" --memory="$MEMORY"
fi
kubectl config use-context minikube
kubectl get nodes

# ---------------------------------------------------------------- 3. image
step "3. Building $IMAGE inside Minikube"
minikube image build -t "$IMAGE" .
minikube image ls | grep springboot-webapp || fail "image was not built"

# ---------------------------------------------------------------- 4. apply
step "4. Applying Kubernetes files"
kubectl apply -f "$K8S_DIR/mysql-configmap.yaml"
kubectl apply -f "$K8S_DIR/pv.yaml"
kubectl apply -f "$K8S_DIR/pvc.yaml"
kubectl apply -f "$K8S_DIR/service.yaml"
kubectl apply -f "$K8S_DIR/mysql-deployment.yaml"
kubectl apply -f "$K8S_DIR/jenkins-deployment.yaml"
kubectl apply -f "$K8S_DIR/nexus-deployment.yaml"
kubectl apply -f "$K8S_DIR/webapp-deployment.yaml"
# Pick up a freshly built image even when the YAML did not change.
kubectl rollout restart deployment/webapp

# ---------------------------------------------------------------- 5. wait
step "5. Waiting for rollouts (Nexus can take several minutes)"
wait_for() {
  kubectl rollout status "deployment/$1" --timeout="$2" \
    || echo "WARN deployment/$1 not ready yet (check: kubectl describe pod -l app=$1)"
}
wait_for mysql   300s
wait_for webapp  300s
wait_for jenkins 600s
wait_for nexus   900s

# ---------------------------------------------------------------- 6. checks
step "6. Checking ConfigMaps, PVCs, Deployments and Services"
problems=0
for cm in "${CONFIGMAPS[@]}"; do
  if kubectl get configmap "$cm" >/dev/null 2>&1; then echo "OK   configmap/$cm"
  else echo "FAIL configmap/$cm not found"; problems=$((problems+1)); fi
done
for pvc in "${PVCS[@]}"; do
  phase=$(kubectl get pvc "$pvc" -o jsonpath='{.status.phase}' 2>/dev/null || echo missing)
  if [[ "$phase" == "Bound" ]]; then echo "OK   pvc/$pvc is Bound"
  else echo "FAIL pvc/$pvc is $phase"; problems=$((problems+1)); fi
done
for d in "${DEPLOYMENTS[@]}"; do
  ready=$(kubectl get deployment "$d" -o jsonpath='{.status.readyReplicas}' 2>/dev/null || true)
  want=$(kubectl get deployment "$d" -o jsonpath='{.spec.replicas}' 2>/dev/null || echo "?")
  if [[ "${ready:-0}" == "$want" ]]; then echo "OK   deployment/$d ${ready}/${want} ready"
  else echo "FAIL deployment/$d ${ready:-0}/${want} ready"; problems=$((problems+1)); fi
done
for s in "${SERVICES[@]}"; do
  eps=$(kubectl get endpoints "$s" -o jsonpath='{.subsets[*].addresses[*].ip}' 2>/dev/null || true)
  if [[ -n "$eps" ]]; then echo "OK   service/$s -> $eps"
  else echo "FAIL service/$s has no ready endpoints"; problems=$((problems+1)); fi
done

echo
kubectl get configmap,pv,pvc,deployments,pods,svc

# ---------------------------------------------------------------- 7. smoke test
step "7. Calling the webapp from inside the cluster"
kubectl delete pod curl-test --ignore-not-found >/dev/null 2>&1 || true
kubectl run curl-test --rm -i --restart=Never --image=curlimages/curl:8.11.1 -- \
  sh -c 'curl -s http://webapp-service:8080/ && echo && curl -s http://webapp-service:8080/db && echo' \
  || echo "(smoke test pod failed; try the port-forward commands below)"

# ---------------------------------------------------------------- 8. summary
step "8. How to open each app"
cat <<EOF
Run each in its own terminal, then open the URL:
  Webapp : kubectl port-forward service/webapp-service 8080:8080  -> http://localhost:8080/  and /db
  Jenkins: kubectl port-forward service/jenkins 8083:8080         -> http://localhost:8083/
  Nexus  : kubectl port-forward service/nexus 8081:8081           -> http://localhost:8081/

Initial passwords:
  Jenkins: kubectl exec deployment/jenkins -- cat /var/jenkins_home/secrets/initialAdminPassword
  Nexus  : kubectl exec deployment/nexus -- cat /nexus-data/admin.password
EOF

if (( problems > 0 )); then
  fail "$problems check(s) failed - see FAIL lines above"
fi
echo
echo "All ConfigMaps, PVCs, Deployments and Services are up."
