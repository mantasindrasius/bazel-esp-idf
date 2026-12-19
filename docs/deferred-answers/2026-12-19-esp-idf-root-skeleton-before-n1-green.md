# 2026-12-19 — Who creates the root module that the stack's red steps compile against, before n1 is green?

**Kind:** Technical
**Source:** `docs/1-WIP/2026-12-19-esp-idf-n1-bootstrap.md` (PR #1, stack `#esp-idf` node 1/10)
**Asked by:** `/plan-pr-stack` pass 2, n1 guardrail step — planner, `#yolo`
**Touches:** `MODULE.bazel`, `.bazelversion`, `.bazelrc`, `.bazelignore`
**Status:** Awaiting review
**Decision:** a) n1's second commit carries the root skeleton — planner's pick

## Question

n1 is an Infra node, so its planning commits normally hold only the plan and a recorded baseline,
and the root module it owns arrives with its Implement row. But `main` has no `MODULE.bazel` at
all, and every node above n1 (n2–n9 are Feature nodes) must, in pass 2, write stubs and failing
tests and prove that `bazel build //...` still passes on them (`/plan-pr-stack` 6c, 6d). Without a
root module there is no workspace: Bazel cannot load any package, so no red step above n1 can be
verified. How does the stack get a root module in time?

## Options as asked

| | Option | Consequence |
|---|---|---|
| a) **(recommended)** | n1's second commit adds the root skeleton it owns — `MODULE.bazel` with only `module(name = "bazel_esp_idf", version = "0.0.0")`, `.bazelversion` `9.3.3`, `.bazelrc` (`--repo_env=BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1`), `.bazelignore` (`examples`, `.worktrees`) — as the compile-only surface its successors build on (the `/plan-pr-stack` 6d stub step, applied to the one surface this infra node owns) | Every successor's red step can be verified. n1's Implement row still owns making the root pass CI (a real root target and test, the example override, the runner, the workflows). The skeleton holds no behaviour, so it changes nothing the V2 baseline measures |
| b) | Each successor's red step writes the files it needs into the root itself | Breaks ownership: nine nodes would each create or edit `MODULE.bazel` from scratch, and they would conflict with n1's Implement row on every rebase |
| c) | Skip the build verification of pass 2 for n2–n9 until n1 is green | Nine red steps would be committed unverified: a red test that fails because there is no workspace looks the same as one that fails for the right reason. That is the guardrail `/plan-pr-stack` 6e forbids skipping |

**Asker's pick:** a) — the root module is n1's surface, and a skeleton is the smallest change that
lets every later guardrail be verified without taking work from n1's Implement row.

## What was built on it

- `pr-1-esp-idf`, commit 2: `MODULE.bazel`, `.bazelversion`, `.bazelrc`, `.bazelignore`.
- Every red step of n2–n9 in pass 2 compiles against that skeleton (their `bazel build //...`
  verification and their failing tests).

## To override

- b) or c): delete the four files from n1's second commit (a third commit on `pr-1-esp-idf`), then
  re-plan how n2–n9 verify their red steps. Nothing outside the stack depends on the skeleton.
