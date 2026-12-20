# 2026-12-20 — the pixman source fetch times out on CI

**Category:** Deferred scope
**Source:** PR #11 (stack `#esp-idf` node 10/10), CI run 50624643676 — found at the stack's open-records gate
**Touches:** `esp_idf/qemu/sources.bzl` (`_PIXMAN_URL`, `_PIXMAN_MIRROR_URLS`)
**Consent:** "Developer, 2026-12-20: defer (open-records gate of stack `#esp-idf`)."
**Status:** Open

## What is left

The QEMU-from-source dependency chain fetches pixman 0.44.2 from `www.cairographics.org`, then
from the mirror `xorg.freedesktop.org` (same sha256
`6349061ce1a338ab6952b92194d1b0377472244208d47ff25bef86fc71973466`). On GitHub-hosted runners the
fetch timed out 4 times during the stack: the forcebuild on PR #5 (ce27afa), PR #6 (8e30f94),
PR #8 (72d291a), and PR #11 run 50624643676, job `example (zigbee_ed_esp32c6, ubuntu-latest)`. The
last time, both hosts timed out. Each time a re-run passed.

## Proposed fix

Publish the pinned tarball as a release asset of `mantasindrasius/bazel-esp-idf`. Put its URL
first in the `url` list and keep both upstream URLs as mirrors, with the same sha256. Prove the fix
with both upstream hosts blocked through `--downloader_config` and an empty
`--repository_cache=`, the same way the mirror commit 94b9320 was proven. The same approach can
cover the other QEMU dependency archives if they start to time out.
