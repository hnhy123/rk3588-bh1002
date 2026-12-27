#!/usr/bin/env python3
"""Structurally compare two decompiled device trees (dtc -I dtb -O dts).

Usage:
    ./compare-runtime-dts.py BASE.dts TARGET.dts [--ignore-prop NAME ...]

Intended for runtime DTS dumps (numeric phandles, one statement per line, as
produced by `dtc -I dtb -O dts`).  It matches nodes by path and properties by
name, resolves simple phandle cells to node paths, and ignores volatile
properties (phandle / linux,phandle / serial-number).

Exit status: 0 = identical, 1 = differences found, 2 = parse/usage error.
"""
import argparse
import re
import sys

IGNORE_DEFAULT = {"phandle", "linux,phandle", "serial-number"}

# properties whose <...> cells are phandle lists (all cells are phandles)
PHANDLE_LIST_PROPS = {
    "pinctrl-0", "pinctrl-1", "pinctrl-2", "pinctrl-3",
    "clocks", "resets", "phys", "dmas", "iommus", "power-domains",
    "assigned-clocks", "assigned-clock-parents",
    "interrupts-extended", "msi-parent", "iommu-map",
}
# properties whose <...> is <phandle ...flags/cells>
GPIO_PROPS = re.compile(r"(^|-)gpios?$|^gpio$")
SINGLE_PHANDLE_PROPS = re.compile(r"(-supply$|-parent$|-handle$|^phy$|^extcon$|^interrupt-parent$|^vmmc-supply$|^vqmmc-supply$)")


def strip_comments(text):
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = re.sub(r"//[^\n]*", "", text)
    return text


def parse_dts(path):
    """Return (nodes, phandles): nodes[path] = {prop: raw_value}."""
    nodes = {}
    stack = []
    phandle_nodes = {}
    pending = None  # (path, prop, parts) for multi-line robustness
    with open(path, encoding="utf-8", errors="replace") as fh:
        for lineno, raw in enumerate(fh, 1):
            line = raw.strip()
            if not line or line.startswith("#") or line.startswith("/dts-v1/"):
                continue
            if line == "/ {":
                stack = ["/"]
                nodes.setdefault("/", {})
                continue
            if line.endswith("{"):
                name = line[:-1].strip()
                parent = stack[-1] if stack else "/"
                p = (parent.rstrip("/") + "/" + name) if parent != "/" else "/" + name
                stack.append(p)
                nodes.setdefault(p, {})
                continue
            if line == "};":
                if not stack:
                    raise ValueError(f"{path}:{lineno}: unexpected '}};'")
                stack.pop()
                continue
            if pending is not None:
                p, prop, parts = pending
                parts.append(line)
                if line.endswith(";"):
                    nodes[p][prop] = " ".join(parts)[:-1].strip()
                    pending = None
                continue
            m = re.match(r"^([^\s=;]+)\s*=\s*(.*)$", line)
            if not m:
                # e.g. bare `prop;` (boolean?) or directives
                m2 = re.match(r"^([^\s=;]+)\s*;$", line)
                if m2 and stack:
                    nodes[stack[-1]][m2.group(1)] = ""
                continue
            prop, rest = m.group(1), m.group(2)
            if not stack:
                continue
            if rest.endswith(";"):
                nodes[stack[-1]][prop] = rest[:-1].strip()
            else:
                pending = (stack[-1], prop, [rest])
    if pending is not None:
        raise ValueError(f"{path}: unterminated property {pending[1]}")
    for p, props in nodes.items():
        for key in ("phandle", "linux,phandle"):
            if key in props:
                try:
                    phandle_nodes[int(props[key], 0)] = p
                except ValueError:
                    pass
    return nodes, phandle_nodes


def norm_value(prop, value, phandles):
    """Normalize phandle cells to @node paths; keep other text stable."""
    if "<" not in value:
        return re.sub(r"\s+", " ", value).strip()

    def repl_group(m):
        body = m.group(1).strip()
        toks = body.split()
        out = []
        for idx, tok in enumerate(toks):
            try:
                n = int(tok, 0)
            except ValueError:
                out.append(tok)
                continue
            resolve = False
            if prop in PHANDLE_LIST_PROPS or SINGLE_PHANDLE_PROPS.search(prop):
                # clocks/resets/phys use <phandle cell...>; pinctrl uses plain list
                resolve = (prop.startswith("pinctrl") or prop in ("interrupts-extended",) or len(toks) == 1)
                if prop in ("clocks", "resets", "phys", "dmas", "iommus", "power-domains", "assigned-clocks", "assigned-clock-parents"):
                    resolve = (idx % 2 == 0)
            elif GPIO_PROPS.search(prop):
                resolve = (idx == 0)
            elif n in phandles:
                resolve = True
            if resolve and n in phandles:
                out.append("@" + phandles[n])
            else:
                out.append(tok)
        return "<" + " ".join(out) + ">"

    value = re.sub(r"<([^<>]*)>", repl_group, value)
    return re.sub(r"\s+", " ", value).strip()


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("base")
    ap.add_argument("target")
    ap.add_argument("--ignore-prop", action="append", default=[],
                    help="extra property name to ignore (repeatable)")
    args = ap.parse_args()

    try:
        base_nodes, base_ph = parse_dts(args.base)
        tgt_nodes, tgt_ph = parse_dts(args.target)
    except (OSError, ValueError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2

    ignore = IGNORE_DEFAULT | set(args.ignore_prop)
    only_base = sorted(set(base_nodes) - set(tgt_nodes))
    only_tgt = sorted(set(tgt_nodes) - set(base_nodes))
    changed = []
    total_props = 0

    for p in sorted(set(base_nodes) & set(tgt_nodes)):
        bp = {k: v for k, v in base_nodes[p].items() if k not in ignore}
        tp = {k: v for k, v in tgt_nodes[p].items() if k not in ignore}
        diffs = []
        for k in sorted(set(bp) | set(tp)):
            total_props += 1
            if k not in bp:
                diffs.append((k, None, tp[k]))
            elif k not in tp:
                diffs.append((k, bp[k], None))
            else:
                bv = norm_value(k, bp[k], base_ph)
                tv = norm_value(k, tp[k], tgt_ph)
                if bv != tv:
                    diffs.append((k, bv, tv))
        if diffs:
            changed.append((p, diffs))

    print(f"# base  : {args.base}  ({len(base_nodes)} nodes)")
    print(f"# target: {args.target}  ({len(tgt_nodes)} nodes)")
    print(f"# summary: only-base={len(only_base)} only-target={len(only_tgt)} "
          f"changed-nodes={len(changed)} compared-props={total_props}\n")

    for p in only_base:
        print(f"- only in base   {p}")
    for p in only_tgt:
        print(f"+ only in target {p}")
    if only_base or only_tgt:
        print()
    for p, diffs in changed:
        print(f"~ {p}")
        for k, bv, tv in diffs:
            if bv is None:
                print(f"    + {k} = {tv}")
            elif tv is None:
                print(f"    - {k} = {bv}")
            else:
                print(f"    ~ {k}: {bv}")
                print(f"        -> {tv}")
        print()

    return 1 if (only_base or only_tgt or changed) else 0


if __name__ == "__main__":
    sys.exit(main())
