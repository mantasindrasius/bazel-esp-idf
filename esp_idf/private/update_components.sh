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

launcher=$1
manifest_dir=${2:?usage: bazel run //esp_idf:update_components -- <directory with idf_component.yml>}
[ -f "$manifest_dir/idf_component.yml" ] || {
    echo "update_components: no idf_component.yml in '$manifest_dir'" >&2
    exit 2
}

: "${RUNFILES_DIR:?$0 must run through bazel run (no RUNFILES_DIR)}"
idf_root=$(find "$RUNFILES_DIR" -name IDF_ROOT -print -quit)
[ -n "$idf_root" ] || {
    echo "update_components: the ESP-IDF tree is not in the runfiles" >&2
    exit 2
}
IDF_PATH=$(dirname "$idf_root")
export IDF_PATH
IDF_TARGET=${IDF_TARGET:-esp32}
export IDF_TARGET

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
from idf_component_tools.manifest.manager import ManifestManager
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
