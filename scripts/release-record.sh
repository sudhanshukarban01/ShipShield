#!/usr/bin/env bash
# Usage: release-record.sh <repository> <git tag> <docker push log>
set -euo pipefail
digest=$(awk '$2=="digest:" {print $3}' "$3")
[[ $digest =~ ^sha256:[0-9a-f]{64}$ && $2 =~ ^[0-9a-f]{12}$ ]] || {
  echo "Expected one registry digest and a 12-character Git revision" >&2
  exit 1
}
jq -n --arg image "docker.io/$1@$digest" --arg version "$2" \
  '{image:$image,version:$version}' > target/release.json
cat target/release.json
