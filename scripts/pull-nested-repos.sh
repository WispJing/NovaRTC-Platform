#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPOS=(
  "NovaRTC"
  "NovaRTCAdmin"
  "NovaRTCClient"
  "NovartcMcp"
)

echo "Root repository: $ROOT_DIR"

for repo in "${REPOS[@]}"; do
  repo_dir="$ROOT_DIR/$repo"
  echo
  echo "==> Pulling $repo"

  if [[ ! -d "$repo_dir/.git" ]]; then
    echo "Skipped: $repo_dir is not a Git repository."
    continue
  fi

  if [[ -n "$(git -C "$repo_dir" status --porcelain)" ]]; then
    echo "Skipped: $repo has uncommitted changes."
    continue
  fi

  branch="$(git -C "$repo_dir" branch --show-current)"
  echo "Branch: ${branch:-detached}"
  git -C "$repo_dir" pull --ff-only
done

echo
echo "Nested repository pull complete."
