# AGENTS.md

**Project:** `bazel_esp_idf` — hermetic Bazel rules that build ESP-IDF firmware (ESP-IDF v6.1.1)
for Espressif chips. The C/C++ toolchains come from
[`bazel_cc_hermetic`](https://github.com/mantasindrasius/bazel-cc-hermetic); this module adds the
ESP-IDF rules, the prebuilt and source build paths, QEMU boot tests and flashing. Design:
[`docs/superpowers/specs/2026-12-19-bazel-esp-idf-design.md`](docs/superpowers/specs/2026-12-19-bazel-esp-idf-design.md).
Example workspaces under `examples/` test the rules against real ESP-IDF.

Assistant guidance (skills, commands) lives in [`.agents/`](.agents/README.md), installed from
[mantasindrasius/skills](https://github.com/mantasindrasius/skills) — change shared skills there.

## Toolchain

| Action | Command | Notes |
|--------|---------|-------|
| Build | `bazel build //...` | Root module. `bazel` is Bazelisk; it reads `.bazelversion` |
| Test | `bazel test //...` | Root module tests |
| Examples | `tests/run_examples.sh <example>` | `bazel test //...` in one `examples/<name>/` workspace. Without an argument it runs every example — that is CI's job, not a local step |
| Format | `buildifier -r .` on the files the change touched | Only changed files — never reformat the whole repo |
| WIP gate | `scripts/check-unwrapped-wip.sh --base origin/main` | Fails while the branch still adds or changes files under `docs/1-WIP/` |
| Remote CI | `gh pr checks <N> --watch` | GitHub Actions. Build checks run on ready-for-review PRs and `main`; on a draft, a `#forcebuild` PR comment starts them |

**The PR's tests** — what a step runs locally — are scoped:

- the root-module targets in the packages the change touched (`bazel test //esp_idf/...`), and
- the example workspaces the change touched (`tests/run_examples.sh <example>`), and
- when the change edits shared rule code (`esp_idf/`), the **one or two examples that exercise
  the changed path most directly**, named in the step's summary with the reason.

**The full suite is CI's job.** Never run `tests/run_examples.sh` without an argument locally unless
the developer asks. A source-path ESP-IDF build takes about a minute cold; QEMU is built from
source once and then cached.

**When CI runs.** The build workflows run on `main` and on PRs that are **ready for review** — a
draft runs none of them, only the WIP gate. A step that needs CI proof while its PR is still a
draft posts a PR comment containing `#forcebuild` (push first, comment after).

## Judgment Boundaries

**NEVER**
- Let a build use the host compiler, host headers, host libc, host Python, host libraries or host
  `git`. Every workspace sets `--repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1`; never remove it to
  make a build pass. Compilers come from `bazel_cc_hermetic`, Python from `rules_python`, cmake and
  ninja from pinned `rules_foreign_cc` binaries, QEMU is built from source
- Let a build action download anything (IDF Component Manager runs with `IDF_COMPONENT_MANAGER=0`;
  managed components are pinned by the module extension)
- Hardcode `external/<repo>/…` paths — repo names are canonical under bzlmod. Use `Label`s
- Add fallbacks without explicit developer consent
- Use `--no-verify` when committing or pushing
- Amend commits — create a new commit
- Commit secrets or tokens
- Edit stable docs under `docs/` (other than the deferred-work records) directly in a change that
  has a changeset — the change's docs go through `docs/1-WIP/` and are applied at wrap time
  (`/wrap-context-docs`). Exceptions, written directly: `docs/todo/`, `docs/code-issues/`,
  `docs/deferred-answers/` (`.agents/skills/deferred-work/SKILL.md`)
- Merge a PR without the developer's merge intent (`#automerge` or their own words — see the
  `behaviour-modifiers` skill)

**ASK**
- Before adding a new external dependency (`bazel_dep`, a new archive, a new Python package)
- Before deleting files that are not part of the planned change

**ALWAYS**
- Challenge the developer's decisions — present alternatives and reasoning
- Pin every downloaded archive with `sha256` (or `integrity`); Python wheels by hash in the locks
- Keep shell scripts POSIX and macOS-compatible (no GNU-only flags such as `grep -P`)
- Mark failing tests or unfinished parts in summaries with visual indicators

## Docs layout

```
docs/
├── 1-WIP/                     ← PRD, changeset, initial-discovery companion — only while the PR is a draft
├── features/<feature>.md      ← stable feature docs: what the module offers and how to use it
├── architecture.md            ← stable developer doc: how the rules work inside
├── changelog/YYYY-MM-DD-<slug>.md   ← history: one entry per user-visible change (from a PRD)
├── changesets/YYYY-MM-DD-<slug>.md  ← history: one entry per wrapped changeset
├── todo/                      ← deferred-work record: work not done, one file per item
├── code-issues/               ← deferred-work record: analyzer findings, one file per issue
├── deferred-answers/          ← deferred-work record: questions a #yolo run decided
└── superpowers/               ← specs/ (designs) and plans/
```

- **Nothing stable links into `1-WIP/`.** A WIP file exists only until its PR wraps. Name
  in-flight work by its PR number. WIP files may link out to stable docs.
- **History entries are terminal.** Nothing stable links to a `changelog/` or `changesets/`
  entry; cite the PR instead. An existing history file is never rewritten. The entries dated
  2026-11-28 came over with the moved example from `bazel_cc_hermetic`.
- `.github/workflows/docs-wip-wrap-check.yml` runs `scripts/check-unwrapped-wip.sh` and fails a
  ready PR that still adds or changes files under `docs/1-WIP/`.

## Development Flow

**The changeset decides the workflow.** Every changeset carries `[wf]` rows — one line per step,
each with its status (⬜ ⏳ ✅ ⛔ ➖), the command that runs it and its TODOs nested under it, read
with one grep. Contract, presets and summary format:
[the `pr-lifecycle` skill](.agents/skills/pr-lifecycle/SKILL.md).

Presets: feature, bugfix, infra — each ends with Wrap (`/pr-wrap`), which opens the PR ready as
its last act.

**Behaviour modifiers** — `#yolo`, `#ask`, `#automerge`, `#cursor-subagent` (`#composer`),
`#glm` — are defined once, in [the `behaviour-modifiers`
skill](.agents/skills/behaviour-modifiers/SKILL.md).

**Stacks** of dependent PRs use the `gh stack` extension and follow
[the `pr-stack` skill](.agents/skills/pr-stack/SKILL.md).

## Git

- Default branch: `main`. Never commit to it directly; work on a branch.
- Merge method: squash. A registered stack merges bottom-up through the stack merge
  (`pr-stack` skill § landing), never `gh pr merge` on a stack member.
