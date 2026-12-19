#!/usr/bin/env bash
# Manual drill only. Replaces one empty staging Pod on the local demo cluster.
set -euo pipefail
export KUBECONFIG="$HOME/.kube/shipshield.yaml"
[[ $(kubectl config current-context) == kind-shipshield ]] || exit 1
unset DEPLOY_KUBECONFIG
stage() { kubectl -n staging "$@"; }
stage rollout status deployment/shipshield --timeout=60s
before=$(stage get deployment shipshield -o json)
jq -e '.spec.replicas == 1 and .spec.minReadySeconds >= 5' <<< "$before" >/dev/null
version=$(jq -er '.spec.template.spec.containers[0].env[] | select(.name=="APP_VERSION").value' <<< "$before")
scripts/smoke.sh staging "$version"
empty_orders() {
  stage get --raw /api/v1/namespaces/staging/services/http:shipshield:http/proxy/api/orders |
    jq -e '. == []' >/dev/null || { echo "Need an empty demo orders list" >&2; exit 1; }
}
empty_orders
# Force a timeout shorter than minReadySeconds using the existing image.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
ln -s "$PWD/scripts" "$work/scripts"
mkdir "$work/target"
jq '{image:.spec.template.spec.containers[0].image,version:"000000000000"}' <<< "$before" > "$work/target/release.json"
(
  cd "$work"
  if ROLLOUT_TIMEOUT=1s scripts/deploy.sh staging >drill.log 2>&1; then
    echo "Expected a failed deployment" >&2
    exit 1
  fi
  cat drill.log
  grep -q 'Rollback verified in staging' drill.log
  [[ ! -e target/staging-verified.json ]]
)
stage get deployment shipshield -o json |
  jq -e --argjson old "$before" '.spec.template == $old.spec.template' >/dev/null
empty_orders
pod_name() {
  stage get pods -l app=shipshield -o json |
    jq -er '[.items[] | select(.metadata.deletionTimestamp==null)] | select(length==1) | .[0].metadata.name'
}
old=$(pod_name)
stage delete pod "$old" --timeout=60s
stage rollout status deployment/shipshield --timeout=180s
new=$(pod_name)
[[ "$new" != "$old" ]]
stage wait --for=condition=Ready "pod/$new" --timeout=120s
scripts/smoke.sh staging "$version"
echo "Self-healing verified in staging: $old -> $new"
