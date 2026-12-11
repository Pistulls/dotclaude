# dotclaude

My personal Claude Code setup: skills, hooks, commands and conventions shared
across all my repos. It's public so any agent can fetch it, but it's tuned for me.

## What's in here

| Plugin | Contains |
|---|---|
| `conventions` | Skills: `architecture-design` |
| `hooks` | Guard-rail hooks (none yet) |
| `workflows` | Slash commands and agents (none yet) |

Plus `global/CLAUDE.md`, instructions that apply on every repo on my machines.

## Use in a repo (works for local, cloud and CI agents)

Copy `templates/project-settings.json` into the repo as `.claude/settings.json`
(or merge it into the existing one) and remove any plugins that repo doesn't need.
Agents opening the repo will be prompted to install the plugins.

Pull updates with:

```
/plugin marketplace update dotclaude
```

## Use on a machine (global CLAUDE.md)

```bash
git clone git@github.com:Pistulls/dotclaude.git ~/dev/dotclaude
~/dev/dotclaude/install.sh
```

## Layout

```
.claude-plugin/marketplace.json   lists the plugins below
plugins/<name>/
  .claude-plugin/plugin.json      plugin manifest (bump version on changes)
  skills/<skill>/SKILL.md         skills
  commands/*.md                   slash commands
  agents/*.md                     subagents
  hooks/hooks.json                hooks; scripts use ${CLAUDE_PLUGIN_ROOT}
global/CLAUDE.md                  symlinked to ~/.claude/CLAUDE.md
templates/                        files to copy into projects
```

## Adding things

- **Skill:** `plugins/conventions/skills/<name>/SKILL.md` with `name` and a specific `description` frontmatter.
- **Command:** `plugins/workflows/commands/<name>.md`, available as `/<name>`.
- **Hook:** add to `plugins/hooks/hooks/hooks.json` and put the script in `hooks/scripts/` (make it executable).

This repo is public: no secrets, internal hostnames or client/project names.
