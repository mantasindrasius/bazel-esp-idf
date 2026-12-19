"""Reads an IDF Component Manager dependencies.lock (format version 2.0.0)."""

def parse_dependencies_lock(content):
    """Returns the registry components pinned in a dependencies.lock.

    Args:
      content: the text of dependencies.lock.

    Returns:
      A dict, component name (for example "espressif/led_strip") → struct(version, component_hash,
      registry_url, repo_name), where repo_name is the name with "/" replaced by "__". The `idf`
      entry is not a component and is left out.
    """

    # TODO(pr-8): implement.
    _ = content
    return {}
