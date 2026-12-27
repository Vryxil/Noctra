#!/usr/bin/env python3
"""Finds what a translation would miss: texts without an entry in the English
books, entries whose gaps do not match, and visible Spanish nobody wrapped."""
import ast, json, re, subprocess, sys
from pathlib import Path
R = Path(__file__).resolve().parent.parent
shell, setup = (json.loads((R / p).read_text()) for p in ("shell/i18n/en.json", "installer/en.json"))
bad = []
for a, b in shell.items():
    if sorted(re.findall(r"%\d", a)) != sorted(re.findall(r"%\d", b)) or (a[:1] == " ", a[-1:] == " ") != (b[:1] == " ", b[-1:] == " ") and a != " %": bad.append(f"gaps: {a!r} -> {b!r}")
for a, b in setup.items():
    if len(re.findall(r"\{\d?\}", a)) != len(re.findall(r"\{\d?\}", b)): bad.append(f"gaps: {a!r} -> {b!r}")
quoted = r'"((?:[^"\\]|\\.)*)"'
for f in sorted((R / "shell").rglob("*.qml")):
    text = f.read_text()
    for m in re.finditer(r"Lang\.t\(" + quoted, text):
        if json.loads(f'"{m[1]}"') not in shell: bad.append(f"{f.relative_to(R)}: no entry for {m[1]!r}")
    if f.name in ("Lang.qml", "Config.qml", "Commands.qml", "Language.qml"): continue
    for n, line in enumerate(re.sub(r"^\s*//.*$|\s//\s.*$", "", text, flags=re.M).split("\n"), 1):
        for m in re.finditer(r"(?<!Lang\.t\()" + quoted, re.sub(r"Lang\.t\(" + quoted, "", line)):
            if re.search("[áéíóúñ¿¡«]", m[1]) and re.search(" |^[A-ZÁÉÍÓÚ]", m[1]) and not re.search("ilegible|en línea|^Español$", m[1]): bad.append(f"{f.relative_to(R)}:{n}: not wrapped {m[1]!r}")
for f in [*(R / "installer").glob("*.py"), *(R / "uninstaller").glob("*.py")]:
    for c in ast.walk(ast.parse(f.read_text())):
        if isinstance(c, ast.Call) and getattr(c.func, "id", "") == "T" and isinstance(c.args[0], ast.Constant) and c.args[0].value not in setup: bad.append(f"{f.relative_to(R)}:{c.lineno}: no entry for {c.args[0].value!r}")
print("\n".join(bad) or f"{len(shell) + len(setup)} texts, nothing missing"); sys.exit(bool(bad))
