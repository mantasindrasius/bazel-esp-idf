"""Prints the arguments it was given, so a test can check what idf_python passed on."""

import sys

print("argv=" + "|".join(sys.argv[1:]))
