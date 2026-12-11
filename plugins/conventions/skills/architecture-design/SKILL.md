---
name: architecture-design
description: Use when designing or documenting a system architecture in a repo before code is written, working through it area by area (and sub-area) with the user - comparing options, recording decisions, keeping area docs and draw.io diagrams in step, or rolling area decisions up into a top-level architecture overview. Also use when a repo has a Design/ folder with README, design.md, open.md, spec.md or .drawio files.
---

# Architecture design

## Overview

An architecture is designed incrementally, one area at a time, at the user's pace. The user makes every decision. Your job is to research, explain, compare options against the criteria, and record what was decided, in Markdown with draw.io diagrams embedded as SVG.

**Core principle:** the top level holds only what was decided. Detail, options and trade-offs live in area folders, and each decision is rolled up to the top level as a one-liner and a diagram. Within an area folder, the same pattern can repeat as sub-areas when an area needs breaking down further. Each level rolls up to the one above it.

## Working rules

- **The user decides.** Never record a decision, start a new area, or draw a diagram the user hasn't asked for. Present options with a recommendation, then wait.
- **Explain when asked, record when told.** "Explain X" or "compare X and Y" gets an answer in chat, not a doc change. "Record X", or "yes" to your closing question, gets a doc change.
- **Judge every option against the criteria** in the top-level README (for example cost, local parity, scalability). Put numbers on cost: per day and per month for the expected run profile.
- **Plan for scale, don't build it.** Note the scaling path in a decision's consequences.
- **Stay at architecture level.** Implementation details (config wiring, deploy scripts, AMIs, build flags) are left for implementation planning. Mention one only when it would change a decision.
- **Keep docs terse.** Decided content only in `design.md`; options only in `open.md`; rejected options in `archive.md`. When something is no option at all (a closed product, irrelevant), delete it rather than archive it.
- **No code during design.** Until the initial design is finished, the only artefacts are Markdown and `.drawio` files, plus exported images.
- **Commit in small steps:** one decision or one restructure per commit, with the diagram export in the same commit.

## File structure

```
Design/
  README.md            Source of truth: goal, scope, criteria, decision one-liners, areas table, overview diagram
  architecture.drawio  Top-level diagram: decisions only
  conventions.md       This project's copy of these rules (optional)
  scope.md             What is out of scope for the whole system
  images/              Exported SVG snapshots of every diagram page
  <area>/
    README.md          Status line, index of the area's files, links to other areas, anything else
    design.md          Decided and locked in: decisions with IDs, area diagrams embedded
    open.md            Open questions with the options in play and their trade-offs
    spec.md            Background on the problem domain: facts, limits, examples, costs
    archive.md         Options considered and not taken, each linked to the decision that rejected it
    <area>.drawio      Diagram source: a Simple page and a Details page
    <sub-area>/        Same files as an area, one level down (see Sub-areas)
```

A new area starts with `README.md` and `spec.md` (see Starting a new area). Create its other files only when they have content.

## What goes where

| File | Contains | Never contains |
|---|---|---|
| Top-level `README.md` | One line per decision, linking to the area's `design.md#<id>`; areas table with status; overview diagram | Alternatives, trade-offs, reasoning |
| `<area>/README.md` | `Status: **In discussion.** N decisions made. Open: ...`; files table; "Links to other areas" | Decisions or options |
| `<area>/design.md` | Decisions (format below), Simple and Details diagrams | Options still open |
| `<area>/open.md` | Each open question: options, trade-offs, costs, your recommendation | Decided content |
| `<area>/spec.md` | Concise bullets or tables under category headings: the problem, platform facts and limits, costs | Decisions, opinions |
| `<area>/archive.md` | Rejected options: "Rejected by [ID](design.md#...)", what it was, main points | Options that were never viable |

Status values: Not started, In discussion, Decided.

### Decision format (in `design.md`)

```markdown
### FE-3: Next.js calls each service directly, using service discovery

One or two sentences, or a small table, saying what was decided.

- **Why:** the reasons, against the criteria. Short bullets.
- **Consequence:** what this forces or leaves open, including the scaling path.
```

IDs are an area prefix plus a number (`FE-1`, `ENV-2`). The heading text becomes the anchor every other file links to, so fix its links if you ever rename a heading.

### spec.md is updated continuously

Whenever research or discussion turns up a fact about the problem domain (a platform limit, a price, how a framework behaves, the run profile), add it to the area's `spec.md` in the same piece of work. Give prices with region and date. Facts that only matter for a rejected option stay in `archive.md`, and spec links to them.

**Spec is guidance, not decisions.** What's in `spec.md`, including what the user first said they want, is a starting point for exploring options. Use it to inform recommendations, but don't present it as something already decided or cite it as a decision. It becomes a decision only after the user has iterated on it and confirmed it; it then goes in `design.md` with an ID.

**Ask when background is missing.** If an option can't be judged because the context isn't known (the run profile, expected traffic, who uses it, constraints, existing systems), ask the user before recommending. Summarise the answer into `spec.md` as bullets, in your own words.

## Starting a new area

When the skill is invoked for a new area (or sub-area), start a **branched agent** for it: a new session forked from the current conversation, so it inherits the design context so far, and one the user can talk to directly. In Claude Code, that is a new session with forked context. A background subagent that can't ask the user questions is not enough. If the harness can't start one, do the same steps in the current session.

The branched agent:

1. **Bootstraps the area files:**
   - `<area>/README.md`: status `In discussion`, a one-line description of the area, a files table, and an empty "Links to other areas" section.
   - `<area>/spec.md`: what is already known about the area from the conversation and the parent docs, as bullets under category headings.
   - A row for the area in the level above's areas table.
   - Committed as one small commit.
2. **Asks about context.** Before exploring any options, it asks the user the questions needed to judge them: the problem the area solves, who or what uses it, expected load, constraints, existing systems, and anything the criteria need (for example cost limits). A few focused questions at a time.
3. **Summarises the answers into `spec.md`,** then continues with the steps below.

## How an area is worked through

1. **Open the area** in a branched agent (see Starting a new area).
2. **Explore.** Research the question and put the options in `open.md` with costs and trade-offs against the criteria. Answer follow-up questions in chat, adding new facts to `spec.md`.
3. **Narrow.** When the user rules options out, record that as a decision (for example "hosting shortlist is A or B"), move the rejected options to `archive.md`, and keep `open.md` focused on what's left.
4. **Decide.** On the user's go-ahead, write the decision in `design.md`, remove the question from `open.md`, archive the options not taken, and update the area status line.
5. **Draw.** Update the area's `.drawio` (Simple and Details pages) and re-export.
6. **Roll up** with the checklist below.

When a decision changes an earlier one's consequences (for example a later decision provides what an earlier one lacked), edit the earlier consequence to point at the new decision.

### Sub-areas

Split an area into sub-areas when the user asks, or suggest it when an area has grown too big for one Details diagram or its open questions are really separate topics (for example auth inside the web front end).

- A sub-area is a folder inside its area with the same files: `README.md`, `design.md`, `open.md`, `spec.md`, `archive.md`, `<sub-area>.drawio`. Its images go in the same top-level `images/` folder, named `<area>-<sub-area>-<page>.svg`.
- Its decision IDs get their own prefix (for example `AUTH-1`), listed in the parent area's README.
- The parent area's README lists each sub-area, with its status, in its files table.
- **Rolling up goes one level at a time.** A sub-area decision gets a one-line summary in the parent area's `design.md`, linking down to it, and the parent area's Details diagram shows the sub-area's Simple page content. It reaches the top-level README and diagram only if it shows at that level.

### Roll-up checklist (every decision)

"The level above" is the top level for an area, and the parent area for a sub-area.

- [ ] One-line summary in the level above, linking to `<area>/design.md#<id>`
- [ ] Status updated in the area's README and in the level above's areas table
- [ ] The level above's diagram rebuilt if the decision shows there (it is assembled from each area's or sub-area's Simple page)
- [ ] Cross-area effects noted under "Links to other areas" in each affected area README
- [ ] All diagram pages re-exported; every relative link and anchor still resolves
- [ ] Committed

## Diagrams

Each area `.drawio` has two pages:

- **Simple:** three to five boxes naming the technology choices and how the parts connect. The top-level `architecture.drawio` reuses this page, so keep it at overview level.
- **Details:** everything decided so far: cloud boundaries, networks, services with icons, labelled connections citing decision IDs, costs, the local-dev equivalent, and a key.

Style: solid lines and borders for decided; dashed for open, example or not designed yet. A key on every Details page. Decision IDs in labels.

The top-level diagram puts each area's Simple page content side by side, with each area box linked to its area README.

Embed every page in Markdown as an exported SVG, in the area's `design.md`:

```markdown
![Web front end: simple](../images/frontend-simple.svg)

![Web front end: details](../images/frontend-details.svg)

Source diagram: [frontend.drawio](frontend.drawio) (pages: Simple, Details)
```

How to build, export and check diagrams: [drawio.md](drawio.md).

## Common mistakes

| Mistake | Instead |
|---|---|
| Recording a decision because the analysis pointed to it | Recommend, then ask; record on "yes" |
| Writing the options comparison into the README or design.md | Options go in `open.md`; rejected ones to `archive.md` |
| Long prose in docs | A table, bullets, or a diagram |
| Learning a domain fact in chat and not writing it down | Add it to `spec.md` in the same step |
| Treating `spec.md` content or the user's first ideas as decisions | Treat them as a guide; a decision exists only once the user confirms it and it has an ID in `design.md` |
| Guessing at missing context (traffic, users, constraints) to make a recommendation | Ask the user, then summarise the answer into `spec.md` |
| Updating an area but not the top level | Run the roll-up checklist |
| Drawing the next area before the user asks | Draw only what's decided or asked for |
| Exporting without looking at the render | Export a PNG and read it; fix overlaps before committing |
| Archiving an option that was never possible | Delete it |
| Raising implementation details as open questions | Leave them for implementation planning |
