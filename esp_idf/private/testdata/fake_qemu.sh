#!/bin/sh
# A fake qemu-system-*: checks the arguments the runner must pass, then prints the lines of the file
# named by FAKE_UART (one per 0.05 s) and sleeps, as a real QEMU does after the app returns.
set -eu
case " $* " in *" -nographic "*) ;; *) echo "fake_qemu: -nographic missing: $*" >&2; exit 2 ;; esac
case " $* " in *" -nic none "*) ;; *) echo "fake_qemu: -nic none missing: $*" >&2; exit 2 ;; esac
case " $* " in *",if=mtd,format=raw "*) ;; *) echo "fake_qemu: -drive …,if=mtd,format=raw missing: $*" >&2; exit 2 ;; esac
while IFS= read -r line; do echo "$line"; sleep 0.05; done < "$FAKE_UART"
sleep 30
