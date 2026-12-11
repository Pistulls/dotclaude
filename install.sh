#!/usr/bin/env bash
# Set up this machine to use dotclaude:
#   1. symlink global/CLAUDE.md to ~/.claude/CLAUDE.md
#   2. register the dotclaude marketplace in ~/.claude/settings.json and enable every plugin it lists
#
# Safe to re-run. Anything replaced is backed up to <file>.bak.<timestamp> first. Other settings are
# left alone, and a plugin you have switched off (set to false) stays off.
# Needs jq for step 2 (brew install jq).
set -euo pipefail

repo="$(cd "$(dirname "$0")" && pwd)"
target="$HOME/.claude"
settings="$target/settings.json"
mkdir -p "$target"

backup() { # backup <file>: copy aside before changing it
  local bak="$1.bak.$(date +%Y%m%d%H%M%S)"
  cp -p "$1" "$bak"; echo "backup  $1 -> $bak"
}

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

# GitHub owner/repo for the marketplace source, from this clone's origin remote.
github_repo() {
  local url
  url="$(git -C "$repo" remote get-url origin 2>/dev/null || true)"
  url="${url%.git}"
  case "$url" in
    git@github.com:*) echo "${url#git@github.com:}" ;;
    https://github.com/*) echo "${url#https://github.com/}" ;;
    ssh://git@github.com/*) echo "${url#ssh://git@github.com/}" ;;
    *) echo "Pistulls/dotclaude" ;;
  esac
}

enable_plugins() {
  if ! command -v jq >/dev/null 2>&1; then
    echo "skip    plugins: jq is not installed (brew install jq), then re-run" >&2
    return
  fi
  local manifest="$repo/.claude-plugin/marketplace.json" market plugins gh new
  market="$(jq -r .name "$manifest")"
  plugins="$(jq -c '[.plugins[].name]' "$manifest")"
  gh="$(github_repo)"

  local current='{}'
  if [ -f "$settings" ]; then
    if ! jq -e 'type == "object"' "$settings" >/dev/null 2>&1; then
      echo "error   $settings is not valid JSON; fix it and re-run" >&2
      exit 1
    fi
    current="$(cat "$settings")"
  fi

  new="$(jq --arg m "$market" --arg gh "$gh" --argjson ps "$plugins" '
    .extraKnownMarketplaces[$m] = {source: {source: "github", repo: $gh}}
    | reduce ($ps[] | "\(.)@\($m)") as $k (.;
        if (.enabledPlugins // {}) | has($k) then . else .enabledPlugins[$k] = true end)
  ' <<<"$current")"

  if [ "$(jq -S . <<<"$current")" = "$(jq -S . <<<"$new")" ]; then
    echo "ok      $settings ($market plugins already set up)"
    return
  fi
  [ -f "$settings" ] && backup "$settings"
  printf '%s\n' "$new" >"$settings.tmp" && mv "$settings.tmp" "$settings"
  echo "updated $settings: marketplace $market ($gh)"
  jq -r --arg m "$market" '.enabledPlugins | to_entries[] | select(.key | endswith("@" + $m))
    | "        \(.key): \(if .value then "on" else "off (left as you set it)" end)"' <<<"$new"
}

link "$repo/global/CLAUDE.md" "$target/CLAUDE.md"
enable_plugins

echo
echo "Start a new Claude Code session and accept the prompt to install the $(jq -r .name "$repo/.claude-plugin/marketplace.json" 2>/dev/null || echo dotclaude) plugins."
