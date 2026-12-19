#!/usr/bin/env bash
# Read-only checks via the Kubernetes Service. No external port or Pod exec needed.
set -euo pipefail
ns=${1:?namespace required}
version=${2:?expected version required}
get() {
  kubectl --request-timeout=5s get --raw "/api/v1/namespaces/$ns/services/http:shipshield:http/proxy/$1"
}
for attempt in 1 2 3 4 5; do
  if get actuator/health/readiness | jq -e '.status == "UP"' >/dev/null &&
     get api/version | jq -e --arg expected "$version" '.version == $expected' >/dev/null &&
     get api/orders | jq -e 'type == "array"' >/dev/null; then
    echo "$ns smoke passed: ready, version=$version, orders API returned an array"
    exit 0
  fi
  sleep 2
done
echo "$ns smoke failed for $version" >&2
exit 1
