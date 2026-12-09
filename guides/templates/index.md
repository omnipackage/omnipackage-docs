# Templates

OmniPackage renders the RPM `.spec` file, the DEB `debian/` control files, and the pacman `PKGBUILD` from [Liquid](https://shopify.github.io/liquid/) templates. This page covers the template context and how to feed per-distro values into one shared template.

## Why template

A valid `.spec` file or `debian/control` is mostly boilerplate that is identical across the distros in a family. The `%build` recipe, `Source0`, and `Description` are the same. The parts that differ are small:

- Package dependency names, for example `qt6-base-common-devel` on openSUSE and `qt6-qtbase-devel` on Fedora.
- Optional CMake flags, for example for Qt5 or Qt6.
- Occasional tool overrides, for example a different compiler on an older distro.

Without templates, you must carry a copy of the spec for every distro, and the copies drift apart. With templates, you keep one `.spec.liquid` and one `debian/` directory. All values that vary come from `config.yml` for each distro: names, version, maintainer, dependencies, and custom flags.

## Where templates live

In `config.yml`:

```yaml
rpm:
  spec_template: ".omnipackage/myapp.spec.liquid"

deb:
  debian_templates: ".omnipackage/deb"

pacman:
  pkgbuild_template: ".omnipackage/PKGBUILD.liquid"
```

- **RPM**: a single file with the `.liquid` suffix. The rendered output goes into the rpmbuild tree as the spec file.
- **DEB**: a directory. OmniPackage renders every file in it that ends in `.liquid` and removes the `.liquid` suffix (`control.liquid` → `control`). OmniPackage copies files without `.liquid` verbatim. This is useful for files such as `compat`, license files, and scripts.
- **pacman**: a single file with the `.liquid` suffix. The rendered output is the `PKGBUILD` that `makepkg` builds (Arch, Manjaro). It is a normal PKGBUILD with `build()` and `package()` functions.

A typical DEB tree contains `control.liquid`, `changelog.liquid`, `rules.liquid`, and `compat.liquid`. See the [`c_makefile` example](https://github.com/omnipackage/examples/tree/master/c_makefile/.omnipackage/deb) for a complete minimal set.

## Built-in variables

Every template renders with these in scope:

| Variable               | Type                     | Source                                                                                                                   |
| ---------------------- | ------------------------ | ------------------------------------------------------------------------------------------------------------------------ |
| `version`              | string                   | Output of the configured `version_extractor`                                                                             |
| `current_time_rfc2822` | string                   | Render-time timestamp. `debian/changelog` uses it.                                                                       |
| `package_name`         | string                   | From the build entry in `config.yml`                                                                                     |
| `maintainer`           | string                   | From the build entry                                                                                                     |
| `homepage`             | string                   | From the build entry                                                                                                     |
| `description`          | string                   | From the build entry                                                                                                     |
| `build_dependencies`   | array of strings         | From the build entry                                                                                                     |
| `runtime_dependencies` | array of strings         | From the build entry                                                                                                     |
| `secrets`              | object (string → string) | From the `secrets:` block. Access a value as `{{ secrets.MY_KEY }}`.                                                     |
| `source_folder_name`   | string                   | RPM and pacman: the name of the staged source tarball directory. The pacman source is `{{ source_folder_name }}.tar.gz`. |

Arrays render with the Liquid `join` filter:

```liquid
BuildRequires: {{ build_dependencies | join: ' ' }}
Requires: {{ runtime_dependencies | join: ', ' }}
```

RPM uses spaces and DEB uses `,`. The templates choose the separator, not the engine.

## Custom per-distro variables

OmniPackage passes any field on a build entry in `config.yml` beyond the known keys above straight into the template context, with the same name. This is the mechanism for per-distro variation.

This example from [`mpz`](https://github.com/olegantonyan/mpz/blob/master/.omnipackage/config.yml) compiles the same Qt-based project against Qt5 on some distros and Qt6 on others:

```yaml
debian_qt5: &debian_qt5
  build_dependencies: [gcc, make, cmake, qtbase5-dev, qtmultimedia5-dev]
  CMAKE_EXTRA_CLI: "-DUSE_QT5=ON"
  <<: *deb

debian_qt6: &debian_qt6
  build_dependencies: [gcc, make, cmake, qt6-base-dev, qt6-multimedia-dev]
  <<: *deb

builds:
  - distro: "debian_12"
    <<: *debian_qt5
  - distro: "debian_13"
    <<: *debian_qt6
```

Then, in the [shared spec and rules templates](https://github.com/olegantonyan/mpz/blob/master/.omnipackage/deb/rules.liquid):

```liquid
cmake -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr {{ CMAKE_EXTRA_CLI }} ..
```

For Qt5 distros, this expands to `... -DUSE_QT5=ON ..`. For Qt6 distros, it expands to `... ..`. The extra space is harmless to `cmake`. One template serves two distro flavors, with no fork.

Custom values can be strings, integers, floats, or booleans: any type that YAML produces. Templates address them by the same key as in YAML.

## Liquid basics

- `{{ var }}`: substitute a value.
- `{{ var | filter }}`: apply a filter, for example `join`, `upcase`, `default`, or `size`.
- `{% if cond %}...{% endif %}`: conditional block.
- `{% for x in arr %}...{% endfor %}`: loop.

Useful patterns:

```liquid
{% if runtime_dependencies.size > 0 %}
Requires: {{ runtime_dependencies | join: ', ' }}
{% endif %}
```

```liquid
{{ secrets.SENTRY_DSN | default: "" }}
```

## Undefined variables render as empty

A reference to a variable that is not set anywhere does **not** cause an error. The variable renders as an empty string. In `{% if %}`, it evaluates as falsy. This is deliberate, so a custom variable like `CMAKE_EXTRA_CLI` can be set on some distros and omitted on others without conditional guards in the template.

The flip side: typos render silently. If a value does not appear where you expect, double-check the spelling in both `config.yml` and the template.
