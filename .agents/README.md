# Agents Guide

`.agents/` is the **single home** for this repo's assistant guidance. Claude Code, Cursor and
Codex read the same files from here; `.claude/skills` and `.claude/commands` are symlinks into
this directory.

## Layout

- `.agents/commands/*.md` → slash-command entrypoints (`/plan-red`, `/green`, `/pr-wrap`, `/yolo`, …)
- `.agents/skills/*/SKILL.md` → reusable workflows
- `.agents/skills/*/references/*.md` → supporting guidance for that skill
- `.agents/skills/*/scripts/*` → scripts a skill runs (for example `cursor-subagent/scripts/cursor-agent.sh`)

## Skills

| Skill | What it is |
|---|---|
| `pr-lifecycle` | The `[wf]` workflow rows, presets, step contract, halts, summaries, and the draft → ready wrap |
| `behaviour-modifiers` | The `#tags`: `#yolo`, `#ask`, `#automerge`, `#cursor-subagent` / `#composer`, `#glm` |
| `cursor-subagent` | Offload implementation rows to the Cursor `agent` CLI (Composer or `glm-5p3-flash`) |
| `deferred-work` | File-per-item records: `docs/todo/`, `docs/code-issues/`, `docs/deferred-answers/` |
| `planning` | Planning phase, feature docs and the architecture doc |
| `pr` | How PRs are opened and described |
| `pr-stack` | Stacks of dependent PRs with the `gh stack` extension |

## Notes

- The skills and commands are installed from https://github.com/mantasindrasius/skills
  (`<skills checkout>/install .`; `.agents/skills.lock` records the version and the installed paths).
  Change a shared skill in that repo and re-run the install — an edit here is overwritten by the next
  install. A repo-only skill not listed in `skills.lock` stays here and is never touched.
- Never write in `.claude/` — a regular file in `.claude/skills` or `.claude/commands` is drift.
- Repo commands, docs layout and boundaries are in [`AGENTS.md`](../AGENTS.md). Skills and
  commands point there instead of restating them.
