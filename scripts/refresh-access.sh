#!/usr/bin/env bash
# Run as the local Kind owner. Jenkins only consumes the two scoped files.
set -euo pipefail
umask 077
export KUBECONFIG="$HOME/.kube/shipshield.yaml"
[[ $(kubectl config current-context) == kind-shipshield ]] || exit 1
cluster=$(kubectl config view --minify --raw --flatten -o jsonpath='{.clusters[0].cluster}')
for ns in staging production; do
  config="$HOME/.kube/shipshield-jenkins-$ns.yaml"
  temp=$(mktemp "$config.XXXXXX")
  trap 'rm -f "$temp"' EXIT
  kubectl -n "$ns" create token jenkins-deployer --duration=8h |
    jq -Rn --arg ns "$ns" --argjson cluster "$cluster" '
      {apiVersion:"v1", kind:"Config", "current-context":$ns,
       clusters:[{name:"shipshield",cluster:$cluster}],
       contexts:[{name:$ns, context:{cluster:"shipshield",namespace:$ns,user:"jenkins"}}],
       users:[{name:"jenkins", user:{token:input}}]}' > "$temp"
  kubectl --kubeconfig="$temp" -n "$ns" auth can-i patch deployments.apps/shipshield --quiet
  mv "$temp" "$config"
  trap - EXIT
  echo "Refreshed $ns deployer (requested lifetime 8h)"
done
