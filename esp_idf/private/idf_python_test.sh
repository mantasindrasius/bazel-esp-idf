#!/bin/sh
# Usage: idf_python_test.sh <idf_python> <print_argv.py>
# idf_python acts as the Python interpreter of ESP-IDF's CMake build: `script.py args`,
# `-m module args` and `-c code`, after the interpreter flags IDF passes (-u -B -E -s).
set -eu
py=$1 script=$2
fail() { echo "FAIL: $*"; exit 1; }

out=$("$py" -m esptool version 2>&1) || fail "-m esptool version exited non-zero: $out"
echo "$out" | grep -q '5\.7\.0' || fail "-m esptool version did not print the locked esptool 5.7.0: $out"

out=$("$py" -c 'import kconfgen; print("kconfgen ok")' 2>&1) || fail "-c 'import kconfgen' exited non-zero: $out"
[ "$out" = "kconfgen ok" ] || fail "-c printed '$out', expected 'kconfgen ok'"

out=$("$py" "$script" one "two words" 2>&1) || fail "<script> args exited non-zero: $out"
[ "$out" = "argv=one|two words" ] || fail "<script> args printed '$out', expected 'argv=one|two words'"

out=$("$py" -u -B -E -s "$script" three 2>&1) || fail "-u -B -E -s <script> exited non-zero: $out"
[ "$out" = "argv=three" ] || fail "-u -B -E -s <script> printed '$out', expected 'argv=three'"

echo "ok: idf_python runs -m, -c and scripts, and skips -u -B -E -s"
