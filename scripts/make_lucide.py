#!/usr/bin/env python3
"""Turns the lucide-static package into Resources/lucide.json (absolute M/L/C/Z paths).

Usage: make_lucide.py <unpacked package folder>    Needs: pip install svgelements
"""
import json, pathlib, sys
import svgelements as se

package = pathlib.Path(sys.argv[1])
tags = json.loads((package / "tags.json").read_text())
# icon-nodes.json lists each icon once; the .svg folder also holds alias copies.
canonical = json.loads((package / "icon-nodes.json").read_text())
out = pathlib.Path(__file__).resolve().parent.parent / "Resources"


def n(value):
    return f"{value:.3f}".rstrip("0").rstrip(".")


def pt(p):
    return f"{n(p.x)} {n(p.y)}"


icons = {}
for file in sorted((package / "icons").glob("*.svg")):
    if file.stem not in canonical:
        continue
    parts = []
    for element in se.SVG.parse(str(file), reify=True).elements():
        if not isinstance(element, se.Shape):
            continue
        path = se.Path(element)
        path.approximate_arcs_with_cubics()
        for s in path:
            if isinstance(s, se.Move):
                parts.append(f"M {pt(s.end)}")
            elif isinstance(s, se.Close):
                parts.append("Z")
            elif isinstance(s, se.Line):
                parts.append(f"L {pt(s.end)}")
            elif isinstance(s, se.CubicBezier):
                parts.append(f"C {pt(s.control1)} {pt(s.control2)} {pt(s.end)}")
            elif isinstance(s, se.QuadraticBezier):
                c1 = s.start + (s.control - s.start) * (2 / 3)
                c2 = s.end + (s.control - s.end) * (2 / 3)
                parts.append(f"C {pt(c1)} {pt(c2)} {pt(s.end)}")
            else:
                raise SystemExit(f"{file.name}: unsupported segment {s!r}")
    if parts:
        icons[file.stem] = {"t": " ".join(tags.get(file.stem, [])), "d": " ".join(parts)}

(out / "lucide.json").write_text(json.dumps(icons, separators=(",", ":"), ensure_ascii=False))
(out / "LUCIDE-LICENSE.txt").write_text((package / "LICENSE").read_text())
print(len(icons), "icons,", (out / "lucide.json").stat().st_size, "bytes")
