# dotclaude

My personal Claude Code setup: skills, hooks, commands and conventions shared
across all my repos. It's public so any agent can fetch it, and you're welcome to use or adapt it,
but it's tuned for me.

## What's in here

Everything is one plugin, `pistulls`, so every skill and command is `/pistulls:<name>`.

| Kind | What |
|---|---|
| Skills | `architecture-design`: `/pistulls:architecture-design` |
| Commands | (none yet) |
| Hooks | `pkg-guard`: pnpm supply-chain guard (see below) |

Plus `global/CLAUDE.md`, instructions that apply on every repo on my machines.

## Use in a repo (works for local, cloud and CI agents)

Copy `templates/project-settings.json` into the repo as `.claude/settings.json`
(or merge it into the existing one) and remove any plugins that repo doesn't need.
Agents opening the repo will be prompted to install the plugins.

Pull updates with:

```text
/plugin marketplace update dotclaude
```

## pkg-guard

Part of the `pistulls` plugin. It only acts in pnpm projects (a `pnpm-lock.yaml` or
`pnpm-workspace.yaml` in the configured dir) and stays silent everywhere else.

- **Blocks** npm/npx/yarn/bun installs, `pnpm dlx`, command-line overrides of
  `minimumReleaseAge`/`allowBuilds`, hand edits to `pnpm-lock.yaml`, and any package on the repo's deny list.
- **Asks** before `pnpm add/update/install <pkg>`, pnpm/npm config changes, and edits to manifests,
  `pnpm-workspace.yaml`, `.npmrc`, `.claude/settings*.json`, `.claude/hooks/` or `.claude/pkg-guard.conf`.
- **Audits** after pnpm dependency commands and on Stop when dependency files changed. High/critical advisories
  always block. Moderate and lower block only when a fix is installable under `minimumReleaseAge`.

It's a guard rail, not a sandbox: it matches command text, so it catches the usual ways an agent adds or runs a
package, not a deliberate attempt to get round it. Keep `minimumReleaseAge` and `allowBuilds` in
`pnpm-workspace.yaml` as the real policy.

Optional per-repo config: copy `templates/pkg-guard.conf` to `.claude/pkg-guard.conf`
(`dir`, `deny_packages`, `deny_reason`). Needs `jq`, `git` and `pnpm`.

Manual check, from a repo root: `<path-to-dotclaude>/plugins/pistulls/hooks/scripts/pkg-guard.sh audit`.

## Set up a machine (every repo, plus global CLAUDE.md)

```bash
git clone https://github.com/Pistulls/dotclaude.git ~/Dev/dotclaude
~/Dev/dotclaude/install.sh
```

`install.sh` symlinks `global/CLAUDE.md` to `~/.claude/CLAUDE.md`, then adds the dotclaude marketplace to
`~/.claude/settings.json` and enables the plugins in `marketplace.json` (just `pistulls`). Other settings are left alone,
a plugin you've set to `false` stays off, and anything it replaces is backed up first. Safe to re-run,
e.g. after adding a plugin. Needs `jq`. Then start a new Claude Code session and accept the install prompt.

Skills are namespaced by the plugin name: `/pistulls:architecture-design`. To try local edits before pushing:
`claude --plugin-dir ~/Dev/dotclaude/plugins/pistulls`.

## Layout

```text
.claude-plugin/marketplace.json   lists the plugins below
plugins/<name>/
  .claude-plugin/plugin.json      plugin manifest (bump version on changes)
  skills/<skill>/SKILL.md         skills
  commands/*.md                   slash commands (none yet)
  agents/*.md                     subagents (none yet)
  hooks/hooks.json                hooks; scripts use ${CLAUDE_PLUGIN_ROOT}
global/CLAUDE.md                  symlinked to ~/.claude/CLAUDE.md by install.sh
templates/                        files to copy into projects
```

## Adding things

All under `plugins/pistulls/`; bump `version` in `.claude-plugin/plugin.json` when you change something.

- **Skill:** `skills/<name>/SKILL.md` with `name` and a specific `description` frontmatter → `/pistulls:<name>`.
- **Command:** `commands/<name>.md` → `/pistulls:<name>`.
- **Agent:** `agents/<name>.md`.
- **Hook:** add to `hooks/hooks.json` and put the script in `hooks/scripts/` (make it executable).

This repo is public: no secrets, internal hostnames or client/project names.
