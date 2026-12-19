#!/usr/bin/env bash
# Update just the release fields of the pre-provisioned Deployment.
set -euo pipefail
ns=${1:?use staging or production}
case "$ns" in
  staging|production) ;;
  *) echo "Unknown environment" >&2; exit 2 ;;
esac
export KUBECONFIG="${DEPLOY_KUBECONFIG:-$HOME/.kube/shipshield-jenkins-$ns.yaml}"
[[ -r "$KUBECONFIG" ]] || { echo "Run scripts/refresh-access.sh on the Kind host" >&2; exit 1; }
release=target/release.json
image=$(jq -er '.image' "$release")
version=$(jq -er '.version' "$release")
[[ $image =~ ^docker\.io/sudhanshukarban/shipshield@sha256:[0-9a-f]{64}$ && $version =~ ^[0-9a-f]{12}$ ]] ||
  { echo "Invalid ShipShield release" >&2; exit 1; }

rm -f "target/$ns-verified.json"
if [[ $ns == production ]]; then
  cmp -s "$release" target/staging-verified.json ||
    { echo "Production requires the same release verified in staging" >&2; exit 1; }
fi
k() { kubectl -n "$ns" "$@"; }
identity=$(k auth whoami -o jsonpath='{.status.userInfo.username}') || {
  echo "Check cluster access and run scripts/refresh-access.sh on the Kind host" >&2
  exit 1
}
[[ "$identity" == "system:serviceaccount:$ns:jenkins-deployer" ]] ||
  { echo "Expected the scoped $ns deployment account" >&2; exit 1; }
before=$(k get deployment shipshield -o json)
previous=$(jq -c '.spec.template' <<< "$before")
previous_version=$(jq -er '.spec.containers[] | select(.name=="shipshield") | .env[] | select(.name=="APP_VERSION") | .value' <<< "$previous")
echo "Deploying $version to $ns from $image"
# Compare the current template atomically to avoid overwriting a concurrent change.
replace_template() {
  jq -cn --argjson old "$1" --argjson new "$2" '[
    {op:"test",path:"/spec/template",value:$old},
    {op:"replace",path:"/spec/template",value:$new}
  ]' | k patch deployment shipshield --type=json --patch-file=/dev/stdin -o json
}
desired=$(jq -c --arg image "$image" --arg version "$version" '
  (.spec.containers[] | select(.name=="shipshield")) |=
    (.image=$image | (.env[] | select(.name=="APP_VERSION").value)=$version)
' <<< "$previous")
applied=$(replace_template "$previous" "$desired" | jq -ce '.spec.template')

verify() {
  k rollout status deployment/shipshield --timeout="$1" &&
    k get deployment shipshield -o json | jq -e --argjson expected "$2" '.spec.template == $expected' >/dev/null &&
    scripts/smoke.sh "$ns" "$3"
}

if [[ "$applied" == "$desired" ]] && verify "${ROLLOUT_TIMEOUT:-200s}" "$applied" "$version"; then
  cp "$release" "target/$ns-verified.json"
  exit 0
fi

echo "$ns verification failed for $version" >&2
if [[ "$previous" != "$applied" ]]; then
  echo "Restoring $previous_version in $ns" >&2
  if replace_template "$applied" "$previous" >/dev/null && verify 200s "$previous" "$previous_version"; then
    echo "Rollback verified in $ns" >&2
  else
    echo "Rollback failed or another deployment intervened. Inspect $ns immediately." >&2
    exit 2
  fi
fi
# A successful rollback still means this build failed.
exit 1
