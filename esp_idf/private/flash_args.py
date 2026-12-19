"""Turns ESP-IDF's flasher_args.json into flash_args.json.

Usage: flash_args.py <flasher_args.json> <flash_args.json>
The output maps each flash offset (a decimal string) to the base name of the image written there,
in ascending offset order, as JSON with an indent of 2.
"""

import json
import sys

def main(argv):
    if len(argv) != 3:
        sys.exit("usage: flash_args.py <flasher_args.json> <flash_args.json>")

    with open(argv[1]) as f:
        flasher_args = json.load(f)

    flash_files = flasher_args.get("flash_files", {})
    entries = sorted(
        ((int(offset, 16), path) for offset, path in flash_files.items()),
        key = lambda entry: entry[0],
    )

    flash_args = {
        str(offset): path.rsplit("/", 1)[-1]
        for offset, path in entries
    }
    with open(argv[2], "w") as f:
        json.dump(flash_args, f, indent = 2)
        f.write("\n")
    return 0

if __name__ == "__main__":
    sys.exit(main(sys.argv))
