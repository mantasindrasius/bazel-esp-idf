"""Boots a firmware in QEMU and checks its UART output.

Usage: qemu_runner.py --qemu <qemu-system-*> --machine <m> --timeout <s>
                      --flash <offset>=<file> ... --expect <text> ...
Merges the flash images into one 4 MB image (esptool merge-bin --fill-flash-size 4MB), runs
`<qemu> -nographic -machine <m> -drive file=<image>,if=mtd,format=raw -nic none`, and exits 0 when
every --expect text appears on the UART in the given order before the timeout. Else it exits 1 and
prints the UART log.
"""

import sys

# TODO(pr-4): implement.
sys.exit("qemu_runner: not implemented (TODO(pr-4))")
