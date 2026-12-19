"""Unit tests of parse_dependencies_lock on a fixture lock (Component Manager format 2.0.0)."""

load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")
load("//esp_idf/private:components_lock.bzl", "parse_dependencies_lock")

# Values of espressif/led_strip 3.1.1 from the component registry; the `idf` entry is not a component.
_LOCK = """dependencies:
  espressif/led_strip:
    component_hash: 027f68f2b57b0dca1d68dff6cc1139d9093825aa808c2bc3ca42bb2ce530fce9
    dependencies:
    - name: idf
      require: private
      version: '>=5.0'
    source:
      registry_url: https://components.espressif.com/
      type: service
    version: 3.1.1
  idf:
    source:
      type: idf
    version: 6.1.1
direct_dependencies:
- espressif/led_strip
- idf
target: esp32
version: 2.0.0
"""

def _components_lock_test_impl(ctx):
    env = unittest.begin(ctx)
    got = parse_dependencies_lock(_LOCK)
    asserts.equals(env, ["espressif/led_strip"], sorted(got.keys()))
    led_strip = got.get("espressif/led_strip")
    if led_strip:
        asserts.equals(env, "3.1.1", led_strip.version)
        asserts.equals(env, "027f68f2b57b0dca1d68dff6cc1139d9093825aa808c2bc3ca42bb2ce530fce9", led_strip.component_hash)
        asserts.equals(env, "https://components.espressif.com/", led_strip.registry_url)
        asserts.equals(env, "espressif__led_strip", led_strip.repo_name)
    return unittest.end(env)

components_lock_test = unittest.make(_components_lock_test_impl)
