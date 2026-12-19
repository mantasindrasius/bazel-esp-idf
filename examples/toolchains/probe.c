/* One symbol for the probe's static library; rules_foreign_cc validates the installed
 * lib/cmake_probe.a against it. */

int probe_value(void) {
    return 7;
}
