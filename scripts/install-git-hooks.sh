#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOKS_DIR="$ROOT_DIR/.githooks"

if [[ ! -d "$ROOT_DIR/.git" ]]; then
  echo "Current directory is not the top-level Git repository: $ROOT_DIR"
  exit 1
fi

chmod +x "$ROOT_DIR/scripts/pull-nested-repos.sh"
chmod +x "$HOOKS_DIR/post-merge"

echo "+ git config core.hooksPath .githooks"
git -C "$ROOT_DIR" config core.hooksPath .githooks

echo "Installed repository hooks."
echo "After future 'git pull' or merge operations in the outer repository, nested repositories will sync automatically."
