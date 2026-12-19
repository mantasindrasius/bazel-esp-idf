"""The hermetic Python interpreter of the ESP-IDF build.

ESP-IDF's CMake drives its tools as ``<python> script.py args``, ``<python> -m module args``
and ``<python> -c code``, and passes interpreter flags (-u -B -E -s) whose effect the py_binary
runtime already implies. This launcher reproduces the interpreter's argument handling on top of
the py_binary runtime; the packages it can import are the idf_pip dependencies of MODULE.bazel.
"""

import os
import runpy
import sys

# Interpreter flags IDF passes; the py_binary runtime already covers their effect.
_SKIPPED_FLAGS = ("-u", "-B", "-E", "-s")


def _fail(message):
    sys.stderr.write("idf_python: %s\n" % message)
    sys.exit(2)


def _run_module(module, argv):
    sys.argv = [module] + argv
    # alter_sys lets esptool and friends see the real module file in sys.argv[0], like
    # `python -m` does.
    runpy.run_module(module, run_name="__main__", alter_sys=True)


def _run_code(code, argv):
    sys.argv = ["-c"] + argv
    exec(compile(code, "<idf_python -c>", "exec"), {"__name__": "__main__"})


def _run_script(script, argv):
    sys.argv = [script] + argv
    # `python script.py` puts the script's directory on sys.path; runpy.run_path
    # does not. ESP-IDF's tools import sibling modules of their own directory
    # (gen_esp32part, ldgen, ...), so reproduce the interpreter here.
    script_dir = os.path.dirname(os.path.abspath(script))
    if script_dir not in sys.path:
        sys.path.insert(0, script_dir)
    runpy.run_path(script, run_name="__main__")


def main():
    argv = sys.argv[1:]
    while argv and argv[0] in _SKIPPED_FLAGS:
        argv = argv[1:]

    if not argv:
        _fail("expected -m <module> [args] | -c <code> [args] | <script.py> [args]")

    if argv[0] == "-m":
        if len(argv) < 2:
            _fail("-m needs a module name")
        _run_module(argv[1], argv[2:])
    elif argv[0] == "-c":
        if len(argv) < 2:
            _fail("-c needs a code string")
        _run_code(argv[1], argv[2:])
    else:
        _run_script(argv[0], argv[1:])


main()
