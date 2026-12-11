#!/usr/bin/env bash
# Package supply-chain guard for Claude Code sessions (wired by this plugin's hooks.json).
#
#   pre-bash   PreToolUse/Bash: deny npm/npx/yarn/bun installs, pnpm dlx and policy bypass flags;
#              deny packages on the project's deny list; ask before pnpm add/update,
#              `pnpm install <pkg>`, config changes, or shell writes to package policy files.
#   pre-edit   PreToolUse/Edit|Write: ask before editing package manifests, pnpm policy files,
#              Claude settings/hooks or this guard's config; deny hand edits to pnpm-lock.yaml.
#   post-bash  PostToolUse/Bash: after a pnpm dependency command, `pnpm audit` must pass the
#              policy below or the result is fed back to Claude to fix or revert.
#   stop       Stop: if manifests/lockfile differ from HEAD, `pnpm audit` must pass to finish.
#   audit      Manual: print the policy verdict for the current lockfile (exit 0 clean, 1 blocking,
#              2 could not verify, 3 tolerated advisories only). Run from the project root.
#
# Audit policy: high/critical advisories always block. Moderate and below block only when a fix is
# installable - the registry has a version in the advisory's patched range that is at least
# minimumReleaseAge old. Otherwise (no patched release yet, or only one too new to install) the
# advisory is tolerated and reported in a system message, so an upstream gap never traps a session.
#
# The guard only acts in pnpm projects: <dir>/pnpm-lock.yaml or <dir>/pnpm-workspace.yaml must
# exist. Everywhere else every mode exits 0 at once.
#
# Per-project config (optional): .claude/pkg-guard.conf at the repo root, `key=value` lines, read
# as data (never sourced):
#   dir=Website                    pnpm project dir, relative to the repo root (default: .)
#   deny_packages=openai|@ai-sdk/[^[:space:]]+
#                                  ERE of package names `pnpm add/install` may never install
#   deny_reason=Why they're denied  shown to Claude when a deny_packages match blocks a command
#
# pnpm-workspace.yaml carries the rest of the policy: minimumReleaseAge (strict) and allowBuilds.
# Needs bash, jq, git and pnpm.
set -euo pipefail

mode="${1:?mode}"
input=""
[[ "$mode" == audit ]] || input="$(cat)" # hook modes get the event JSON on stdin

if ! command -v jq >/dev/null 2>&1; then
  echo "pkg-guard: jq is not installed, so the package guard is not running. Install jq (brew install jq)." >&2
  exit 1 # non-blocking error: shown, but does not stop the session
fi

ROOT="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
cd "$ROOT"

# --- config ------------------------------------------------------------------------------------
PKG_DIR="."
DENY_PACKAGES=""
DENY_REASON="This package is on the project's deny list (.claude/pkg-guard.conf)."
CONF=".claude/pkg-guard.conf"
if [[ -f "$CONF" ]]; then
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ "$line" =~ ^[[:space:]]*(#|$) ]] && continue
    key="${line%%=*}"
    val="${line#*=}"
    key="${key//[[:space:]]/}"
    case "$key" in
      dir) PKG_DIR="$val" ;;
      deny_packages) DENY_PACKAGES="$val" ;;
      deny_reason) DENY_REASON="$val" ;;
    esac
  done <"$CONF"
fi
PKG_DIR="${PKG_DIR%/}"
[[ -z "$PKG_DIR" ]] && PKG_DIR="."

# Not a pnpm project: nothing to guard.
[[ -f "$PKG_DIR/pnpm-lock.yaml" || -f "$PKG_DIR/pnpm-workspace.yaml" ]] || exit 0

# How to refer to the pnpm project in messages and commands.
if [[ "$PKG_DIR" == "." ]]; then
  WS_FILE="pnpm-workspace.yaml"
  PNPM_HINT="pnpm"
else
  WS_FILE="$PKG_DIR/pnpm-workspace.yaml"
  PNPM_HINT="pnpm --dir $PKG_DIR"
fi

decide() { # decide <ask|deny> <reason>
  jq -n --arg d "$1" --arg r "$2" \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: $d, permissionDecisionReason: $r}}'
  exit 0
}

# --- audit -------------------------------------------------------------------------------------
# minimumReleaseAge from pnpm-workspace.yaml, in minutes (0 if unset).
MIN_AGE="$(awk '/^minimumReleaseAge:/ {print $2}' "$WS_FILE" 2>/dev/null || true)"
MIN_AGE="${MIN_AGE:-0}"

# fix_available <pkg> <patched-range>: is there a published version in <patched-range> that is at
# least MIN_AGE minutes old (so pnpm would actually install it)? Sets FIX_VERSION on success.
# Returns 0 yes, 1 no, 2 could not determine. `pnpm view pkg@range` resolves to the highest match;
# a too-new match narrows the range below it and retries, so an older patched release still counts.
fix_available() {
  local pkg="$1" range="$2" times out v verdict i
  FIX_VERSION=""
  [[ -z "$range" || "$range" == "<0.0.0" ]] && return 1
  times="$(pnpm --dir "$PKG_DIR" view "$pkg" time --json 2>/dev/null)" || return 2
  jq -e 'type == "object"' <<<"$times" >/dev/null 2>&1 || return 2
  for i in 1 2 3 4 5 6; do
    out="$(pnpm --dir "$PKG_DIR" view "${pkg}@${range}" version --json 2>/dev/null)" || return 1 # nothing in range
    v="$(jq -r 'if type == "array" then (.[-1] // "") elif type == "string" then . else "" end' <<<"$out" 2>/dev/null)" || v=""
    [[ -z "$v" ]] && return 1
    verdict="$(jq -r --arg v "$v" --argjson age "$MIN_AGE" \
      '(.[$v] // "" | if . == "" then null else (sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601) end) as $t
       | if $t == null then "unknown" elif (now - $t) >= ($age * 60) then "yes" else "no" end' <<<"$times")"
    case "$verdict" in
      yes) FIX_VERSION="$v"; return 0 ;;
      no) range="$range <$v" ;; # too new to install under minimumReleaseAge; look below it
      *) return 2 ;;
    esac
  done
  return 2
}

# Runs pnpm audit and applies the policy. Sets AUDIT_OUT (one line per advisory plus any error text).
# Returns 0 clean, 1 blocking advisories, 2 could not verify, 3 tolerated advisories only.
audit() {
  local json rc=0 blocking=0 tolerated=0 sev pkg vuln patched url via verdict frc
  set +e
  json="$(pnpm --dir "$PKG_DIR" audit --json 2>&1)"
  rc=$?
  set -e
  AUDIT_OUT=""
  if [[ $rc -eq 0 ]]; then AUDIT_OUT="No known vulnerabilities found"; return 0; fi
  if ! jq -e '.advisories | type == "object"' <<<"$json" >/dev/null 2>&1; then
    AUDIT_OUT="$(tail -10 <<<"$json")"
    return 2
  fi
  while IFS=$'\t' read -r sev pkg vuln patched url via; do
    case "$sev" in
      high | critical)
        verdict="BLOCKS ($sev always blocks)"; blocking=$((blocking + 1)) ;;
      *)
        frc=0
        fix_available "$pkg" "$patched" || frc=$?
        if [[ $frc -eq 0 ]]; then
          verdict="BLOCKS (fix installable: $pkg@$FIX_VERSION)"; blocking=$((blocking + 1))
        elif [[ $frc -eq 1 ]]; then
          verdict="tolerated (no installable fix in '$patched' yet)"; tolerated=$((tolerated + 1))
        else
          verdict="BLOCKS (could not check the registry for a fix)"; blocking=$((blocking + 1))
        fi ;;
    esac
    AUDIT_OUT+="$sev  $pkg $vuln -> $patched  via $via  $url  => $verdict"$'\n'
  done < <(jq -r '.advisories[] | [.severity, .module_name, .vulnerable_versions, .patched_versions, .url,
                   ((.findings[0].paths // [])[0] // "?")] | @tsv' <<<"$json")
  if [[ $blocking -gt 0 ]]; then return 1; fi
  if [[ $tolerated -gt 0 ]]; then return 3; fi
  return 0
}

# One-line summary of the tolerated advisories for a system message.
tolerated_summary() {
  grep -E '=> tolerated' <<<"$AUDIT_OUT" | awk '{print $2 " " $3}' | paste -sd, - | sed 's/,/, /g'
}

tolerated_message() {
  jq -n --arg s "$(tolerated_summary)" --arg c "$PNPM_HINT audit" \
    '{systemMessage: ("pkg-guard: tolerated advisories (moderate or lower, no installable fix yet): " + $s + ". Re-check with `" + $c + "` later.")}'
}

POLICY_FILES='(package\.json|pnpm-lock\.yaml|pnpm-workspace\.yaml|\.npmrc|\.claude/settings[^ ]*\.json|\.claude/hooks/|\.claude/pkg-guard\.conf)'

# --- modes -------------------------------------------------------------------------------------
case "$mode" in
  pre-bash)
    cmd="$(jq -r '.tool_input.command // ""' <<<"$input")"
    b='(^|[;&|(`[:space:]])' # command-word boundary

    if grep -Eq "${b}(npx|pnpx|bunx|yarn)([[:space:]]|$)" <<<"$cmd" ||
      grep -Eq "${b}npm[[:space:]]+(i|install|ci|add|update|up|exec|x|create|init)([[:space:]]|$)" <<<"$cmd" ||
      grep -Eq "${b}bun[[:space:]]+(add|install|i|x|create)([[:space:]]|$)" <<<"$cmd" ||
      grep -Eq "${b}pnpm[[:space:]]+([^;&|]*[[:space:]])?(dlx|create)([[:space:]]|$)" <<<"$cmd"; then
      decide deny "Package installs and remote package execution go through pnpm only (pnpm add / pnpm exec), so the workspace supply-chain policy applies. npm/npx/yarn/bun/pnpm dlx are blocked."
    fi
    if grep -Eq -- '--(config\.)?(minimum-?release-?age|minimumReleaseAge)|--dangerously-allow-all-builds|--allow-build|--unsafe-perm|--no-verify-store-integrity' <<<"$cmd"; then
      decide deny "Overriding the pnpm supply-chain policy (minimumReleaseAge / allowBuilds) from the command line is blocked. Change $WS_FILE with the user's agreement instead."
    fi
    if [[ -n "$DENY_PACKAGES" ]] &&
      grep -Eq "${b}pnpm[[:space:]]+([^;&|]*[[:space:]])?(add|i|install)[[:space:]]" <<<"$cmd" &&
      grep -Eq "[[:space:]](${DENY_PACKAGES})(@[^[:space:]]+)?([[:space:]]|$)" <<<"$cmd"; then
      decide deny "$DENY_REASON"
    fi
    if grep -Eq "${b}(pnpm|npm)[[:space:]]+([^;&|]*[[:space:]])?config[[:space:]]+(set|delete)" <<<"$cmd"; then
      decide ask "pnpm/npm config change: could weaken the package policy."
    fi
    if grep -Eq "${b}pnpm[[:space:]]+([^;&|]*[[:space:]])?(add|update|up|upgrade)([[:space:]]|$)" <<<"$cmd" ||
      grep -Eq "${b}pnpm[[:space:]]+([^;&|]*[[:space:]])?(i|install)[[:space:]]+[^-;&|[:space:]]" <<<"$cmd"; then
      decide ask "Dependency change - check the package name(s) before it installs: $cmd"
    fi
    if grep -Eq "$POLICY_FILES" <<<"$cmd" &&
      grep -Eq '(>|sed[[:space:]]+-i|tee|[[:space:]]mv[[:space:]]|[[:space:]]cp[[:space:]]|rm[[:space:]]|python|node[[:space:]]+-e|perl)' <<<"$cmd"; then
      decide ask "Shell command appears to modify a package manifest, lockfile, pnpm policy, Claude settings or the package guard's config."
    fi
    exit 0
    ;;

  pre-edit)
    path="$(jq -r '.tool_input.file_path // .tool_input.notebook_path // ""' <<<"$input")"
    case "$path" in
      */pnpm-lock.yaml)
        decide deny "pnpm-lock.yaml is generated - change dependencies with pnpm, never by hand." ;;
      */package.json | */pnpm-workspace.yaml | */.npmrc | */.claude/settings.json | */.claude/settings.local.json | */.claude/hooks/* | */.claude/pkg-guard.conf)
        decide ask "Edit to a package manifest, pnpm policy, Claude settings or the package guard's config: $path" ;;
    esac
    exit 0
    ;;

  post-bash)
    cmd="$(jq -r '.tool_input.command // ""' <<<"$input")"
    grep -Eq '(^|[^[:alnum:]_-])pnpm([[:space:]]+[^;&|]*)?[[:space:]](add|i|install|update|up|upgrade|remove|rm|un|uninstall|dedupe|import|clean)([[:space:]]|$)' <<<"$cmd" || exit 0
    rc=0
    audit || rc=$?
    if [[ $rc -eq 1 ]]; then
      {
        echo "pnpm audit has blocking advisories (checked after a pnpm dependency command)."
        echo "If your change caused it: fix it (bump within the major, or a range-scoped override in $WS_FILE) or revert. If it's a newly published upstream advisory, tell the user. Do not finish with blocking advisories."
        tail -40 <<<"$AUDIT_OUT"
      } >&2
      exit 2
    elif [[ $rc -eq 2 ]]; then
      { echo "pnpm audit could not run - dependency change is UNVERIFIED:"; tail -10 <<<"$AUDIT_OUT"; } >&2
      exit 2
    elif [[ $rc -eq 3 ]]; then
      tolerated_message
    fi
    exit 0
    ;;

  stop)
    # Dependency files in the pnpm project, including workspace packages one level down.
    dep_files=("$PKG_DIR/package.json" "$PKG_DIR/*/package.json" "$PKG_DIR/pnpm-lock.yaml" "$PKG_DIR/pnpm-workspace.yaml" "$PKG_DIR/.npmrc")
    git diff --quiet HEAD -- "${dep_files[@]}" 2>/dev/null &&
      [[ -z "$(git ls-files --others --exclude-standard -- "${dep_files[@]}" 2>/dev/null)" ]] && exit 0
    rc=0
    audit || rc=$?
    if [[ $rc -eq 1 ]]; then
      {
        echo "Dependency files changed and pnpm audit has blocking advisories. Fix them or revert"
        echo "(git checkout -- the changed package.json / pnpm-lock.yaml files, then $PNPM_HINT install) before finishing."
        tail -40 <<<"$AUDIT_OUT"
      } >&2
      exit 2
    elif [[ $rc -eq 2 ]]; then
      # Can't reach the registry: don't trap the session, but tell the user.
      jq -n --arg c "$PNPM_HINT audit" \
        '{systemMessage: ("pkg-guard: dependency files changed but pnpm audit could not run - run `" + $c + "` before committing.")}'
    elif [[ $rc -eq 3 ]]; then
      tolerated_message
    fi
    exit 0
    ;;

  audit)
    rc=0
    audit || rc=$?
    printf '%s\n' "$AUDIT_OUT"
    case "$rc" in
      0) echo "verdict: clean" ;;
      1) echo "verdict: BLOCKING advisories" ;;
      2) echo "verdict: could not verify" ;;
      3) echo "verdict: tolerated advisories only (moderate or lower, no installable fix)" ;;
    esac
    exit "$rc"
    ;;

  *)
    echo "pkg-guard: unknown mode $mode" >&2
    exit 1
    ;;
esac
