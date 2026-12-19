#!/usr/bin/env bash
set -euo pipefail
mkdir -p target/k8s
for ns in staging production; do
  kubectl kustomize "k8s/$ns" > "target/k8s/$ns.yaml"
done
trivy config --misconfig-scanners kubernetes --format json \
  --output target/trivy-k8s.json target/k8s
jq -e '([.Results[]? | select(.Type == "kubernetes") | .Target] | sort)
  == ["production.yaml","staging.yaml"]' target/trivy-k8s.json >/dev/null
trivy convert --scanners misconfig --format table --severity HIGH,CRITICAL \
  --exit-code 10 target/trivy-k8s.json
