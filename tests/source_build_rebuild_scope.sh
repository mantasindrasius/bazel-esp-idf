#!/bin/sh
# Review Focus 4: editing a file outside the firmware's inputs does not run the source-path CMake
# action again; editing main/hello.c does. Reads the executed-action count from Bazel's own summary.
# Run by CI (a Bazel test cannot see its own action cache).
# Usage: tests/source_build_rebuild_scope.sh   (from the repository root; needs bazel on PATH)
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
example=$root/examples/hello_esp32
startup=${BAZEL_STARTUP_OPTS:-}
log=$(mktemp); unrelated=$example/unrelated_input.txt
cp "$example/main/hello.c" "$log.hello.c"
trap 'cp "$log.hello.c" "$example/main/hello.c"; rm -f "$log" "$log.hello.c" "$unrelated"' EXIT

cmake_actions() {
  # shellcheck disable=SC2086
  (cd "$example" && bazel $startup build --subcommands=pretty_print :hello_esp32_src >"$log" 2>&1) ||
    { echo "FAIL: the build failed:"; tail -20 "$log"; exit 1; }
  grep -c -i 'Foreign Cc - CMake\|CMake.*hello_esp32_src' "$log" || true
}

cmake_actions >/dev/null
echo "unrelated" > "$unrelated"
n=$(cmake_actions)
[ "$n" = "0" ] || { echo "FAIL: the CMake action ran again ($n) after a change outside the firmware's inputs"; exit 1; }
printf '\n/* rebuild-scope edit */\n' >> "$example/main/hello.c"
n=$(cmake_actions)
[ "$n" != "0" ] || { echo "FAIL: the CMake action did not run again after editing main/hello.c"; exit 1; }
echo "ok: the CMake action ran 0 times for an unrelated edit and $n time(s) for main/hello.c"
