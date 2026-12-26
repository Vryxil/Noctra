"""What this machine is, and whether NOCTRA is healthy on it."""
import glob, json, os, re, socket, subprocess
from pathlib import Path
from common import *

# name -> why. All of them live in the official repositories.
CORE = {"quickshell": "el marco de la shell", "qt6-base": "motor", "qt6-declarative": "interfaces", "qt6-quick3d": "escenas 3D", "qt6-svg": "iconos",
        "qt6-imageformats": "WebP y AVIF", "qt6-wayland": "Wayland", "wayland": "portapapeles", "python": "instalador", "pipewire": "audio", "wireplumber": "audio",
        "upower": "batería", "ttf-mona-sans": "tipografía", "ttf-monaspace-variable": "tipografía de terminal", "libnotify": "avisos desde la terminal",
        "xdg-desktop-portal": "diálogos de abrir y guardar", "xdg-desktop-portal-hyprland": "compartir pantalla", "xdg-desktop-portal-gtk": "modo oscuro en navegadores y aplicaciones", "grim": "capturas de pantalla", "libpulse": "tipo de salida de audio"}
APPS = {"hyprland": "compositor", "kitty": "terminal", "dolphin": "archivos", "breeze": "estilo de Dolphin", "breeze-icons": "iconos de reserva", "papirus-icon-theme": "iconos de archivos"}
OPTIONAL = {"power-profiles-daemon": "perfiles de energía", "networkmanager": "panel de red", "bluez": "panel de Bluetooth", "ddcutil": "brillo y color de monitores externos",
            "hyprsunset": "temperatura de color", "khal": "próximos eventos del calendario"}
SDDM = {"sddm": "pantalla de acceso"}
BUILD = {"cmake": "", "gcc": "", "make": "", "pkgconf": "", "wayland-protocols": ""}
# Programs the user may well be living in by now: named apart before removing them.
LIVED_IN = {"hyprland": "el escritorio", "sddm": "la pantalla de acceso", "networkmanager": "la conexión a la red", "bluez": "Bluetooth", "pipewire": "el sonido", "wireplumber": "el sonido",
            "kitty": "la terminal", "dolphin": "el gestor de archivos", "khal": "el calendario", "python": "Python", "gcc": "el compilador"}
# What each program leaves in the home folder by just running. It only goes when
# NOCTRA brought the program and the program goes too; nothing here is anyone's work.
TRACES = {"quickshell": [CACHE / "quickshell", STATE / "quickshell", DATA / "quickshell", RUNTIME / "quickshell"], "kitty": [CACHE / "kitty"], "ddcutil": [CACHE / "ddcutil"], "khal": [CACHE / "khal"],
          "dolphin": [*CACHE.glob("ksycoca6_*"), CACHE / "dolphin", DATA / "dolphin", STATE / "dolphinstaterc", STATE / "UserFeedback.org.kde.dolphin"], "sddm": [DATA / "sddm", CACHE / "sddm-greeter-qt6", Path("/var/lib/sddm")],
          "baloo": [DATA / "baloo"], "kio": [DATA / f"user-places.xbel{x}" for x in ("", ".bak", ".tbcache")]}     # with KIO gone no KDE program is left to read them
# Settings files NOCTRA started for a program it brought: they leave with it.
STARTED = {"dolphin": [CONFIG / "dolphinrc", CONFIG / "kdeglobals"], "kitty": [CONFIG / "kitty/kitty.conf"]}
SHORTCUTS = {"SUPER+N": "Avisos", "SUPER+W": "Fondos", "SUPER+A": "Dashboard", "SUPER+Q": "Terminal", "SUPER+E": "Dolphin", "SUPER+V": "Portapapeles", "SUPER+R": "Reproductor",
             "SUPER+COMMA": "Ajustes", "SUPER+P": "Rendimiento", "SUPER+K": "Energía", "SUPER+L": "Bloquear", "SUPER+SPACE": "Aplicaciones", "SUPER+ESCAPE": "Suspender, reiniciar o apagar", "SUPER+F": "Pantalla completa",
             "SUPER+SHIFT+V": "Ventana flotante", "SUPER+SHIFT+P": "Ventana pseudo", "PRINT": "Capturar la pantalla", "ALT+PRINT": "Capturar la ventana",
             "SHIFT+PRINT": "Capturar un sector", "SUPER+SHIFT+C": "Elegir qué capturar"}

# Hyprland ships these two doing the same thing: nothing to warn about.
SAME = {"SUPER+Q": r"terminal|kitty|foot|alacritty|ghostty|wezterm", "SUPER+E": r"fileManager|dolphin"}

def os_release():
    try: return dict(re.findall(r'^(\w+)="?([^"\n]*)"?$', Path("/etc/os-release").read_text(), re.M))
    except OSError: return {}

def is_arch():
    r = os_release()
    return have("pacman") and ("arch" in (r.get("ID", ""), *r.get("ID_LIKE", "").split()))

def hypr_dir(): return CONFIG / "hypr"

def normal(combo):
    parts = [x.strip().upper() for x in combo.split("+") if x.strip()]
    parts = [{"ENTER": "RETURN", "WIN": "SUPER", "MOD4": "SUPER", "LOGO": "SUPER"}.get(x, x) for x in parts]
    mods = [m for m in ("SUPER", "CTRL", "ALT", "SHIFT") if m in parts]
    return "+".join(mods + [x for x in parts if x not in ("SUPER", "CTRL", "ALT", "SHIFT", "CONTROL")])

def conflicts():
    """Shortcuts already taken in the user's own Lua files, with file and line."""
    found = []
    for f in sorted(hypr_dir().rglob("*.lua")) if hypr_dir().is_dir() else []:
        if (hypr_dir() / "noctra") in f.parents: continue
        try: text = f.read_text()
        except (OSError, UnicodeDecodeError): continue
        names = dict(re.findall(r'^\s*(?:local\s+)?(\w+)\s*=\s*"([^"]*)"', text, re.M))
        for n, line in enumerate(text.splitlines(), 1):
            m = re.match(r'\s*(?:local\s+\w+\s*=\s*)?hl\.bind\(\s*(.+)', line)
            if not m: continue
            combo = "".join(names.get(t[1], "?") if t[1] else t[0] for t in re.findall(r'"([^"]*)"|\b(\w+)\b', m.group(1).split(",")[0]))
            if normal(combo) in SHORTCUTS and not re.search(SAME.get(normal(combo), r"$^"), line, re.I): found.append((normal(combo), SHORTCUTS[normal(combo)], f, n, line.strip()))
    return found

class Engine:
    """Talks to noctrad exactly as the shell does."""
    def __init__(self, path):
        self.p = subprocess.Popen([str(path)], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, env={**os.environ, "QT_QPA_PLATFORM": "offscreen", "NOCTRA_ONESHOT": "1"})
        self.n = 0
    def call(self, cmd, args=None):
        self.n += 1
        self.p.stdin.write(json.dumps({"id": self.n, "cmd": cmd, "args": args or {}}) + "\n"); self.p.stdin.flush()
        for line in self.p.stdout:
            m = json.loads(line)
            if m.get("id") == self.n:
                if not m["ok"]: raise Abort(m["error"])
                return m["data"]
        raise Abort("el motor se cerró sin responder")
    def close(self):
        try: self.p.stdin.close(); self.p.wait(5)
        except (OSError, subprocess.TimeoutExpired): self.p.kill()

def sddm_overrides():
    """Files read after ours that would win over it."""
    hits = []
    for f in [*sorted(glob.glob("/etc/sddm.conf.d/*.conf")), "/etc/sddm.conf"]:
        try: text = Path(f).read_text()
        except OSError: continue
        if re.search(r"^\s*Current\s*=", text, re.M) and Path(f).name > "10-noctra.conf" or (f == "/etc/sddm.conf" and re.search(r"^\s*Current\s*=", text, re.M)): hits.append(Path(f))
    return [h for h in hits if h.name != "10-noctra.conf"]

def doctor(ledger):
    bad = 0
    def line(ok, name, why=""):
        nonlocal bad
        if ok is False: bad += 1; UI.bad(name + (": " + why if why else ""))
        elif ok is None: UI.warn(name + (": " + why if why else ""))
        else: UI.ok(name + (UI._c("2", "  " + why) if why else ""))
    UI.title("Sistema")
    line(is_arch(), "Arch Linux", os_release().get("PRETTY_NAME", ""))
    k = os.uname().release; line(True, "Kernel", k + ("" if "zen" in k else "  (NOCTRA está pensado para linux-zen: sudo pacman -S linux-zen)"))
    v = version("hyprland"); line(v >= (0, 55) if v else False, "Hyprland", ".".join(map(str, v)) if v else "no instalado")
    m = missing(list(CORE)); line(not m, "Dependencias", "faltan " + ", ".join(m) if m else "completas")
    for p, why in OPTIONAL.items():
        if missing([p]): line(None, why[0].upper() + why[1:], f"no disponible sin {p}")
    UI.title("NOCTRA")
    d = ledger.d
    if not ledger.existed: line(False, "Instalación", "no hay registro"); return bad
    lost = [f for f in d["files"] if not Path(f).exists()]
    line(not lost, "Archivos", f"{len(d['files'])} en su sitio" if not lost else "faltan " + ", ".join(pretty(x) for x in lost[:4]))
    try:
        e = Engine(ROOT / "bin/noctrad"); e.call("input.touchpads"); e.close(); line(True, "Motor", "responde")
    except (OSError, Abort, ValueError) as x: line(False, "Motor", str(x))
    cfg = hypr_dir() / "hyprland.lua"
    if have("Hyprland") and cfg.exists():
        r = subprocess.run(["Hyprland", "--verify-config", "--config", str(cfg)], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, env={**os.environ, "XDG_RUNTIME_DIR": os.environ.get("XDG_RUNTIME_DIR", "/tmp")})
        tail = re.split(r"Config parsing result:", r.stdout)[-1].strip()
        line("config ok" in tail, "Configuración de Hyprland", "válida" if "config ok" in tail else tail[:400])
    line(any(b["file"].endswith("hyprland.lua") for b in d["blocks"]) and "noctra" in cfg.read_text() if cfg.exists() else False, "Integración con Hyprland")
    fonts = out("fc-list", ":", "family"); line("Mona Sans" in fonts, "Tipografía")
    if any(k.startswith("/usr/share/sddm") for k in d["files"]):
        o = sddm_overrides(); line(SDDM_VAR.is_dir() and os.access(SDDM_VAR, os.W_OK), "Tema de SDDM", "recibe la paleta" )
        for f in o:
            if "Current=noctra" not in f.read_text().replace(" ", ""): line(None, "SDDM", f"{f} elige otro tema")
    if (DATA / "xdg-desktop-portal/portals/noctra.portal").exists() and os.environ.get("WAYLAND_DISPLAY"):
        o = succeeds("busctl", "--user", "status", "org.freedesktop.impl.portal.desktop.noctra"); line(True if o else None, "Abrir y guardar archivos", "lo atiende NOCTRA" if o else "responderá cuando la shell esté en marcha")
    if have("systemctl"):
        s = service("power-profiles-daemon.service", verb="is-active"); line(True if s == "active" else None, "Perfiles de energía", "activos" if s == "active" else "el servicio no está en marcha")
    r = subprocess.run([str(HOME / ".local/bin/noctra"), "status"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True) if (HOME / ".local/bin/noctra").exists() else None
    line(True if r and r.returncode == 0 else None, "Shell", "en marcha" if r and r.returncode == 0 else "no está en marcha en esta sesión")
    return bad
