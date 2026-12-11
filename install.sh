#!/usr/bin/env bash
# Symlink machine-wide pieces of this repo into ~/.claude.
# Safe to re-run. Existing files are backed up to <file>.bak.<timestamp>.
set -euo pipefail

repo="$(cd "$(dirname "$0")" && pwd)"
target="$HOME/.claude"
mkdir -p "$target"

link() {
  local src="$1" dst="$2"
  if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
    echo "ok      $dst"; return
  fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    local bak="$dst.bak.$(date +%Y%m%d%H%M%S)"
    mv "$dst" "$bak"; echo "backup  $dst -> $bak"
  fi
  ln -s "$src" "$dst"; echo "linked  $dst -> $src"
}

link "$repo/global/CLAUDE.md" "$target/CLAUDE.md"
