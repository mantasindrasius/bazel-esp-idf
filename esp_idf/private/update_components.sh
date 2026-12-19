#!/bin/sh
# Usage: bazel run //esp_idf:update_components -- <directory with idf_component.yml>
#
# Refreshes the project's dependencies.lock with the hermetic IDF Component Manager (idf_python).
# A developer command, not a build action: it is the one place that reaches the component
# registry. The lock is written next to the manifest's project — the directory above the manifest
# directory, where the Bazel module extension reads it from. The build never resolves versions;
# only this command does, and its result is pinned into the lock.
#
# The target of the lock comes from $IDF_TARGET (default esp32).
set -eu

manifest_dir=${1:?usage: bazel run //esp_idf:update_components -- <directory with idf_component.yml>}
[ -f "$manifest_dir/idf_component.yml" ] || {
    echo "update_components: no idf_component.yml in '$manifest_dir'" >&2
    exit 2
}

: "${RUNFILES_DIR:=$0.runfiles}"
[ -d "$RUNFILES_DIR" ] || {
    echo "update_components: no runfiles directory ($RUNFILES_DIR); run through bazel run" >&2
    exit 2
}
idf_root=$(find "$RUNFILES_DIR" -name IDF_ROOT -print -quit)
[ -n "$idf_root" ] || {
    echo "update_components: the ESP-IDF tree is not in the runfiles" >&2
    exit 2
}
IDF_PATH=$(dirname "$idf_root")
export IDF_PATH
# The Component Manager reads the IDF version from `idf.py --version`, which needs IDF's own
# tool environment; the version of the pinned tree is a property of this module (the same
# IDF_VER the source-path build sets), so hand it over directly.
IDF_VERSION=${IDF_VERSION:-6.1.1}
export IDF_VERSION
IDF_TARGET=${IDF_TARGET:-esp32}
export IDF_TARGET

# The launcher's rootpath reaches into the consuming workspace's runfiles layout, which differs
# between this module's own workspace and a consumer's; locate it in the runfiles tree instead.
launcher=$(find "$RUNFILES_DIR" -path '*esp_idf/private/idf_python' -print -quit)
[ -n "$launcher" ] || {
    echo "update_components: the hermetic idf_python launcher is not in the runfiles" >&2
    exit 2
}

lock_dir=$(cd "$manifest_dir/.." && pwd)

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/update_components.py" <<'EOF'
"""Refreshes a dependencies.lock from a project's idf_component.yml.

Runs under the hermetic idf_python launcher, whose imports are the idf_pip
packages (the Component Manager among them). Solves the manifest and dumps the
lock — the same solve-and-dump the Component Manager's CMake integration runs
during a reconfigure, without needing CMake.
"""

import os
import sys

from idf_component_manager.dependencies import download_project_dependencies
from idf_component_tools.manager import ManifestManager
from idf_component_tools.utils import ProjectRequirements

manifest_dir, lock_dir = sys.argv[1], sys.argv[2]

manifest = ManifestManager(manifest_dir, "main").load()
requirements = ProjectRequirements([manifest])
lock_path = os.path.join(lock_dir, "dependencies.lock")

import tempfile

with tempfile.TemporaryDirectory() as managed_components:
    download_project_dependencies(
        project_requirements=requirements,
        lock_path=lock_path,
        managed_components_path=managed_components,
    )
print("update_components: refreshed %s" % lock_path)
EOF

"$launcher" "$tmp/update_components.py" "$manifest_dir" "$lock_dir"
