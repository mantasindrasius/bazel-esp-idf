#!/bin/sh
# Review Focus 3: the source-path build needs no host git, python3, cmake or ninja.
# Builds examples/hello_esp32's :hello_esp32_src twice — once with the caller's environment, once
# under `env -i PATH=/usr/bin:/bin` with a PATH directory that holds only bazel — and compares the
# sha256 of every .bin. Run by CI (a Bazel test cannot change the host PATH of its own build).
# Usage: tests/source_build_stripped_path.sh   (from the repository root; needs bazel on PATH)
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
example=$root/examples/hello_esp32
bazel_bin=$(command -v bazel) || { echo "FAIL: bazel is not on PATH"; exit 1; }
startup=${BAZEL_STARTUP_OPTS:-}
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"; ln -s "$bazel_bin" "$work/bin/bazel"

bins() {
  # shellcheck disable=SC2086
  (cd "$example" && "$@" bazel $startup cquery --output=files :hello_esp32_src 2>/dev/null) |
    while read -r f; do (cd "$example" && sha256sum "$f" 2>/dev/null || shasum -a 256 "$f"); done
}

# shellcheck disable=SC2086
(cd "$example" && bazel $startup build :hello_esp32_src) || { echo "FAIL: the normal build failed"; exit 1; }
bins env > "$work/normal.sha256"
# shellcheck disable=SC2086
(cd "$example" && bazel $startup clean)
# shellcheck disable=SC2086
(cd "$example" && env -i HOME="$HOME" PATH="$work/bin:/usr/bin:/bin" "$work/bin/bazel" $startup build \
  --action_env=PATH=/usr/bin:/bin :hello_esp32_src) || { echo "FAIL: the build with a stripped PATH failed"; exit 1; }
bins env -i HOME="$HOME" PATH="$work/bin:/usr/bin:/bin" > "$work/stripped.sha256"

[ -s "$work/normal.sha256" ] || { echo "FAIL: the build produced no .bin files"; exit 1; }
if grep -q '^e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855' "$work/normal.sha256"; then
  echo "FAIL: an image is empty:"; cat "$work/normal.sha256"; exit 1
fi
diff -u "$work/normal.sha256" "$work/stripped.sha256" || { echo "FAIL: the .bin bytes differ with a stripped PATH"; exit 1; }
for tool in git python3 cmake ninja; do
  if env -i PATH=/usr/bin:/bin sh -c "command -v $tool" >/dev/null 2>&1; then
    echo "note: $tool is in /usr/bin or /bin on this host; the build must not have used it (the action hides git with a shim)"
  fi
done
echo "ok: same .bin sha256 with PATH=/usr/bin:/bin"
cat "$work/normal.sha256"
