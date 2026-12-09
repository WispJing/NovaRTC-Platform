#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG_FILE="$ROOT_DIR/scripts/nested-repos.conf"

echo "Root repository: $ROOT_DIR"

if [[ ! -f "$CONFIG_FILE" ]]; then
  echo "Missing config file: $CONFIG_FILE"
  exit 1
fi

while IFS= read -r entry || [[ -n "$entry" ]]; do
  entry="${entry%$'\r'}"
  [[ -z "$entry" ]] && continue
  [[ "$entry" == \#* ]] && continue
  IFS='|' read -r repo repo_url repo_branch <<< "$entry"
  repo="${repo//[[:space:]]/}"
  repo_url="${repo_url//[[:space:]]/}"
  repo_branch="${repo_branch//[[:space:]]/}"
  [[ -z "$repo" || -z "$repo_url" || -z "$repo_branch" ]] && continue
  repo_dir="$ROOT_DIR/$repo"
  echo
  echo "==> Pulling $repo"

  if [[ ! -e "$repo_dir" ]]; then
    echo "Missing: $repo_dir"
    echo "+ git clone --branch $repo_branch $repo_url $repo_dir"
    git clone --branch "$repo_branch" "$repo_url" "$repo_dir"
    continue
  fi

  # Empty directories (for example an uninitialized submodule) cannot be pulled.
  if [[ -d "$repo_dir" && -z "$(ls -A "$repo_dir" 2>/dev/null)" ]]; then
    echo "Missing: $repo_dir (empty directory replaced)"
    rm -rf "$repo_dir"
    echo "+ git clone --branch $repo_branch $repo_url $repo_dir"
    git clone --branch "$repo_branch" "$repo_url" "$repo_dir"
    continue
  fi

  if [[ ! -d "$repo_dir/.git" ]]; then
    echo "Skipped: $repo_dir exists but is not a Git repository."
    continue
  fi

  if git -C "$repo_dir" remote get-url origin >/dev/null 2>&1; then
    current_url="$(git -C "$repo_dir" remote get-url origin)"
    if [[ "$current_url" != "$repo_url" ]]; then
      echo "+ git -C $repo_dir remote set-url origin $repo_url"
      git -C "$repo_dir" remote set-url origin "$repo_url"
    fi
  else
    echo "+ git -C $repo_dir remote add origin $repo_url"
    git -C "$repo_dir" remote add origin "$repo_url"
  fi

  if [[ -n "$(git -C "$repo_dir" status --porcelain)" ]]; then
    echo "Skipped: $repo has uncommitted changes."
    continue
  fi

  branch="$(git -C "$repo_dir" branch --show-current)"
  echo "Branch: ${branch:-detached}"
  echo "+ git -C $repo_dir pull --ff-only origin $repo_branch"
  git -C "$repo_dir" pull --ff-only origin "$repo_branch"
done < "$CONFIG_FILE"

echo
echo "Nested repository pull complete."
