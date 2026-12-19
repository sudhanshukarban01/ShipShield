#!/usr/bin/env bash
# Inspect the local lab using the Kind owner's config, even after CI tokens expire.
set -euo pipefail
cd "$(dirname "$0")/.."
export KUBECONFIG="$HOME/.kube/shipshield.yaml"
[[ $(kubectl config current-context) == kind-shipshield ]] || exit 1
staging_image=
staging_version=
for ns in staging production; do
  echo "Checking $ns"
  kubectl -n "$ns" get deployment/shipshield service/shipshield
  kubectl -n "$ns" rollout status deployment/shipshield --timeout=60s
  container=$(kubectl -n "$ns" get deployment shipshield -o json |
    jq -ce '.spec.template.spec.containers[] | select(.name=="shipshield")')
  image=$(jq -er '.image' <<< "$container")
  version=$(jq -er '.env[] | select(.name=="APP_VERSION").value' <<< "$container")
  echo "$image"
  scripts/smoke.sh "$ns" "$version"
  if [[ $ns == staging ]]; then
    staging_image=$image
    staging_version=$version
  elif [[ "$image" != "$staging_image" || "$version" != "$staging_version" ]]; then
    echo "The releases differ. Check the latest promotion or rollback." >&2
    exit 1
  fi
done
echo "Both environments are serving $staging_version with the same configured image."
