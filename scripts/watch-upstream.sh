#!/usr/bin/env bash
# Upstream tracker for GTA VI Vega 64 (GCN5 / Wave64 / NoMesh / no_rt / 8 GiB)
# Safely fetches tracked reference repos (never modifies working trees or vodka-092a-work)
# and highlights commits relevant to Vega 64 or Vodka -> Darner migration.

set -euo pipefail

SRC_DIR="/mnt/data/Vodka-Legacy/src"
STATE_DIR="/mnt/data/Vodka-Legacy/logs/upstream-watch"
mkdir -p "$STATE_DIR"

KEYWORDS='mesh|no_mesh|mesh_emu|wave64|wave32|wave_size|gcn|vega|radeon|rdna|radv|vulkan|no_rt|no_rays|rays|vram|spill|barrier|ambient|indirect|descriptor|pipeline|cache|linux|wine|proton'

REPOS=(
  "darner-ref|origin|main"
  "larpcity-ref|origin|main"
  "vlarperz3n-ref|origin|main"
)

FETCH=1
SHOW_LAST=15
for arg in "$@"; do
  case "$arg" in
    --no-fetch) FETCH=0 ;;
    --last=*) SHOW_LAST="${arg#--last=}" ;;
    -h|--help)
      echo "Usage: $(basename "$0") [--no-fetch] [--last=N]"
      echo "  Fetches Darner, larpcity, Vlarperz3n and highlights Vega 64 / migration commits."
      exit 0
      ;;
  esac
done

echo "=== GTA VI Upstream Watch ($(date '+%Y-%m-%d %H:%M:%S')) ==="
echo "Focus: Vega 64 (GCN5 / Wave64-only / NoMesh / no_rt / 8 GiB)"
echo

for entry in "${REPOS[@]}"; do
  IFS='|' read -r name remote branch <<< "$entry"
  repo="$SRC_DIR/$name"
  if [[ ! -d "$repo/.git" ]]; then
    echo "[$name] SKIP (not found at $repo)"
    continue
  fi

  state_file="$STATE_DIR/${name}.head"
  old_head=""
  [[ -f "$state_file" ]] && old_head="$(cat "$state_file")"
  cur_local="$(git -C "$repo" rev-parse HEAD 2>/dev/null || true)"

  echo "----------------------------------------------------------------"
  echo "[$name] local HEAD: $(git -C "$repo" log -1 --format='%h %ad %s' --date=short)"

  if [[ "$FETCH" -eq 1 ]]; then
    if ! git -C "$repo" fetch --tags --quiet "$remote" "$branch" 2>/dev/null; then
      echo "  WARN: fetch failed (offline or remote error)"
    fi
  fi

  remote_ref="$remote/$branch"
  new_head="$(git -C "$repo" rev-parse "$remote_ref" 2>/dev/null || echo "$cur_local")"
  latest_tag="$(git -C "$repo" describe --tags --abbrev=0 "$new_head" 2>/dev/null || echo "no-tag")"
  echo "  remote $remote_ref: ${new_head:0:8} (tag: $latest_tag)"

  base="${old_head:-$cur_local}"
  if [[ -n "$base" && "$base" != "$new_head" ]] && git -C "$repo" cat-file -e "$base^{commit}" 2>/dev/null; then
    count="$(git -C "$repo" rev-list --count "${base}..${new_head}" 2>/dev/null || echo 0)"
    echo "  NEW commits since last check (${base:0:8}..${new_head:0:8}): $count"
    if [[ "$count" -gt 0 ]]; then
      hits="$(git -C "$repo" log --oneline --date=short --format='%h %ad %s' "${base}..${new_head}" | grep -iE "$KEYWORDS" || true)"
      if [[ -n "$hits" ]]; then
        echo "  >>> VEGA64 / MIGRATION MATCHES:"
        echo "$hits" | sed 's/^/      /'
      else
        echo "  (no keyword matches in new commits; latest 5:)"
        git -C "$repo" log -n 5 --date=short --format='      %h %ad %s' "${base}..${new_head}"
      fi
    fi
  else
    echo "  No new commits since last check."
    hits="$(git -C "$repo" log -n "$SHOW_LAST" --date=short --format='%h %ad %s' "$new_head" | grep -iE "$KEYWORDS" || true)"
    if [[ -n "$hits" ]]; then
      echo "  Recent keyword matches (last $SHOW_LAST):"
      echo "$hits" | head -n 8 | sed 's/^/      /'
    fi
  fi

  printf '%s\n' "$new_head" > "$state_file"
done

echo "----------------------------------------------------------------"
echo "[vodka-092a-work] local base: $(git -C "$SRC_DIR/vodka-092a-work" log -1 --format='%h %s' 2>/dev/null || echo 'n/a')"
echo "Done. State saved in $STATE_DIR"
