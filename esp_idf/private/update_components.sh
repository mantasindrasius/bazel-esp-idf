#!/bin/sh
# Usage: bazel run //esp_idf:update_components -- <directory with idf_component.yml>
# Refreshes dependencies.lock with the hermetic IDF Component Manager (idf_python). A developer
# command, not a build action: it is the one place that reaches the component registry.
# TODO(pr-8): implement.
echo "update_components: not implemented (TODO(pr-8))" >&2
exit 1
