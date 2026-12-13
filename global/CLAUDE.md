# Global instructions

Applies to every repo on machines where `install.sh` has been run.
Keep this short: put language- or task-specific guidance in skills instead.

- Prefer small, reviewable changes.
- Run the project's tests before saying work is done.
- Never commit secrets or `.env` files.

## Architecture design

When asked to design or document a system architecture before writing code, or when a repo has a `Design/` folder of area docs and `.drawio` diagrams, load the `architecture-design` skill (`/pistulls:architecture-design`) and follow it. In short:

- Work one area at a time, at the user's pace. The user makes every decision: recommend, then wait for a go-ahead before recording. Nothing is a decision until the user has confirmed it.
- Each area has `README.md` (status, index, links), `design.md` (decisions and diagrams), `open.md` (open questions and options), `spec.md` (domain facts, kept up to date; when background is missing, ask for it and summarise the answer here; spec is a guiding first step, not decisions) and `archive.md` (options not taken).
- Roll every decision up to the top-level `Design/README.md` as a one-liner, and rebuild each top-level diagram page (Full, Stack, Shape) by joining the same page of every area into one connected diagram (not side by side).
- An area that needs breaking down gets sub-areas with the same files; each level rolls up to the one above.
- A new area (or sub-area) is opened in a branched agent: a session forked from the current one that bootstraps the area's `README.md` and `spec.md`, then asks the user about context.
- Diagrams are `.drawio` files with Full, Stack and Shape pages (most to least detail), exported to SVG and embedded in the Markdown.
