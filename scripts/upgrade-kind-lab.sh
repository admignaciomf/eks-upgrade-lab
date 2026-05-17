#!/usr/bin/env bash
set -euo pipefail

TARGET_VERSION="${1:-}"

if [ -z "$TARGET_VERSION" ]; then
  echo "Usage: $0 <target-version>"
  echo "Example: $0 1.32"
  exit 1
fi

cd "$(dirname "$0")/.."

echo "Starting simulated upgrade to Kubernetes ${TARGET_VERSION}"

./scripts/day0-checks-kind.sh "$TARGET_VERSION"
./scripts/backup-kind.sh
./scripts/create-kind-cluster.sh "$TARGET_VERSION"
./scripts/install-addons.sh
./scripts/postcheck-kind.sh

echo "Upgrade simulation completed for ${TARGET_VERSION}"
