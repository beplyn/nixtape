#!/usr/bin/env python3
# A Forgejo theme per lib/themes.nix scheme, from its base16 palette.
# usage: gen.py SCHEMES_DIR THEMES_JSON OUT_DIR
#   SCHEMES_DIR: base16-schemes share/themes (<scheme>.yaml)
#   THEMES_JSON: {name: {scheme, primary}} (primary null when unset)
#   OUT_DIR:     writes theme-<name>.css
#
# Each imports Forgejo's dark theme and overrides the core roles; the rest stays dark.

import json
import os
import sys

import yaml

schemes_dir, themes_json, out_dir = sys.argv[1:4]
themes = json.load(open(themes_json))

WHITE = "#ffffff"
BLACK = "#000000"


def rgb(c):
    c = c.lstrip("#")
    return [int(c[i : i + 2], 16) for i in (0, 2, 4)]


def hex_(channels):
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(x))) for x in channels)


def mix(a, b, t):
    """a moved t of the way towards b."""
    A, B = rgb(a), rgb(b)
    return hex_([A[i] + (B[i] - A[i]) * t for i in range(3)])


def with_alpha(c, percent):
    return "%s%02x" % (c, round(percent * 255 / 100))


def family(name, c):
    """A colour and its shades, named the way the Forgejo themes name them."""
    v = {f"--color-{name}": c, f"--color-{name}-light": mix(c, WHITE, 0.1)}
    for k in (1, 2, 3):
        v[f"--color-{name}-dark-{k}"] = mix(c, BLACK, 0.1 * k)
    for k in (1, 2, 3, 4):
        v[f"--color-{name}-light-{k}"] = mix(c, WHITE, 0.1 * k)
    return v


def alphas(name, c):
    return {f"--color-{name}-alpha-{p}": with_alpha(c, p) for p in range(10, 100, 10)}


def css(name, scheme, primary):
    doc = yaml.safe_load(open(os.path.join(schemes_dir, scheme + ".yaml")))
    p = {k: "#" + str(v).lstrip("#") for k, v in doc["palette"].items()}
    # as modules/theme/stylix.nix: primary replaces blue and the accent
    if primary:
        p["base0D"] = p["base0E"] = "#" + primary.lstrip("#")

    v = {}

    # steel scale, base00 to base07
    for i, n in enumerate(range(900, 99, -50)):
        v[f"--steel-{n}"] = mix(p["base00"], p["base07"], i / 16)

    v.update(family("primary", p["base0D"]))
    v.update(alphas("primary", p["base0D"]))
    v.update(family("secondary", p["base02"]))
    v.update(alphas("secondary", p["base02"]))

    semantic = {
        "red": p["base08"],
        "orange": p["base09"],
        "yellow": p["base0A"],
        "olive": mix(p["base0A"], p["base0B"], 0.5),
        "green": p["base0B"],
        "teal": p["base0C"],
        "blue": p["base0D"],
        "violet": p["base0E"],
        "purple": p["base0E"],
        "pink": mix(p["base08"], p["base0E"], 0.5),
        "brown": p["base0F"],
        "gold": p["base0A"],
        "grey": p["base03"],
        "black": p["base00"],
    }
    for name, c in semantic.items():
        v.update(family(name, c))

    # terminal palette, for the actions console
    v.update(
        {
            "--color-console-bg": mix(p["base00"], p["base01"], 0.5),
            "--color-console-fg": p["base05"],
            "--color-console-fg-subtle": p["base04"],
            "--color-console-border": p["base02"],
            "--color-console-menu-bg": p["base02"],
            "--color-console-menu-border": p["base03"],
            "--color-console-hover-bg": with_alpha(p["base07"], 10),
            "--color-console-active-bg": p["base02"],
            "--color-ansi-black": p["base00"],
            "--color-ansi-red": p["base08"],
            "--color-ansi-green": p["base0B"],
            "--color-ansi-yellow": p["base0A"],
            "--color-ansi-blue": p["base0D"],
            "--color-ansi-magenta": p["base0E"],
            "--color-ansi-cyan": p["base0C"],
            "--color-ansi-white": p["base04"],
            "--color-ansi-bright-black": p["base03"],
            "--color-ansi-bright-red": mix(p["base08"], WHITE, 0.2),
            "--color-ansi-bright-green": mix(p["base0B"], WHITE, 0.2),
            "--color-ansi-bright-yellow": mix(p["base0A"], WHITE, 0.2),
            "--color-ansi-bright-blue": mix(p["base0D"], WHITE, 0.2),
            "--color-ansi-bright-magenta": mix(p["base0E"], WHITE, 0.2),
            "--color-ansi-bright-cyan": mix(p["base0C"], WHITE, 0.2),
            "--color-ansi-bright-white": p["base07"],
        }
    )

    v.update(
        {
            "--color-body": p["base00"],
            "--color-box-body": mix(p["base00"], p["base01"], 0.5),
            "--color-box-body-highlight": p["base01"],
            "--color-box-header": p["base01"],
            "--color-card": p["base01"],
            "--color-menu": p["base01"],
            "--color-nav-bg": p["base00"],
            "--color-secondary-nav-bg": p["base00"],
            "--color-header-wrapper": p["base00"],
            "--color-header-wrapper-transparent": with_alpha(p["base00"], 80),
            "--color-footer": p["base00"],
            "--color-timeline": p["base02"],
            "--color-button": p["base01"],
            "--color-hover": with_alpha(p["base07"], 8),
            "--color-active": with_alpha(p["base07"], 12),
            "--color-code-bg": p["base01"],
            "--color-markup-code-block": p["base01"],
            "--color-markup-code-inline": p["base02"],
            "--color-markup-table-row": with_alpha(p["base07"], 4),
            "--color-label-bg": p["base02"],
            "--color-label-bg-alt": p["base01"],
            "--color-label-text": p["base05"],
            "--color-text": p["base05"],
            "--color-text-dark": p["base07"],
            "--color-text-light": p["base04"],
            "--color-text-light-1": mix(p["base04"], p["base03"], 0.25),
            "--color-text-light-2": mix(p["base04"], p["base03"], 0.5),
            "--color-text-light-3": p["base03"],
            "--color-text-focus": p["base07"],
            "--color-placeholder-text": p["base03"],
            "--color-input-background": p["base01"],
            "--color-input-text": p["base05"],
            "--color-input-border": p["base02"],
            "--color-input-border-hover": p["base03"],
            "--color-input-toggle-background": p["base02"],
            "--color-caret": p["base05"],
            "--color-highlight-bg": p["base0A"],
            "--color-highlight-fg": p["base00"],
            "--color-selection-bg": with_alpha(p["base0D"], 35),
            "--color-selection-fg": p["base07"],
            "--color-shadow": with_alpha(p["base00"], 60),
            "--color-overlay-backdrop": with_alpha(p["base00"], 70),
            "--color-tooltip-bg": p["base02"],
            "--color-tooltip-text": p["base05"],
            "--color-accent": p["base0D"],
            "--color-small-accent": with_alpha(p["base0D"], 40),
            "--color-editor-line-highlight": with_alpha(p["base07"], 6),
        }
    )

    # status boxes: accent tint over the body colour
    for name, c in {
        "error": p["base08"],
        "warning": p["base0A"],
        "info": p["base0D"],
        "success": p["base0B"],
    }.items():
        v[f"--color-{name}-bg"] = mix(p["base00"], c, 0.2)
        v[f"--color-{name}-border"] = mix(p["base00"], c, 0.5)
        v[f"--color-{name}-text"] = mix(c, p["base05"], 0.3)
    v["--color-danger-bg"] = mix(p["base00"], p["base08"], 0.3)
    v["--color-error-bg-hover"] = mix(p["base00"], p["base08"], 0.4)
    v["--color-error-bg-active"] = mix(p["base00"], p["base08"], 0.5)

    # diff rows: added/removed over the body colour
    for name, c in {"added": p["base0B"], "removed": p["base08"], "moved": p["base0A"]}.items():
        v[f"--color-diff-{name}-row-bg"] = mix(p["base00"], c, 0.15)
        v[f"--color-diff-{name}-row-border"] = mix(p["base00"], c, 0.4)
    v["--color-diff-added-word-bg"] = mix(p["base00"], p["base0B"], 0.35)
    v["--color-diff-removed-word-bg"] = mix(p["base00"], p["base08"], 0.35)
    v["--color-diff-inactive"] = p["base03"]

    # ANSI-style roles for buttons and badges
    v["--color-green-badge"] = p["base0B"]
    v["--color-green-badge-bg"] = mix(p["base00"], p["base0B"], 0.25)
    v["--color-red-badge"] = p["base08"]
    v["--color-red-badge-bg"] = mix(p["base00"], p["base08"], 0.25)
    v["--color-yellow-badge"] = p["base0A"]
    v["--color-yellow-badge-bg"] = mix(p["base00"], p["base0A"], 0.25)
    v["--color-orange-badge"] = p["base09"]
    v["--color-orange-badge-bg"] = mix(p["base00"], p["base09"], 0.25)

    lines = [f"  {k}: {val};" for k, val in sorted(v.items())]
    return "\n".join(
        [
            f"/* generated from base16 {scheme}"
            + (f", primary #{primary.lstrip('#')}" if primary else "")
            + " by forgejo-themes/gen.py: edit lib/themes.nix, not this file */",
            '@import "theme-forgejo-dark.css";',
            "",
            ":root {",
            "  --is-dark-theme: true;",
            "  color-scheme: dark;",
            *lines,
            "}",
            "",
        ]
    )


os.makedirs(out_dir, exist_ok=True)
for name, t in themes.items():
    with open(os.path.join(out_dir, f"theme-{name}.css"), "w") as f:
        f.write(css(name, t["scheme"], t.get("primary")))
