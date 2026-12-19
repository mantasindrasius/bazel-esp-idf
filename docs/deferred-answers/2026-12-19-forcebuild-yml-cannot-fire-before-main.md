# 2026-12-19 — `forcebuild.yml` cannot fire on this PR: an `issue_comment` workflow must exist on the default branch, and this PR is what puts it there

**Kind:** Technical
**Source:** `docs/1-WIP/2026-12-19-esp-idf-n1-bootstrap.md` (PR #1, stack `#esp-idf` node 1/10)
**Asked by:** `/green #glm` row `[wf 2]` — implementer run, `#yolo`, glm-5.2
**Touches:** `.github/workflows/forcebuild.yml`, `.github/workflows/ci.yml`
**Status:** Awaiting review
**Decision:** a) dispatch `ci.yml` by hand for this PR's proof; forcebuild.yml self-activates at merge

## Question

The changeset's CI acceptance is "`ci.yml` green on this PR (`#forcebuild` comment while
draft)". The comment was posted
([#issuecomment-7869581180](https://github.com/mantasindrasius/bazel-esp-idf/pull/1#issuecomment-7869581180)),
but **no `Force build` run started**: GitHub only triggers `issue_comment` workflows from the
version of the file on the **default branch** (`main`), and both `forcebuild.yml` and `ci.yml`
are new on this branch — `main` has only `docs-wip-wrap-check.yml`. The first PR of the stack
cannot be force-built by the very workflow it introduces.

## Options as asked

| | Option | Consequence |
|---|---|---|
| a) **(recommended)** | Prove `ci.yml` on this PR with a manual `workflow_dispatch` on the head branch (`gh workflow run ci.yml --ref pr-1-esp-idf`) — the exact event `forcebuild.yml` sends, from the exact file the PR adds | The acceptance (`ci.yml` green on the PR) is met with the same trigger type; `forcebuild.yml`'s own wiring stays untested until merge, where it activates by itself |
| b) | Ready the PR so the `pull_request` CI runs | Readying is `/pr-wrap`'s act at the end of the preset, not the green row's; a draft PR is the planned state of the branch right now |
| c) | Merge a stub to `main` first so the workflow exists | Breaks the repo boundary: direct commits to `main` are forbidden |

**Asker's pick:** a) — the acceptance is about `ci.yml` being green on this PR; the dispatch
mechanism is identical, and the limitation self-resolves when this PR merges.

## What was built on it

- Run [50504526829](https://github.com/mantasindrasius/bazel-esp-idf/actions/runs/50504526829)
  (`workflow_dispatch`, `pr-1-esp-idf` @ `36e4401`): `root (build + test)`,
  `discover examples`, `example (esp_idf_legacy)` — all success.
- The last `[wf 2]` acceptance TODO in the changeset cites this run.
- `forcebuild.yml` is copied from `bazel_cc_hermetic@c924475` verbatim (adapted to dispatch only
  `ci.yml`); its `issue_comment` wiring has run there for many PRs.

## To override

- Pick (b): mark PR #1 ready before `/pr-wrap` — CI then runs on the `pull_request` event from
  this branch's own `ci.yml`. No code changes.
- Pick (c): put `ci.yml` + `forcebuild.yml` on `main` out-of-band, then re-comment `#forcebuild`
  on a later draft PR. Needs a developer-approved direct `main` commit.
