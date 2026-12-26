"""Animated wallpapers from Wallpaper Engine, drawn by waywallen. Optional.

Everything lives in <noctra>/live: the programs, their settings and their data.
A waywallen the user already has is never read or written, and taking this out
is deleting that one folder. Steam's files are only ever read.

Each command prints JSON, one object per line. Standard library only.
"""
import argparse, base64, contextlib, ctypes, fcntl, hashlib, json, os, platform, re, shutil, signal, socket, struct, subprocess, sys, time
import urllib.error, urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = Path(os.environ.get("NOCTRA_LIVE") or Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "noctra/live")
NOTE = ROOT / "live.json"
APP_API = os.environ.get("NOCTRA_LIVE_APP") or "https://api.github.com/repos/waywallen/waywallen/releases/latest"
PLUGIN_API = os.environ.get("NOCTRA_LIVE_PLUGIN") or "https://github.com/waywallen/open-wallpaper-engine/raw/refs/heads/main/update.json"
PLUGIN = "org.waywallen.open-wallpaper-engine"
BUS = "org.waywallen.waywallen.Daemon"
STEAM_ID = "431960"
ROOM = 1300 * 1000 * 1000           # both versions side by side while one replaces the other

class Trouble(Exception):
    """Something to tell the user, in their words."""

def say(**o): print(json.dumps(o, ensure_ascii=False), flush=True)
def note():
    try: return json.loads(NOTE.read_text())
    except (OSError, ValueError): return {}
def keep(**o):
    d = {**note(), **o}; t = NOTE.with_suffix(".new")
    ROOT.mkdir(parents=True, exist_ok=True); t.write_text(json.dumps(d, indent=1)); t.replace(NOTE)
    return d

def app_dir(v): return ROOT / f"waywallen-{v}"
def plugin_dir(v): return ROOT / f"complemento-{v}"            # what --plugin wants: plugins/<id> inside
def heart(p): return p / "plugins" / PLUGIN
def newer(a, b):
    """Is version a later than b? Unreadable versions only count as different."""
    n = lambda v: [int(x) for x in re.findall(r"\d+", v.split("-")[0].split("+")[0])]
    return bool(a) and a != b and (not b or n(a) > n(b))

def weigh(p):
    n = 0
    for d, _, files in os.walk(p):
        for f in files:
            with contextlib.suppress(OSError): n += os.lstat(os.path.join(d, f)).st_blocks * 512
    return n

def state(**more):
    d = note(); a, p, l = d.get("app", ""), d.get("plugin", ""), d.get("latest", {})
    ok = bool(a and p) and (app_dir(a) / "usr/bin/waywallen").is_file() and (heart(plugin_dir(p)) / "plugin.toml").is_file()
    return {"installed": ok, "app": a, "plugin": p, "size": d.get("size", 0) if ok else 0, "checked": d.get("checked", 0),
            "latestApp": l.get("app", ""), "latestPlugin": l.get("plugin", ""),
            "newer": ok and (newer(l.get("app"), a) or newer(l.get("plugin"), p)), **more}

# --- what is published ------------------------------------------------------------
def fetch(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "noctra", "Accept": "*/*"}), timeout=20)

def ask(url):
    try:
        with fetch(url) as r: return json.loads(r.read(4_000_000))
    except urllib.error.HTTPError as e:
        raise Trouble("GitHub pide una pausa; prueba dentro de un rato" if e.code in (403, 429) else f"GitHub no responde ({e.code})")
    except (OSError, ValueError): raise Trouble("No hay conexión con GitHub")

def published():
    """The latest of each piece: version, address and checksum."""
    arch = {"x86_64": "x86_64", "aarch64": "aarch64"}.get(platform.machine())
    if not arch: raise Trouble("waywallen solo se publica para x86_64 y aarch64")
    r = ask(APP_API); p = ask(PLUGIN_API)
    try:
        f = next((x for x in r["assets"] if x["name"].endswith(f"-{arch}.AppImage")), None)
        if not f or not str(f.get("digest", "")).startswith("sha256:"): raise Trouble("La última versión de waywallen aún se está publicando; prueba más tarde")
        return ({"version": r["tag_name"].lstrip("vV"), "url": f["browser_download_url"], "sha": f["digest"][7:].lower(), "size": int(f.get("size", 0))},
                {"version": p["version"].lstrip("vV"), "url": p[arch]["zip_url"], "sha": p[arch]["sha256"].lower(), "size": 0})
    except (KeyError, TypeError, AttributeError): raise Trouble("GitHub respondió algo inesperado")

def safe(v):
    if not re.fullmatch(r"[0-9][0-9A-Za-z.+-]{0,40}", v): raise Trouble("GitHub respondió algo inesperado")
    return v

def check():
    a, p = published()
    keep(checked=int(time.time()), latest={"app": safe(a["version"]), "plugin": safe(p["version"])})
    return a, p

# --- bringing it ------------------------------------------------------------------
def download(piece, to, name, before, total):
    h = hashlib.sha256(); got = 0; last = 0
    for turn in range(3):
        h = hashlib.sha256(); got = 0
        try:
            with fetch(piece["url"]) as r, open(to, "wb") as f:
                size = int(r.headers.get("Content-Length") or piece["size"] or 0)
                while (b := r.read(1 << 18)):
                    f.write(b); h.update(b); got += len(b)
                    if time.monotonic() - last > .12:
                        last = time.monotonic(); say(step=name, done=got, size=size, part=(before + (got / size if size else 0)) / total)
            if size and got != size: raise OSError("corto")
            break
        except OSError as e:
            if getattr(e, "errno", None) == 28: raise Trouble("No queda espacio en el disco")
            if turn == 2: raise Trouble("La descarga se cortó")
            time.sleep(1 + turn)
    if h.hexdigest() != piece["sha"]: raise Trouble("La descarga no coincide con la publicada; no se ha instalado")

def tool(*cmd, cwd):
    r = subprocess.run([str(c) for c in cmd], cwd=cwd, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
    if r.returncode: raise Trouble("No se pudo descomprimir: " + (r.stderr.strip().splitlines() or ["error desconocido"])[-1][:120])

@contextlib.contextmanager
def alone():
    ROOT.mkdir(parents=True, exist_ok=True)
    with open(ROOT / ".lock", "w") as f:
        try: fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError: raise Trouble("Ya hay otra operación en marcha")
        yield

def install():
    with alone():
        tmp = ROOT / "tmp"; shutil.rmtree(tmp, ignore_errors=True)
        try:
            say(step="mirar", part=0)
            a, p = check(); d = note(); st = state()
            todo = [(k, x, f(x["version"])) for k, x, f in (("app", a, app_dir), ("plugin", p, plugin_dir)) if not (st["installed"] and d.get(k) == x["version"])]
            if not todo: return
            if shutil.disk_usage(ROOT).free < ROOM: raise Trouble("Hacen falta 1,3 GB libres")
            tmp.mkdir()
            for i, (k, x, to) in enumerate(todo):
                f = tmp / k; download(x, f, k, i, len(todo)); say(step="abrir", part=(i + 1) / len(todo))
                box = tmp / (k + ".d"); box.mkdir()
                if k == "app":
                    f.chmod(0o700); tool(f, "--appimage-extract", cwd=box); box = box / "squashfs-root"      # needs no FUSE
                else: heart(box).mkdir(parents=True); tool("bsdtar", "-xf", f, cwd=heart(box))
                f.unlink()
                if not (box / "usr/bin/waywallen" if k == "app" else heart(box) / "plugin.toml").is_file(): raise Trouble("La descarga no trae lo esperado")
                box.chmod(0o755)
                shutil.rmtree(to, ignore_errors=True); box.rename(to)
            # The programs only change places once they have been seen working together.
            say(step="relevo", part=1); released(20)
            va, vp = a["version"], p["version"]
            try: rehearse(va, vp)
            except Trouble:
                for _, _, to in todo: shutil.rmtree(to, ignore_errors=True)
                raise
            keep(app=va, plugin=vp)
            for x in ROOT.iterdir():
                if x.is_dir() and re.match(r"(waywallen|complemento)-", x.name) and x not in (app_dir(va), plugin_dir(vp)): shutil.rmtree(x, ignore_errors=True)
            keep(size=weigh(ROOT))
        finally: shutil.rmtree(tmp, ignore_errors=True)

def remove():
    """Only this folder, and only if it is what it says it is."""
    released(10)
    if ROOT.is_symlink() or ROOT.name != "live" and not os.environ.get("NOCTRA_LIVE"): raise Trouble("La carpeta no parece de NOCTRA; no la borro")
    if ROOT.is_dir(): shutil.rmtree(ROOT)
    run = Path(os.environ.get("XDG_RUNTIME_DIR", "/nonexistent")) / "waywallen"
    if run.is_dir() and not run.is_symlink() and not owned(): shutil.rmtree(run, ignore_errors=True)

# --- the program --------------------------------------------------------------------
def owned():
    r = subprocess.run(["busctl", "--user", "call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "NameHasOwner", "s", BUS], capture_output=True, text=True)
    return r.stdout.strip() == "b true"

def released(seconds):
    end = time.monotonic() + seconds
    while owned():
        if time.monotonic() > end: raise Trouble("Hay otro waywallen en marcha; ciérralo y vuelve a probar")
        time.sleep(.15)

def world(app):
    base = {k: v for k, v in os.environ.items() if k not in ("LD_PRELOAD", "NOCTRA_QT_THEME")}
    lib = str(app_dir(app) / "usr/lib")
    return {**base, "XDG_DATA_HOME": str(ROOT / "data"), "XDG_CONFIG_HOME": str(ROOT / "config"), "XDG_STATE_HOME": str(ROOT / "state"), "XDG_CACHE_HOME": str(ROOT / "cache"),
            "LD_LIBRARY_PATH": lib, "PATH": str(app_dir(app) / "usr/bin") + ":" + base.get("PATH", "/usr/bin")}

def command(app, plugin, *more):
    return [str(app_dir(app) / "usr/bin/waywallen"), "--no-ui", "--no-tray", "--no-restore", "--plugin", str(plugin_dir(plugin)), *more]

def configure(o):
    """Its settings are ours to write: they are made anew from NOCTRA's each time."""
    fps = max(10, min(240, int(o.get("fps", 30)))); still = str(o.get("still", False)).lower()
    fit = {"ajustar": "preserve_aspect_fit", "centrar": "centered", "mosaico": "tiled"}.get(o.get("fit"), "preserve_aspect_crop")
    f = ROOT / "config/waywallen/config.toml"; f.parent.mkdir(parents=True, exist_ok=True)
    f.write_text(f"""[global]
manual_muted = {str(not o.get("sound", False)).lower()}
plugin_update_notifications = false
hide_tray_icon = true
pointer_forwarding_enabled = {str(o.get("pointer", True)).lower()}

[global.layout]
fillmode = "{fit}"

[global.transition]
kind = "{'none' if still == 'true' else 'fade'}"
duration_ms = 900

[plugins.wescene-renderer]
fps = "{fps}"

[plugins.weweb-renderer]
fps = "{fps}"
""" + ('shared_texture_enabled = "false"\n' if Path("/proc/driver/nvidia/version").exists() else ""))

def run(o):
    d = note()
    if not state()["installed"]: raise Trouble("No está instalado")
    released(6); configure(o)
    c = command(d["app"], d["plugin"], "--display-backend", "layer-shell")
    ctypes.CDLL(None).prctl(1, signal.SIGTERM, 0, 0, 0)       # leaves with the shell, however that ends
    os.execve(c[0], c, world(d["app"]))

def rehearse(app, plugin):
    """Starts it without a screen and asks whether it accepts the plugin."""
    configure({})
    p = subprocess.Popen(command(app, plugin, "--no-display"), env=world(app), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    try:
        end = time.monotonic() + 25; seen = b""
        while time.monotonic() < end and p.poll() is None:
            with contextlib.suppress(Trouble, OSError):
                with Wire() as w:
                    seen = w.call(18) + w.call(21)
                    if b"wescene-renderer" in seen and b"wallpaper_engine" in seen: return
            time.sleep(.3)
        raise Trouble("waywallen no arranca en este equipo" if not seen else "Estas versiones de waywallen y su complemento no se entienden; se queda lo que había")
    finally:
        with contextlib.suppress(ProcessLookupError): os.killpg(p.pid, signal.SIGTERM)
        try: p.wait(8)
        except subprocess.TimeoutExpired: os.killpg(p.pid, signal.SIGKILL); p.wait()

class Wire:
    """Its control channel: protobuf over a WebSocket on the loopback. The program's
    own command line covers the rest, but not registering a Steam library."""
    def __init__(self):
        r = subprocess.run(["busctl", "--user", "get-property", BUS, "/org/waywallen/waywallen/Daemon", "org.waywallen.waywallen.Daemon1", "WsPort"], capture_output=True, text=True)
        m = re.fullmatch(r"q (\d+)", r.stdout.strip())
        if not m or m[1] == "0": raise Trouble("waywallen no responde")
        s = self.s = socket.create_connection(("127.0.0.1", int(m[1])), 5); s.settimeout(30); self.n = 0; self.buf = b""
        s.sendall(b"GET / HTTP/1.1\r\nHost: 127.0.0.1\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Version: 13\r\nSec-WebSocket-Key: " + base64.b64encode(os.urandom(16)) + b"\r\n\r\n")
        while b"\r\n\r\n" not in self.buf: self._more()
        head, self.buf = self.buf.split(b"\r\n\r\n", 1)
        if b" 101 " not in head.split(b"\r\n")[0]: raise Trouble("waywallen no responde")
    def __enter__(self): return self
    def __exit__(self, *_):
        with contextlib.suppress(OSError): self._send(b"", 8)
        self.s.close()
    def _more(self):
        b = self.s.recv(65536)
        if not b: raise Trouble("waywallen cerró la conexión")
        self.buf += b
    def _take(self, n):
        while len(self.buf) < n: self._more()
        b, self.buf = self.buf[:n], self.buf[n:]; return b
    def _send(self, b, op=2):
        k = os.urandom(4); n = len(b); size = bytes([0x80 | n]) if n < 126 else b"\xfe" + struct.pack(">H", n)
        self.s.sendall(bytes([0x80 | op]) + size + k + bytes(c ^ k[i & 3] for i, c in enumerate(b)))
    def _message(self):
        whole = b""
        while True:
            a, n = self._take(2); n &= 127
            if n == 126: n = struct.unpack(">H", self._take(2))[0]
            elif n == 127: n = struct.unpack(">Q", self._take(8))[0]
            b = self._take(n); op = a & 15
            if op == 9: self._send(b, 10)
            elif op == 8: raise Trouble("waywallen cerró la conexión")
            elif op < 3:
                whole += b
                if a & 128: return whole
    @staticmethod
    def num(n):
        o = b""
        while n > 127: o += bytes([n & 127 | 128]); n >>= 7
        return o + bytes([n])
    @classmethod
    def field(cls, k, v): return cls.num(k << 3 | 2) + cls.num(len(v)) + v if isinstance(v, bytes) else cls.num(k << 3) + cls.num(v)
    @staticmethod
    def fields(b):
        i = 0
        def num():
            nonlocal i
            n = s = 0
            while True:
                c = b[i]; i += 1; n |= (c & 127) << s; s += 7
                if c < 128: return n
        while i < len(b):
            t = num(); w = t & 7
            if w == 2: n = num(); v = b[i:i + n]; i += n
            elif w == 0: v = num()
            else: n = 8 if w == 1 else 4; v = b[i:i + n]; i += n
            yield t >> 3, v
    def call(self, kind, body=b""):
        self.n += 1; self._send(self.field(1, self.n) + self.field(kind, body))
        while True:
            for k, v in self.fields(self._message()):
                if k != 1: continue                 # an event, not an answer
                r = dict(self.fields(v))
                if r.get(1) != self.n: continue
                if r.get(4, 0): raise Trouble(r.get(3, b"").decode(errors="replace")[:300] or "waywallen no pudo hacerlo")
                return r.get(kind, b"")

# --- Steam ----------------------------------------------------------------------------
def libraries(extra=""):
    """Every folder with a `steamapps` inside, also those on other disks."""
    home = Path.home(); seen = {}
    first = [home / ".local/share/Steam", home / ".steam/steam", home / ".var/app/com.valvesoftware.Steam/data/Steam", home / ".var/app/com.valvesoftware.Steam/.local/share/Steam"]
    if extra:
        e = Path(extra).expanduser(); first.insert(0, next((x.parent for x in (e, *e.parents) if x.name == "steamapps"), e))
    for r in first:
        found = [r]
        with contextlib.suppress(OSError):
            found += [Path(m.replace("\\\\", "\\")) for m in re.findall(r'"path"\s+"([^"]+)"', (r / "steamapps/libraryfolders.vdf").read_text(errors="replace"))]
        for x in found:
            with contextlib.suppress(OSError):
                if (x / "steamapps").is_dir(): seen.setdefault(x.resolve(), None)
    return list(seen)

def folders(root):
    yield root / f"steamapps/workshop/content/{STEAM_ID}", True
    for n in ("myprojects", "defaultprojects"): yield root / "steamapps/common/wallpaper_engine/projects" / n, False

def scan(extra=""):
    roots = libraries(extra); items = []; other = 0; owns = False
    for root in roots:
        owns = owns or (root / "steamapps/common/wallpaper_engine").is_dir() or (root / f"steamapps/appmanifest_{STEAM_ID}.acf").is_file()
        for box, shop in folders(root):
            try: dirs = sorted((x for x in os.scandir(box) if x.is_dir()), key=lambda x: -x.stat().st_mtime)
            except OSError: continue
            for e in dirs:
                p = Path(e.path)
                try: j = json.loads((p / "project.json").read_text(encoding="utf-8-sig", errors="replace"))
                except (OSError, ValueError): continue
                if not isinstance(j, dict): continue
                kind = str(j.get("type") or "").lower()
                if not kind and j.get("dependency"):       # a preset of another wallpaper
                    with contextlib.suppress(OSError, ValueError, AttributeError): kind = str(json.loads((box / str(j["dependency"]) / "project.json").read_text(encoding="utf-8-sig")).get("type") or "").lower()
                kind = kind or "scene"
                if kind not in ("scene", "video", "web"): other += 1; continue      # .exe wallpapers do not run here
                look = next((p / n for n in (j.get("preview"), "preview.jpg", "preview.png", "preview.gif") if isinstance(n, str) and n and (p / n).is_file()), None)
                if not look: continue
                file = j.get("file") if isinstance(j.get("file"), str) else ""
                items.append({"id": e.name if shop else str(p), "dir": str(p), "name": str(j.get("title") or e.name)[:200], "kind": kind, "path": str(look), "file": str(p / file) if kind == "video" and file else ""})
    say(steam="no" if not roots else "vacio" if not items and owns else "sin" if not items else "bien", items=items, other=other, roots=[str(r) for r in roots])

def show(o):
    """o.screens: { output name: wallpaper folder }. Waits for the program to come up."""
    end = time.monotonic() + 15; want = o["screens"]
    while True:                                             # the screens register a moment after it starts
        have = {}
        with contextlib.suppress(Trouble): have = {x["name"]: x["id"] for x in switch("display", "list", timeout=4)["displays"]}
        if all(n in have for n in want): break
        if time.monotonic() > end:
            if have: break
            raise Trouble("waywallen no llegó a la pantalla")
        time.sleep(.2)
    with Wire() as w:
        known = {f[2].decode() for k, v in w.fields(w.call(26)) if k == 1 for f in [dict(w.fields(v))] if f.get(3) == b"wallpaper_engine"}
        for r in libraries(o.get("library", "")):
            if any(b.is_dir() for b, _ in folders(r)) and str(r) not in known: w.call(27, w.field(1, str(r).encode()) + w.field(2, b"wallpaper_engine"))
        def find():
            l = []; n = 0
            while True:
                r = switch("wallpaper", "list", "--page", str(n), "--page-size", "1000")["wallpapers"]; l += r; n += 1
                if len(r) < 1000: break
            return {k: next((x["id"] for x in l if x["resource"] == k or x["resource"].startswith(k + "/")), None) for k in set(want.values())}
        ids = find()
        if None in ids.values(): w.call(20); ids = find()      # subscribed since the last look
    for folder in dict.fromkeys(want.values()):
        on = [have[n] for n, f in want.items() if f == folder and n in have]
        if ids[folder] is None: raise Trouble("waywallen no reconoce este fondo")
        if on: switch("wallpaper", "apply", ids[folder], *(y for x in on for y in ("--display", x)))

def switch(*c, timeout=40):
    a = note()["app"]
    r = subprocess.run([str(app_dir(a) / "usr/bin/waywallen-switch"), "--json", "--timeout", str(timeout), *c], env=world(a), capture_output=True, text=True)
    if r.returncode: raise Trouble(r.stderr.strip()[:600] or "waywallen no respondió")
    return json.loads(r.stdout or "{}")

def frame(file, to):
    """A sharp still of a video, when ffmpeg happens to be here."""
    if not shutil.which("ffmpeg"): return False
    t = Path(to); t.parent.mkdir(parents=True, exist_ok=True)
    for at in ("1", "0"):
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", at, "-i", file, "-frames:v", "1", "-q:v", "2", str(t)], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=20)
        if t.is_file() and t.stat().st_size: return True
    return False

def main():
    p = argparse.ArgumentParser(prog="live"); p.add_argument("do", choices=["state", "check", "install", "remove", "scan", "run", "show", "pause", "frame"]); p.add_argument("arg", nargs="*")
    a = p.parse_args(); o = a.arg[0] if a.arg else ""
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))          # so that `finally` cleans up after a cancelled download
    try:
        if a.do == "check": check()
        elif a.do == "install": install()
        elif a.do == "remove": remove()
        elif a.do == "scan": scan(o); return 0
        elif a.do == "run": run(json.loads(o or "{}"))
        elif a.do == "show": show(json.loads(o))
        elif a.do == "pause": switch("pause" if o == "1" else "resume")
        elif a.do == "frame": say(ok=frame(*a.arg)); return 0
        say(**state(ok=True)); return 0
    except Trouble as e: say(**state(ok=False, trouble=str(e))); return 1
    except subprocess.TimeoutExpired: say(**state(ok=False, trouble="Tardó demasiado")); return 1

if __name__ == "__main__": sys.exit(main())
