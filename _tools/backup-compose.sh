#!/usr/bin/env bash
# Backup every compose file listed in a docker-compose-projects.txt snapshot.
# Usage: bash _tools/backup-compose.sh PROJECTS_TSV OUTPUT_DIR
set -euo pipefail

projects=${1:?projects snapshot required}
output=${2:?output directory required}
[[ -f "$projects" ]] || { echo "projects snapshot not found: $projects" >&2; exit 1; }
mkdir -p "$output"
manifest=$(mktemp)
trap 'rm -f "$manifest"' EXIT

while IFS=$'\t' read -r proj comp _; do
  [[ -z "$proj" || -z "$comp" ]] && continue
  safe_name="${proj//\//_}"
  safe_name="${safe_name// /_}"
  IFS=',' read -r -a files <<< "$comp"
  index=0
  for source in "${files[@]}"; do
    [[ -f "$source" ]] || continue
    index=$((index + 1))
    if [[ ${#files[@]} -eq 1 ]]; then
      target="$output/${safe_name}.yml"
    else
      target="$output/${safe_name}__$(printf '%02d' "$index")-$(basename "$source")"
    fi
    [[ "$target" == *.yaml ]] && target="${target%.yaml}.yml"
    if [[ -r "$source" ]]; then
      cp "$source" "$target"
    else
      sudo cp "$source" "$target"
      sudo chown "$(id -u):$(id -g)" "$target"
    fi
    printf '%s\t%s\t%s\n' "$proj" "$source" "$(basename "$target")" >> "$manifest"
    echo "    $source -> $target"
  done
done < "$projects"

if [[ -s "$manifest" ]]; then
  mv "$manifest" "$output/MANIFEST.tsv"
else
  echo "no compose files backed up" >&2
  exit 1
fi
