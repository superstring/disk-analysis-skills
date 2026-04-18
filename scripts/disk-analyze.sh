#!/usr/bin/env bash
# disk-analyze.sh — Smart disk usage analyzer with drill-down
# macOS-compatible. Finds the top N space-consuming paths,
# drilling through intermediate directories that only contain subdirectories.

set -euo pipefail

# ── Helper: convert KB to human-readable ────────────────────
human_size() {
  local kb="$1"
  if [ "$kb" -ge 1073741824 ]; then
    awk "BEGIN {printf \"%.1fT\", $kb / 1073741824}"
  elif [ "$kb" -ge 1048576 ]; then
    awk "BEGIN {printf \"%.1fG\", $kb / 1048576}"
  elif [ "$kb" -ge 1024 ]; then
    awk "BEGIN {printf \"%.1fM\", $kb / 1024}"
  else
    echo "${kb}K"
  fi
}

# ── Parameters ──────────────────────────────────────────────
TARGET_DIR="${1:-.}"
MAX_DEPTH="${2:-5}"
TOP_N="${3:-10}"

# ── Resolve to absolute path ────────────────────────────────
TARGET_DIR="$(cd "$TARGET_DIR" 2>/dev/null && pwd)" || {
  echo "Error: '$TARGET_DIR' is not a directory" >&2
  exit 1
}

# ── Temp file for results ───────────────────────────────────
RESULT_FILE="$(mktemp)"
trap 'rm -f "$RESULT_FILE"' EXIT
> "$RESULT_FILE"

# ── Recursive drill-down function ───────────────────────────
# drill_down <dir> <remaining_depth>
# For each immediate child of <dir>:
#   - If it's a file → record it
#   - If it's a dir with leaf files OR no subdirs OR depth=0 → record it
#   - If it's a pass-through dir (only subdirs, no leaf files) → recurse
drill_down() {
  local dir="$1"
  local depth="$2"

  [ "$depth" -le 0 ] && return

  # Get size of each immediate child
  local child size_kb
  while IFS=$'\t' read -r size_kb child; do
    [ -z "$child" ] && continue
    # Skip the directory itself (du includes parent total)
    [ "$child" = "$dir" ] && continue

    if [ -f "$child" ]; then
      # Regular file → record
      echo "${size_kb}"$'\t'"${child}" >> "$RESULT_FILE"
      continue
    fi

    [ -d "$child" ] || continue

    # Check if at max depth boundary
    if [ "$depth" -le 1 ]; then
      echo "${size_kb}"$'\t'"${child}" >> "$RESULT_FILE"
      continue
    fi

    # Check for direct regular files (leaf files), ignoring hidden dotfiles
    local has_files
    has_files="$(find "$child" -maxdepth 1 -mindepth 1 -type f ! -name '.*' 2>/dev/null | head -1)"

    if [ -n "$has_files" ]; then
      # Has non-hidden leaf files → this is a meaningful directory, record it
      echo "${size_kb}"$'\t'"${child}" >> "$RESULT_FILE"
      continue
    fi

    # Check for subdirectories
    local has_dirs
    has_dirs="$(find "$child" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | head -1)"

    if [ -z "$has_dirs" ]; then
      # Empty dir or no subdirs → record
      echo "${size_kb}"$'\t'"${child}" >> "$RESULT_FILE"
      continue
    fi

    # Pass-through: only subdirs, no leaf files → recurse
    drill_down "$child" $((depth - 1))
  done < <(du -k -d 1 "$dir" 2>/dev/null)
}

# ── Run analysis ────────────────────────────────────────────
echo "Analyzing disk usage for: $TARGET_DIR (max depth: $MAX_DEPTH, top: $TOP_N)..." >&2

drill_down "$TARGET_DIR" "$MAX_DEPTH"

# ── Calculate total ─────────────────────────────────────────
TOTAL_KB="$(du -sk "$TARGET_DIR" 2>/dev/null | awk '{print $1}')"

# ── Output results ──────────────────────────────────────────
echo "DISK_ANALYSIS_RESULT"
echo "TARGET_DIR=$TARGET_DIR"
echo "TOTAL_KB=$TOTAL_KB"
echo "MAX_DEPTH=$MAX_DEPTH"
echo "TOP_N=$TOP_N"
echo "---"

count=0
sort -t$'\t' -k1,1rn "$RESULT_FILE" | while IFS=$'\t' read -r size_kb path; do
  [ -z "$path" ] && continue
  count=$((count + 1))
  if [ "$count" -gt "$TOP_N" ]; then
    break
  fi

  hr="$(human_size "$size_kb")"

  if [ "$TOTAL_KB" -gt 0 ]; then
    pct="$(awk "BEGIN {printf \"%.1f\", $size_kb * 100 / $TOTAL_KB}")"
  else
    pct="0"
  fi

  echo "${hr}"$'\t'"${pct}%"$'\t'"${path}"
done

echo "---END---"
