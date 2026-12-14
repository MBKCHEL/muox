#!/usr/bin/env bash
set -euo pipefail

# Regenerates the bundle table in index.html from *.bundle files in this directory.
# Usage: ./generate.sh

cd "$(dirname "$0")"

rows_file="$(mktemp)"
trap 'rm -f "$rows_file"' EXIT

shopt -s nullglob
bundles=( *.bundle )
shopt -u nullglob

detect_kind() {
  local f="$1"
  local base
  base="$(basename "$f")"

  # Explicit naming wins.
  if [[ "$base" == *mirror* ]]; then
    echo "mirror"
    return
  fi

  # Heuristic: mirror bundles usually carry refs outside the usual heads/tags/remotes/notes
  # set (e.g. refs/pull/*, refs/merge-requests/*). A bare HEAD line is common in normal bundles.
  if git bundle list-heads "$f" 2>/dev/null | awk '{print $2}' \
      | grep -v '^HEAD$' \
      | grep -qvE '^refs/(heads|tags|remotes|notes)/'; then
    echo "mirror"
  else
    echo "bundle"
  fi
}

if [ ${#bundles[@]} -eq 0 ]; then
  cat > "$rows_file" << 'ROW'
              <tr class="empty">
                <td colspan="5">No bundles yet.</td>
              </tr>
ROW
else
  # Sort by mtime, newest first.
  while IFS= read -r f; do
    name="$(basename "$f")"
    size="$(du -h "$f" | awk '{print $1}')"
    mtime="$(date -r "$f" '+%Y-%m-%d %H:%M UTC' -u)"
    kind="$(detect_kind "$f")"
    if command -v sha256sum >/dev/null 2>&1; then
      sha="$(sha256sum "$f" | awk '{print $1}')"
    elif command -v shasum >/dev/null 2>&1; then
      sha="$(shasum -a 256 "$f" | awk '{print $1}')"
    else
      sha="(sha256 unavailable)"
    fi
    # HTML-escape the name minimally.
    esc_name="${name//&/&amp;}"
    esc_name="${esc_name//</&lt;}"
    esc_name="${esc_name//>/&gt;}"
    printf '              <tr>\n' >> "$rows_file"
    printf '                <td class="name"><a href="%s" download>%s</a></td>\n' "$esc_name" "$esc_name" >> "$rows_file"
    printf '                <td class="kind">%s</td>\n' "$kind" >> "$rows_file"
    printf '                <td class="size">%s</td>\n' "$size" >> "$rows_file"
    printf '                <td class="date">%s</td>\n' "$mtime" >> "$rows_file"
    printf '                <td class="hash">%s</td>\n' "$sha" >> "$rows_file"
    printf '              </tr>\n' >> "$rows_file"
  done < <(ls -1t *.bundle)
fi

# Replace the block between markers.
awk -v rows="$rows_file" '
  /<!-- BUNDLE_ROWS -->/ {
    print
    while ((getline line < rows) > 0) print line
    skip=1
    next
  }
  /<!-- \/BUNDLE_ROWS -->/ { skip=0 }
  !skip { print }
' index.html > index.html.tmp

mv index.html.tmp index.html
echo "Updated index.html with ${#bundles[@]} bundle(s)."
