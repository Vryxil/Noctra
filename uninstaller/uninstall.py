"""Takes NOCTRA out and leaves the system as it was, using only the ledger.
Nothing is deleted by pattern: every path was written down when it was made."""
import json, os, shutil, stat, sys, time
from pathlib import Path
sys.path[:0] = [str(Path(__file__).resolve().parent.parent / "installer")]
from common import *
from ledger import Ledger, digest, read
import checks

RESCUE = HOME / f"noctra-recuperado-{time.strftime('%Y%m%d-%H%M')}"

def rescue(p, data):
    t = RESCUE / str(p).lstrip("/")
    UI.act(T("tu versión de {} queda en {}", pretty(p), pretty(t)))
    if not UI.dry: t.parent.mkdir(parents=True, exist_ok=True); t.write_bytes(data)

def remove(p, root):
    if root: sudo("rm", "--", p)
    elif not UI.dry: os.unlink(p)

def restore(p, backup, mode, root):
    if root: sudo("install", f"-m{mode:o}", backup, p)
    elif not UI.dry: shutil.copyfile(backup, p); os.chmod(p, mode)

def defaults(L, undo=False):
    """Default applications chosen from Settings: back to what they were, unless
    they changed again somewhere else. Returns the files involved."""
    memo = read(STATE / "noctra/apps-before.json"); hit = []
    for name, keys in (json.loads(memo) if memo else {}).items():
        p = Path(name); raw = read(p)
        if raw is None: continue
        text = raw.decode(); new = text
        for k, e in keys.items():
            if not k: new = (e["before"] or "") if text == e["ours"] else text
            elif L.ini(new, "Default Applications", k, None)[1] == e["ours"]: new = L.ini(new, "Default Applications", k, e["before"])[0]
        if new == text: continue
        hit.append(p)
        if undo and new.strip(): L._write(p, new, False)
        elif undo: remove(p, False)
    return hit

def unpoint():
    """The session that is open keeps wearing a pointer about to be deleted: hand it the one from before."""
    if not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE") or not have("hyprctl"): return
    try: p = json.loads(read(CONFIG / "noctra/config.json") or b"{}").get("pointer") or {}
    except ValueError: return
    was = p.get("before") or {}
    if not was.get("theme"): return       # it was off already
    theme, size = str(was["theme"]), str(int(was.get("size") or 24)); UI.act(T("puntero = {}", theme))
    if UI.dry: return
    succeeds("hyprctl", "eval", f"hl.env('XCURSOR_THEME', {json.dumps(theme)}); hl.env('XCURSOR_SIZE', '{size}')")
    succeeds("hyprctl", "setcursor", theme, size)

def removable(L):
    """Every package that arrived with NOCTRA, except what something else needs today.
    What was here before is not on the list to begin with."""
    P, now = L.d["packages"], packages(); out_ = set(P["new"]) & set(now); keep = {}
    while True:
        blocked = {p: sorted(now[p][0] - out_) for p in out_}; blocked = {p: r for p, r in blocked.items() if r}
        if not blocked: break
        for p, r in blocked.items(): out_.discard(p); keep[p] = T("lo necesita ") + ", ".join(r[:3])
    # A system update may have given them new dependencies since: those would stay
    # behind for nobody. Never one that was here before, nor one asked for by name.
    spare = {p for p, (by, dep) in now.items() if dep and by} - set(P["before"]) - set(keep) if P["before"] else set()
    while more := {p for p in spare - out_ if now[p][0] <= out_}: out_ |= more
    return sorted(out_), keep

def owned(path):
    """A runtime path may only be deleted when its name says it is ours and it
    is not a link to somewhere else."""
    p = Path(path)
    return not p.is_symlink() and ("noctra" in p.name.lower() or "noctra" in p.parent.name.lower() or p.parent == SDDM_VAR)

def drop_tree(p):
    p = Path(p)
    if p.is_dir(): shutil.rmtree(p)      # does not follow links
    elif p.exists(): p.unlink()

def uninstall(a):
    L = Ledger(); d = L.d
    if not L.existed: raise Abort(T("no hay registro de instalación en {}; no toco nada a ciegas", pretty(L.path)))
    if os.geteuid() == 0 and not a.as_root: raise Abort(T("ejecútalo con tu usuario, no como root"))
    F = d["files"]
    pk, kept = removable(L) if d["packages"]["new"] and not a.keep_packages else ([], {})
    # directories that carry our name and that we made: whatever is left inside goes too
    ours = [p for p in map(Path, d["dirs"]) if p in (ROOT, CONFIG / "hypr/noctra", CONFIG / "kitty/noctra", SDDM_THEME, SDDM_VAR.parent) and p.is_dir() and not p.is_symlink()]
    edited = [p for p, e in F.items() if (raw := read(p)) is not None and digest(raw) != e["sha"]]
    data = [Path(p) for p in d["runtime"] if Path(p).exists()]
    personal = {CONFIG / "noctra", STATE / "noctra"}
    traces = [p for k in pk for p in checks.TRACES.get(k, []) if p.exists() and not p.is_symlink()]
    if (RUNTIME / "noctra").is_dir(): traces.append(RUNTIME / "noctra")
    started = {p for k in pk for p in checks.STARTED.get(k, [])}

    UI.title(T("Desinstalar NOCTRA ") + d["version"] + (T("  ·  simulación") if UI.dry else T("  ·  vista previa")))
    made = [p for p, e in F.items() if e["origin"] == "created" and Path(p).exists()]
    UI.ok(T("Se borran {} archivos creados por NOCTRA:", len(made)))
    groups = {}
    for p in made:
        g = next((r for r in (ROOT, SDDM_THEME, CONFIG / "hypr/noctra", CONFIG / "kitty/noctra") if str(p).startswith(str(r) + "/")), p); groups[g] = groups.get(g, 0) + 1
    for g, n in groups.items(): UI.note(f"  {pretty(g)}" + (f"/  ({n})" if n > 1 else ""))
    if (ROOT / "live").is_dir(): UI.ok(T("Los fondos animados, con waywallen y su complemento:")); UI.note(f"  {pretty(ROOT / 'live')}")
    if edited:
        UI.ok(T("Los habías cambiado tú, y ") + (T("se guarda una copia:") if a.keep_data else T("también se borran (con --keep-data se guarda una copia):")))
        for p in edited: UI.note(f"  {pretty(p)}")
    back = [p for p, e in F.items() if e["origin"] == "replaced"]
    if back or d["blocks"] or d["keys"] or d.get("settings"):
        UI.ok(T("Se restaura:"))
        for p in back: UI.note(T("  {}  copia original", pretty(p)))
        for b in d["blocks"]: UI.note(T("  {}  sale el bloque de NOCTRA", pretty(b['file'])) + (T(", y el archivo si no has añadido nada") if b["created"] else ""))
        for g in d.get("settings", []): UI.note(f"  {g['schema']} {g['key']} = {g['before'] or T("(sin definir)")}")
        for k in d["keys"]: UI.note(f"  {pretty(k['file'])}  {k['section']}/{k['key']} = {k['before'] if k['before'] is not None else T("(sin definir)")}")
    if (chosen := defaults(L)): UI.ok(T("Aplicaciones predeterminadas elegidas en Ajustes, como estaban antes: ") + ", ".join(pretty(p) for p in chosen))
    if d["services"]:
        UI.ok(T("Servicios que activó NOCTRA y se desactivan:"))
        for s in d["services"]: UI.note("  " + s["unit"])
    if data:
        UI.ok(T("Datos generados por la shell:"))
        for p in data: UI.note(f"  {pretty(p)}" + (T("  se conserva") if a.keep_data and p in personal else ""))
    if traces:
        UI.ok(T("Lo que dejaron al funcionar los programas que trajo NOCTRA:"))
        for p in traces: UI.note(f"  {pretty(p)}")
    if pk:
        UI.ok(T("Paquetes que instaló NOCTRA, con sus dependencias ({}):", len(pk))); UI.note("  " + " ".join(pk))
        lived = [f"{p} ({checks.LIVED_IN[p]})" for p in pk if p in checks.LIVED_IN]
        if lived: UI.warn(T("te quedarás sin ") + ", ".join(lived) + T(". Para conservarlos: --keep-packages"))
    if kept: UI.ok(T("Paquetes que otros programas necesitan y se quedan:")); [UI.note(f"  {p}  {w}") for p, w in sorted(kept.items())]
    before = [p for p in {**checks.CORE, **checks.APPS, **checks.OPTIONAL, **checks.SDDM} if p in set(d["packages"]["before"])]
    if before: UI.ok(T("Ya estaban antes de NOCTRA y no se tocan:")); UI.note("  " + " ".join(before))
    if not UI.dry and not UI.ask(T("¿Desinstalar todo esto?"), UI.yes): UI.ok(T("Nada cambiado")); return 0

    # stop the shell first, so it does not write behind our back
    UI.title(T("Parar la shell")); ctl = HOME / ".local/bin/noctra"
    if ctl.exists() and str(ctl) in F: UI.act("noctra stop"); UI.dry or succeeds(ctl, "stop", timeout=10)

    UI.title(T("Restaurar"))
    for b in d["blocks"]:
        p = Path(b["file"]); raw = read(p)
        if raw is None: continue
        text = L.strip(raw.decode(), b["comment"], b.get("top", False))
        orig = read(b.get("backup", "")) if b.get("backup") else None
        if b["created"] and digest(text.encode()) == b["seed"] or (b["created"] and not text.strip()): UI.act(T("borrar {}", pretty(p))); remove(p, False)
        else:
            if orig is not None and orig.rstrip(b"\n") == text.encode().rstrip(b"\n"): text = orig.decode()
            UI.act(T("{}: fuera el bloque", pretty(p))); UI.dry or p.resolve().write_text(text)
    for p in defaults(L): UI.act(T("{}: aplicaciones predeterminadas", pretty(p)))
    if not UI.dry: defaults(L, undo=True)
    for k in reversed(d["keys"]):
        p = Path(k["file"]); raw = read(p)
        if raw is None: continue
        text = raw.decode(); _, cur = L.ini(text, k["section"], k["key"], None)
        if cur != k["after"]: UI.note(T("{}: {} lo has cambiado tú; se queda", pretty(p), k['key'])); continue
        text, _ = L.ini(text, k["section"], k["key"], k["before"])
        orig = read(k["backup"]) if k.get("backup") else None
        if orig is not None and orig.split() == text.encode().split(): text = orig.decode()
        first = next(x for x in d["keys"] if x["file"] == k["file"])
        if first["created"] and not text.strip(): UI.act(T("borrar {}", pretty(p))); remove(p, k["root"])
        else: UI.act(f"{pretty(p)}: {k['section']}/{k['key']}"); L._write(p, text, k["root"])
    for p in started:      # what the program added to a file that began with us
        if not p.is_file() or not any(x["created"] and x["file"] == str(p) for x in d["keys"] + d["blocks"]): continue
        if a.keep_data: rescue(p, p.read_bytes())
        UI.act(T("borrar {}", pretty(p))); remove(p, False)
    for p, e in F.items():
        raw = read(p)
        if e["origin"] == "replaced":
            src = read(e["backup"])
            if src is None: UI.warn(T("falta la copia de {}; se deja como está", pretty(p))); continue
            if raw == src: continue
            if a.keep_data and p in edited: rescue(p, raw)
            UI.act(T("restaurar {}", pretty(p))); restore(p, e["backup"], e["mode"], e["root"])
        elif raw is not None:
            if a.keep_data and p in edited: rescue(p, raw)
            remove(p, e["root"])
    for l in d.get("links", []):
        if Path(l).is_symlink(): sudo("rm", "--", l)
    held = {(g["schema"], g["key"]): out("gsettings", "get", g["schema"], g["key"]).strip("'") for g in d.get("settings", [])}
    if held.get(("org.gnome.desktop.interface", "cursor-theme"), "").startswith("Noctra-Pointer"): unpoint()      # Hyprland writes these settings too when its pointer changes: first it, then them
    for g in d.get("settings", []):
        now = held[g["schema"], g["key"]]
        if out("dconf", "read", "/" + g["schema"].replace(".", "/") + "/" + g["key"]) == g["before"]: continue
        if now not in g["ours"]: UI.note(T("{} lo has cambiado tú; se queda", g['key'])); continue
        UI.act(f"{g['key']} = {g['before'] or T("sin definir")}")
        UI.dry or (succeeds("gsettings", "set", g["schema"], g["key"], g["before"]) if g["before"] else succeeds("gsettings", "reset", g["schema"], g["key"]))
    db = CONFIG / "dconf/user"       # an empty settings store is the same as none
    if d.get("settings") and not UI.dry and have("dconf") and db.is_file() and succeeds("dconf", "dump", "/") and not out("dconf", "dump", "/"):
        db.unlink()
        if not any(db.parent.iterdir()): db.parent.rmdir()
    UI.ok(T("Configuraciones anteriores restauradas"))

    UI.title(T("Servicios y datos"))
    for s in d["services"]:
        if service(s["unit"]) == "enabled" and s["was"] != "enabled": sudo("systemctl", "disable", *(["--now"] if s["active"] != "active" and s["unit"] != "sddm.service" else []), s["unit"], check=False)
    if have("systemctl"): UI.dry or succeeds("systemctl", "--user", "daemon-reload")
    if not UI.dry and any("portal" in p for p in F): succeeds("busctl", "--user", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "ReloadConfig"); succeeds("systemctl", "--user", "try-restart", "xdg-desktop-portal-hyprland.service"); succeeds("systemctl", "--user", "try-restart", "xdg-desktop-portal.service")
    for p in data:
        if a.keep_data and p in personal: UI.note(T("{} se conserva", pretty(p))); continue
        if not owned(p): UI.warn(T("{} no parece de NOCTRA; no lo borro", pretty(p))); continue
        if p == STATE / "noctra": continue         # holds the ledger: last of all
        UI.act(T("borrar {}", pretty(p)))
        if not UI.dry:
            if os.access(p.parent, os.W_OK): drop_tree(p)
            else: sudo("rm", "--", p)
    stuck = []
    for p in traces:
        UI.act(T("borrar {}", pretty(p)))
        if UI.dry: continue
        if os.access(p.parent, os.W_OK): drop_tree(p)
        else: sudo("rm", "-r", "--", p)
    for p in ours:
        if not p.is_dir(): continue
        UI.act(T("borrar {}", pretty(p)))
        if UI.dry: continue
        if os.access(p.parent, os.W_OK): shutil.rmtree(p, onexc=lambda f, x, err: stuck.append(str(x)))
        else: sudo("rm", "-r", "--", p)
    for x in reversed(d["dirs"]):
        p = Path(x)
        if p.is_dir() and not p.is_symlink() and p not in (STATE / "noctra", LEDGER) and p not in LEDGER.parents:
            try: empty = not any(p.iterdir())
            except PermissionError: empty = True   # rmdir itself refuses if it is not
            if empty or UI.dry:
                if os.access(p.parent, os.W_OK): UI.dry or p.rmdir()
                else: sudo("rmdir", "--", p, check=False)

    if pk:
        # -n: their configuration in /etc does not stay behind as .pacsave
        UI.title(T("Paquetes")); sudo("pacman", "-Rn", "--noconfirm", *pk, quiet=True, check=False)
        held = [] if UI.dry else sorted(set(pk) & installed()); stuck += held
        if held: UI.bad(T("pacman no pudo retirar: ") + " ".join(held[:12]))
        elif not UI.dry: UI.ok(T("{} paquetes retirados", len(pk)))

    left = [p for p, e in F.items() if e["origin"] == "created" and Path(p).exists()]
    if UI.dry: UI.title(T("Fin de la simulación: no se ha cambiado nada")); return 0
    if left or stuck:
        UI.title(T("Quedan cosas por retirar")); [UI.bad(pretty(p)) for p in (left + stuck)[:10]]
        UI.note(T("El registro se conserva para poder repetir la desinstalación")); return 1
    shutil.rmtree(LEDGER)
    s = STATE / "noctra"
    if s in data and not a.keep_data: drop_tree(s)
    for x in sorted(d["dirs"], key=len, reverse=True):
        try: Path(x).rmdir() if Path(x).is_dir() and not any(Path(x).iterdir()) else None
        except OSError: pass
    UI.log = None
    UI.title(T("NOCTRA se ha ido. Todo está como estaba."))
    if RESCUE.exists(): UI.note(T("Lo que habías editado tú: {}", pretty(RESCUE)))
    if os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"): succeeds("hyprctl", "reload")
    return 0
