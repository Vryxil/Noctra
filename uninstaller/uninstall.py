"""Takes NOCTRA out and leaves the system as it was, using only the ledger.
Nothing is deleted by pattern: every path was written down when it was made."""
import os, shutil, stat, sys, time
from pathlib import Path
sys.path[:0] = [str(Path(__file__).resolve().parent.parent / "installer")]
from common import *
from ledger import Ledger, digest, read
import checks

RESCUE = HOME / f"noctra-recuperado-{time.strftime('%Y%m%d-%H%M')}"

def rescue(p, data):
    t = RESCUE / str(p).lstrip("/")
    UI.act(f"tu versión de {pretty(p)} queda en {pretty(t)}")
    if not UI.dry: t.parent.mkdir(parents=True, exist_ok=True); t.write_bytes(data)

def remove(p, root):
    if root: sudo("rm", "--", p)
    elif not UI.dry: os.unlink(p)

def restore(p, backup, mode, root):
    if root: sudo("install", f"-m{mode:o}", backup, p)
    elif not UI.dry: shutil.copyfile(backup, p); os.chmod(p, mode)

def removable(L, everything):
    """Packages that arrived with NOCTRA and that nobody else needs today."""
    now = installed(); new = set(L.d["packages"]["new"]) & now
    keep = {} if everything else {p: "puede que lo uses" for p in new & checks.LIVED_IN}
    out_ = new - set(keep)
    while True:
        blocked = {p: sorted(required_by(p) - out_) for p in out_}; blocked = {p: r for p, r in blocked.items() if r}
        if not blocked: break
        for p, r in blocked.items(): out_.discard(p); keep[p] = "lo necesita " + ", ".join(r[:3])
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
    if not L.existed: raise Abort(f"no hay registro de instalación en {pretty(L.path)}; no toco nada a ciegas")
    if os.geteuid() == 0 and not a.as_root: raise Abort("ejecútalo con tu usuario, no como root")
    F = d["files"]
    pk, kept = removable(L, a.all_packages) if d["packages"]["new"] else ([], {})
    data = [Path(p) for p in d["runtime"] if Path(p).exists()]
    personal = {CONFIG / "noctra", STATE / "noctra"}

    UI.title("Desinstalar NOCTRA " + d["version"] + ("  ·  simulación" if UI.dry else "  ·  vista previa"))
    made = [p for p, e in F.items() if e["origin"] == "created" and Path(p).exists()]
    UI.ok(f"Se borran {len(made)} archivos creados por NOCTRA:")
    groups = {}
    for p in made:
        g = next((r for r in (ROOT, SDDM_THEME, CONFIG / "hypr/noctra", CONFIG / "kitty/noctra") if str(p).startswith(str(r) + "/")), p); groups[g] = groups.get(g, 0) + 1
    for g, n in groups.items(): UI.note(f"  {pretty(g)}" + (f"/  ({n})" if n > 1 else ""))
    back = [p for p, e in F.items() if e["origin"] == "replaced"]
    if back or d["blocks"] or d["keys"]:
        UI.ok("Se restaura:")
        for p in back: UI.note(f"  {pretty(p)}  copia original")
        for b in d["blocks"]: UI.note(f"  {pretty(b['file'])}  sale el bloque de NOCTRA" + (", y el archivo si no has añadido nada" if b["created"] else ""))
        for k in d["keys"]: UI.note(f"  {pretty(k['file'])}  {k['section']}/{k['key']} = {k['before'] if k['before'] is not None else '(sin definir)'}")
    if d["services"]:
        UI.ok("Servicios que activó NOCTRA y se desactivan:")
        for s in d["services"]: UI.note("  " + s["unit"])
    if data:
        UI.ok("Datos generados por la shell:")
        for p in data: UI.note(f"  {pretty(p)}" + ("  se conserva" if a.keep_data and p in personal else ""))
    if pk: UI.ok(f"Paquetes que instaló NOCTRA y nadie más necesita ({len(pk)}):"); UI.note("  " + " ".join(pk))
    if kept: UI.ok("Paquetes que se quedan:"); [UI.note(f"  {p}  {w}") for p, w in sorted(kept.items())]
    if not UI.dry and not UI.ask("¿Desinstalar?", UI.yes): UI.ok("Nada cambiado"); return 0

    # stop the shell first, so it does not write behind our back
    UI.title("Parar la shell"); ctl = HOME / ".local/bin/noctra"
    if ctl.exists() and str(ctl) in F: UI.act("noctra stop"); UI.dry or succeeds(ctl, "stop", timeout=10)

    UI.title("Restaurar")
    for b in d["blocks"]:
        p = Path(b["file"]); raw = read(p)
        if raw is None: continue
        text = L.strip(raw.decode(), b["comment"], b.get("top", False))
        orig = read(b.get("backup", "")) if b.get("backup") else None
        if b["created"] and digest(text.encode()) == b["seed"] or (b["created"] and not text.strip()): UI.act(f"borrar {pretty(p)}"); remove(p, False)
        else:
            if orig is not None and orig.rstrip(b"\n") == text.encode().rstrip(b"\n"): text = orig.decode()
            UI.act(f"{pretty(p)}: fuera el bloque"); UI.dry or p.resolve().write_text(text)
    for k in reversed(d["keys"]):
        p = Path(k["file"]); raw = read(p)
        if raw is None: continue
        text = raw.decode(); _, cur = L.ini(text, k["section"], k["key"], None)
        if cur != k["after"]: UI.note(f"{pretty(p)}: {k['key']} lo has cambiado tú; se queda"); continue
        text, _ = L.ini(text, k["section"], k["key"], k["before"])
        orig = read(k["backup"]) if k.get("backup") else None
        if orig is not None and orig.split() == text.encode().split(): text = orig.decode()
        first = next(x for x in d["keys"] if x["file"] == k["file"])
        if first["created"] and not text.strip(): UI.act(f"borrar {pretty(p)}"); remove(p, k["root"])
        else: UI.act(f"{pretty(p)}: {k['section']}/{k['key']}"); L._write(p, text, k["root"])
    for p, e in F.items():
        raw = read(p)
        if e["origin"] == "replaced":
            src = read(e["backup"])
            if src is None: UI.warn(f"falta la copia de {pretty(p)}; se deja como está"); continue
            if raw == src: continue
            if raw is not None and digest(raw) != e["sha"]: rescue(p, raw)
            UI.act(f"restaurar {pretty(p)}"); restore(p, e["backup"], e["mode"], e["root"])
        elif raw is not None:
            if digest(raw) != e["sha"]: rescue(p, raw)
            remove(p, e["root"])
    for l in d.get("links", []):
        if Path(l).is_symlink(): sudo("rm", "--", l)
    UI.ok("Configuraciones anteriores restauradas")

    UI.title("Servicios y datos")
    for s in d["services"]:
        if service(s["unit"]) == "enabled" and s["was"] != "enabled": sudo("systemctl", "disable", *(["--now"] if s["active"] != "active" and s["unit"] != "sddm.service" else []), s["unit"], check=False)
    if have("systemctl"): UI.dry or succeeds("systemctl", "--user", "daemon-reload")
    if not UI.dry and any("portal" in p for p in F): succeeds("busctl", "--user", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "ReloadConfig"); succeeds("systemctl", "--user", "try-restart", "xdg-desktop-portal.service")
    for p in data:
        if a.keep_data and p in personal: UI.note(f"{pretty(p)} se conserva"); continue
        if not owned(p): UI.warn(f"{pretty(p)} no parece de NOCTRA; no lo borro"); continue
        if p == STATE / "noctra": continue         # holds the ledger: last of all
        UI.act(f"borrar {pretty(p)}")
        if not UI.dry:
            if os.access(p.parent, os.W_OK): drop_tree(p)
            else: sudo("rm", "--", p)
    for x in reversed(d["dirs"]):
        p = Path(x)
        if p.is_dir() and not p.is_symlink() and p not in (STATE / "noctra", LEDGER) and p not in LEDGER.parents:
            try: empty = not any(p.iterdir())
            except PermissionError: empty = True   # rmdir itself refuses if it is not
            if empty or UI.dry:
                if os.access(p.parent, os.W_OK): UI.dry or p.rmdir()
                else: sudo("rmdir", "--", p, check=False)

    if pk:
        UI.title("Paquetes"); UI.note(" ".join(pk))
        if UI.ask(f"¿Retirar estos {len(pk)} paquetes?"): sudo("pacman", "-R", "--noconfirm", *pk, quiet=True, check=False)
        else: UI.ok("Se quedan instalados")
    apps = [p for p, w in kept.items() if w == "puede que lo uses"]
    if apps and not UI.dry:
        more = [p for p in removable(L, True)[0] if p in installed()]
        if more:
            UI.note("También llegaron con NOCTRA, pero puede que ya los uses: " + " ".join(more))
            if UI.ask("¿Retirarlos también?", False): sudo("pacman", "-R", "--noconfirm", *more, quiet=True, check=False)

    left = [p for p, e in F.items() if e["origin"] == "created" and Path(p).exists()]
    if UI.dry: UI.title("Fin de la simulación: no se ha cambiado nada"); return 0
    if left:
        UI.title("Quedan cosas por retirar"); [UI.bad(pretty(p)) for p in left[:10]]
        UI.note("El registro se conserva para poder repetir la desinstalación"); return 1
    shutil.rmtree(LEDGER)
    s = STATE / "noctra"
    if s in data and not a.keep_data: drop_tree(s)
    for x in sorted(d["dirs"], key=len, reverse=True):
        try: Path(x).rmdir() if Path(x).is_dir() and not any(Path(x).iterdir()) else None
        except OSError: pass
    UI.log = None
    UI.title("NOCTRA se ha ido. Todo está como estaba.")
    if RESCUE.exists(): UI.note(f"Lo que habías editado tú: {pretty(RESCUE)}")
    if os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"): succeeds("hyprctl", "reload")
    return 0
