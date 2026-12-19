# 2026-12-19 — how the components hub names a managed component's target

**Kind:** Technical
**Source:** `docs/1-WIP/2026-12-19-esp-idf-n9-zigbee.md` (PR #10, stack `#esp-idf` node 9/10)
**Asked by:** `/green` row `[wf 3]` — the esp32h2 coordinator
**Touches:** `esp_idf/extensions.bzl`
**Status:** Awaiting supervisor
**Decision:** a) hub subpackages expose a filegroup, not an alias — asker's pick

## Question

The coordinator's firmware names two managed components, and the project tree failed at analysis:
`duplicate component name 'src'`. The hub's subpackage target was an `alias` of the component
repository's `:src`; an alias is transparent in analysis, so a firmware reading
`target.label.name` of a managed component saw the component repository's `:src` for every one of
them. n8's own example (one managed component) masked this: the tree directory became `src` and
the main component's `REQUIRES "src"` matched it, so it built and booted. Two managed components
collide on the name. The fix touches `esp_idf/extensions.bzl` — n8-owned code this changeset's
scope limits to pinning the two components. Fix the hub?

## Options as asked

| | Option | Consequence |
|---|---|---|
| a) **(recommended)** | the hub's subpackage emits a `filegroup` over the component archive instead of an `alias` — a filegroup keeps the hub's own label, whose `<namespace>__<name>` the project tree splits into the component name | one n8 file beyond the declared list; the managed-component label (`@idf_components//espressif__<name>`) and the hub layout are unchanged; n8's example re-proven |
| b) | parse the component name out of the anchor file's external-repo path in the project tree | couples the source path to canonical `external/<...>` naming, which the repo rules forbid hardcoding |
| c) | halt the Green row and ask | the coordinator — the changeset's second deliverable — stays blocked on a two-component naming bug |

**Asker's pick:** a) — smallest correct fix; the label the firmware writes does not change.

## What was built on it

- `esp_idf/extensions.bzl` — `_HUB_SUBPACKAGE_BUILD` (filegroup), used by `_idf_components_hub`.
- `examples/zigbee_zc_esp32h2` — 4/4 green (two managed components).
- `examples/components` — re-run after the change (its single managed component goes through the
  same hub).

## To override

Reverting to the `alias` hub puts every managed component's tree directory back to `src`: a
firmware with two managed components fails at analysis again, and a firmware with one silently
builds it under the wrong directory name.
