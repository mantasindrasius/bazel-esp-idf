"""Reads an IDF Component Manager dependencies.lock.

The parser is a pure function so a unit test reaches it without a repository
rule. It never resolves a version: the lock is the resolution, and the build is
a pure function of it. It reads the `dependencies` mapping by indentation, so
the lock format's minor bumps (2.0.0, 3.0.0, ...) do not matter.
"""

def _unquote(value):
    """Drops one layer of YAML single or double quotes from `value`."""
    if len(value) >= 2 and value[0] == "'" and value[-1] == "'":
        return value[1:-1].replace("''", "'")
    if len(value) >= 2 and value[0] == '"' and value[-1] == '"':
        return value[1:-1].replace('\\"', '"')
    return value

def parse_dependencies_lock(content):
    """Returns the registry components pinned in a dependencies.lock.

    Args:
      content: the text of dependencies.lock.

    Returns:
      A dict, component name (for example "espressif/led_strip") → struct(version, component_hash,
      registry_url, repo_name), where repo_name is the name with "/" replaced by "__". The `idf`
      entry is not a component and is left out.
    """
    all_fields = {}
    current = None  # The name of the component being read, None outside its mapping.
    section = None  # The nested key ("source", "dependencies") whose fields are being read.

    for raw in content.splitlines():
        line = raw.split("#", 1)[0].rstrip()
        if not line.strip():
            continue
        indent = len(line) - len(line.lstrip(" "))
        text = line.strip()

        if indent == 0:
            # A top-level key ("direct_dependencies:", "target:", ...) ends the dependencies.
            current = None
            section = None
            continue

        if indent == 2:
            # A component's key: `name:` with a nested mapping. The previous component's fields
            # are already stored, so only the cursor moves.
            if text.endswith(":") and ":" not in text[:-1]:
                current = text[:-1]
                section = None
                all_fields[current] = {}
            else:
                current = None
                section = None
            continue

        # A field of the current component. The entries of its own `dependencies` list
        # (`- name: idf`, ...) constrain the solve, not the build, and are not read.
        if text.startswith("- "):
            continue
        key, _, value = text.partition(":")
        key = key.strip()
        value = value.strip()
        fields = all_fields[current]
        if indent <= 4:
            section = None
            if value:
                fields[key] = _unquote(value)
            else:
                section = key  # A nested mapping ("source:") or list ("dependencies:").
        elif section != None:
            fields[section + "." + key] = _unquote(value)

    components = {}
    for name in sorted(all_fields.keys()):
        fields = all_fields[name]
        source_type = fields.get("source.type")
        if source_type == "idf":
            continue  # The `idf` pseudo-dependency is not a component.
        if source_type != "service":
            fail("parse_dependencies_lock: component '{}' has a '{}' source; only registry " +
                 "components (type: service) are supported".format(name, source_type))
        if "component_hash" not in fields:
            fail("parse_dependencies_lock: component '{}' has no component_hash; refresh the " +
                 "lock with `bazel run //esp_idf:update_components`".format(name))
        if "version" not in fields or "source.registry_url" not in fields:
            fail("parse_dependencies_lock: component '{}' has no version or registry_url; " +
                 "refresh the lock with `bazel run //esp_idf:update_components`".format(name))
        components[name] = struct(
            version = fields["version"],
            component_hash = fields["component_hash"],
            registry_url = fields["source.registry_url"],
            repo_name = name.replace("/", "__"),
        )
    return components
