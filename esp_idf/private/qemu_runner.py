"""Boots a firmware in QEMU and checks its UART output.

Usage: qemu_runner.py --qemu <qemu-system-*> --machine <m> --timeout <s>
                      --flash <offset>=<file> ... --expect <text> ...
Merges the flash images into one 4 MB image (esptool merge-bin --fill-flash-size
4MB), runs `<qemu> -nographic -machine <m> -drive file=<image>,if=mtd,format=raw
-nic none`, and exits 0 when every --expect text appears on the UART in the
given order before the timeout. Else it exits 1 and prints the UART log.
"""

import argparse
import os
import select
import subprocess
import sys
import tempfile
import time

# The QEMU machine name of a chip is the chip's name (esp32, esp32c3): esptool
# needs the chip for merge-bin's image headers.
_MERGE_BIN_FLASH_SIZE = "4MB"


def _merge_flash_images(chip, flashes, workdir):
    """Merges (offset, path) images into one padded flash image; returns its path."""
    image = workdir + "/flash.bin"
    argv = [sys.executable, "-m", "esptool", "--chip", chip, "merge-bin",
            "--output", image, "--pad-to-size", _MERGE_BIN_FLASH_SIZE]
    for offset, path in sorted(flashes):
        argv += [str(offset), path]
    result = subprocess.run(argv, capture_output=True, text=True)
    if result.returncode != 0:
        sys.stderr.write("qemu_runner: esptool merge-bin failed:\n" +
                         result.stdout + result.stderr)
        sys.exit(1)
    return image


def _wait_for_expects(proc, expects, deadline):
    """Reads QEMU's output until the expects have appeared in order.

    Returns (matched all?, the UART log, the expect that did not appear).
    """
    matched = 0
    searched_to = 0
    log = b""
    while matched < len(expects):
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            return False, log.decode(errors="replace"), expects[matched]
        ready, _, _ = select.select([proc.stdout], [], [], min(remaining, 0.25))
        if not ready:
            continue
        chunk = os.read(proc.stdout.fileno(), 65536)
        if not chunk:  # QEMU exited with the expects unmet
            return False, log.decode(errors="replace"), expects[matched]
        log += chunk
        while matched < len(expects):
            want = expects[matched].encode()
            if log.find(want, searched_to) < 0:
                # An expect may straddle two reads; keep its tail.
                searched_to = max(0, len(log) - len(want) + 1)
                break
            searched_to = log.find(want, searched_to) + len(want)
            matched += 1
    return True, log.decode(errors="replace"), None


def main():
    parser = argparse.ArgumentParser(
        prog="qemu_runner",
        description="Boots a firmware in QEMU and checks its UART output.")
    parser.add_argument("--qemu", required=True,
                        help="the qemu-system-* binary")
    parser.add_argument("--rom-dir",
                        help="directory of the chip ROMs (passed to QEMU as -L)")
    parser.add_argument("--machine", required=True,
                        help="the QEMU machine to boot (the chip's name)")
    parser.add_argument("--timeout", type=float, required=True,
                        help="seconds to wait for every expect")
    parser.add_argument("--flash", action="append", default=[],
                        metavar="OFFSET=FILE", help="an image and its flash offset")
    parser.add_argument("--expect", action="append", default=[],
                        metavar="TEXT", help="text that must appear on the UART, in order")
    args = parser.parse_args()

    flashes = []
    for flash in args.flash:
        offset, sep, path = flash.partition("=")
        if not sep:
            parser.error("--flash wants OFFSET=FILE, got " + flash)
        flashes.append((int(offset, 0), path))
    if not flashes:
        parser.error("no --flash images")

    with tempfile.TemporaryDirectory(prefix="qemu_runner.") as workdir:
        image = _merge_flash_images(args.machine, flashes, workdir)
        argv = [args.qemu]
        if args.rom_dir:
            argv += ["-L", args.rom_dir]
        argv += ["-nographic", "-machine", args.machine,
                 "-drive", "file={},if=mtd,format=raw".format(image),
                 "-nic", "none"]
        try:
            proc = subprocess.Popen(argv, stdin=subprocess.DEVNULL,
                                    stdout=subprocess.PIPE,
                                    stderr=subprocess.STDOUT)
        except OSError as e:
            sys.exit("qemu_runner: cannot run {}: {}".format(args.qemu, e))
        try:
            ok, log, missing = _wait_for_expects(
                proc, args.expect, time.monotonic() + args.timeout)
        finally:
            proc.terminate()
            try:
                proc.wait(5)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()

    if ok:
        return
    sys.stderr.write("qemu_runner: the UART did not print {!r} within {} s\n"
                     .format(missing, args.timeout))
    sys.stderr.write("--- UART log ---\n" + log + "--- end of UART log ---\n")
    sys.exit(1)


if __name__ == "__main__":
    main()
