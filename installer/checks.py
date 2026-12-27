"""What this machine is, and whether NOCTRA is healthy on it."""
import glob, json, os, re, socket, subprocess
from pathlib import Path
from common import *

# name -> why. All of them live in the official repositories.
CORE = {"quickshell": T("el marco de la shell"), "qt6-base": T("motor"), "qt6-declarative": "interfaces", "qt6-quick3d": T("escenas 3D"), "qt6-svg": T("iconos"),
        "qt6-imageformats": T("WebP y AVIF"), "qt6-wayland": "Wayland", "wayland": T("portapapeles"), "python": T("instalador"), "pipewire": "audio", "wireplumber": "audio",
        "upower": T("batería"), "ttf-mona-sans": T("tipografía"), "ttf-monaspace-variable": T("tipografía de terminal"), "libnotify": T("avisos desde la terminal"),
        "xdg-desktop-portal": T("diálogos de abrir y guardar"), "xdg-desktop-portal-hyprland": T("compartir pantalla"), "xdg-desktop-portal-gtk": T("modo oscuro en navegadores y aplicaciones"), "grim": T("capturas de pantalla"), "libpulse": T("tipo de salida de audio")}
APPS = {"hyprland": T("compositor"), "kitty": "terminal", "dolphin": T("archivos"), "breeze": T("estilo de Dolphin"), "breeze-icons": T("iconos de reserva"), "papirus-icon-theme": T("iconos de archivos")}
OPTIONAL = {"power-profiles-daemon": T("perfiles de energía"), "networkmanager": T("panel de red"), "bluez": T("panel de Bluetooth"), "ddcutil": T("brillo y color de monitores externos"),
            "hyprsunset": T("temperatura de color"), "khal": T("próximos eventos del calendario")}
SDDM = {"sddm": T("pantalla de acceso")}
BUILD = {"cmake": "", "gcc": "", "make": "", "pkgconf": "", "wayland-protocols": ""}
# Programs the user may well be living in by now: named apart before removing them.
LIVED_IN = {"hyprland": T("el escritorio"), "sddm": T("la pantalla de acceso"), "networkmanager": T("la conexión a la red"), "bluez": "Bluetooth", "pipewire": T("el sonido"), "wireplumber": T("el sonido"),
            "kitty": T("la terminal"), "dolphin": T("el gestor de archivos"), "khal": T("el calendario"), "python": "Python", "gcc": T("el compilador")}
# What each program leaves in the home folder by just running. It only goes when
# NOCTRA brought the program and the program goes too; nothing here is anyone's work.
TRACES = {"quickshell": [CACHE / "quickshell", STATE / "quickshell", DATA / "quickshell", RUNTIME / "quickshell"], "kitty": [CACHE / "kitty"], "ddcutil": [CACHE / "ddcutil"], "khal": [CACHE / "khal"],
          "dolphin": [*CACHE.glob("ksycoca6_*"), CACHE / "dolphin", DATA / "dolphin", STATE / "dolphinstaterc", STATE / "UserFeedback.org.kde.dolphin"], "sddm": [DATA / "sddm", CACHE / "sddm-greeter-qt6", Path("/var/lib/sddm")],
          "baloo": [DATA / "baloo"], "kio": [DATA / f"user-places.xbel{x}" for x in ("", ".bak", ".tbcache")]}     # with KIO gone no KDE program is left to read them
# Settings files NOCTRA started for a program it brought: they leave with it.
STARTED = {"dolphin": [CONFIG / "dolphinrc", CONFIG / "kdeglobals"], "kitty": [CONFIG / "kitty/kitty.conf"]}
SHORTCUTS = {"SUPER+N": T("Avisos"), "SUPER+W": T("Fondos"), "SUPER+A": "Dashboard", "SUPER+Q": "Terminal", "SUPER+E": "Dolphin", "SUPER+V": T("Portapapeles"), "SUPER+R": T("Reproductor"),
             "SUPER+COMMA": T("Ajustes"), "SUPER+P": T("Rendimiento"), "SUPER+K": T("Energía"), "SUPER+L": T("Bloquear"), "SUPER+SPACE": T("Aplicaciones"), "SUPER+ESCAPE": T("Suspender, reiniciar o apagar"), "SUPER+F": T("Pantalla completa"),
             "SUPER+SHIFT+V": T("Ventana flotante"), "SUPER+SHIFT+P": T("Ventana pseudo"), "PRINT": T("Elegir qué capturar"), "ALT+PRINT": T("Capturar la ventana"),
             "SHIFT+PRINT": T("Capturar la pantalla"), "SUPER+SHIFT+C": T("Elegir qué capturar")}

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
        raise Abort(T("el motor se cerró sin responder"))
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

def picker(conf):
    """The program Hyprland's portal asks what to share with, or "" for its own."""
    try: text = conf.read_text()
    except (OSError, UnicodeDecodeError): return ""
    section = re.findall(r"^\s*(?:screencopy:|)custom_picker_binary\s*=\s*([^#\n]*?)\s*(?:#.*)?$", text, re.M)
    return section[-1] if section else ""

def doctor(ledger):
    bad = 0
    def line(ok, name, why=""):
        nonlocal bad
        if ok is False: bad += 1; UI.bad(name + (": " + why if why else ""))
        elif ok is None: UI.warn(name + (": " + why if why else ""))
        else: UI.ok(name + (UI._c("2", "  " + why) if why else ""))
    UI.title(T("Sistema"))
    line(is_arch(), "Arch Linux", os_release().get("PRETTY_NAME", ""))
    k = os.uname().release; line(True, "Kernel", k + ("" if "zen" in k else T("  (NOCTRA está pensado para linux-zen: sudo pacman -S linux-zen)")))
    v = version("hyprland"); line(v >= (0, 55) if v else False, "Hyprland", ".".join(map(str, v)) if v else T("no instalado"))
    m = missing(list(CORE)); line(not m, T("Dependencias"), T("faltan ") + ", ".join(m) if m else T("completas"))
    for p, why in OPTIONAL.items():
        if missing([p]): line(None, why[0].upper() + why[1:], T("no disponible sin {}", p))
    UI.title("NOCTRA")
    d = ledger.d
    if not ledger.existed: line(False, T("Instalación"), T("no hay registro")); return bad
    lost = [f for f in d["files"] if not Path(f).exists()]
    line(not lost, T("Archivos"), T("{} en su sitio", len(d['files'])) if not lost else T("faltan ") + ", ".join(pretty(x) for x in lost[:4]))
    try:
        e = Engine(ROOT / "bin/noctrad"); e.call("input.touchpads"); e.close(); line(True, T("Motor"), T("responde"))
    except (OSError, Abort, ValueError) as x: line(False, T("Motor"), str(x))
    cfg = hypr_dir() / "hyprland.lua"
    if have("Hyprland") and cfg.exists():
        r = subprocess.run(["Hyprland", "--verify-config", "--config", str(cfg)], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, env={**os.environ, "XDG_RUNTIME_DIR": os.environ.get("XDG_RUNTIME_DIR", "/tmp")})
        tail = re.split(r"Config parsing result:", r.stdout)[-1].strip()
        line("config ok" in tail, T("Configuración de Hyprland"), T("válida") if "config ok" in tail else tail[:400])
    line(any(b["file"].endswith("hyprland.lua") for b in d["blocks"]) and "noctra" in cfg.read_text() if cfg.exists() else False, T("Integración con Hyprland"))
    fonts = out("fc-list", ":", "family"); line("Mona Sans" in fonts, T("Tipografía"))
    if any(k.startswith("/usr/share/sddm") for k in d["files"]):
        o = sddm_overrides(); line(SDDM_VAR.is_dir() and os.access(SDDM_VAR, os.W_OK), T("Tema de SDDM"), T("recibe la paleta") )
        for f in o:
            if "Current=noctra" not in f.read_text().replace(" ", ""): line(None, "SDDM", T("{} elige otro tema", f))
    if (DATA / "xdg-desktop-portal/portals/noctra.portal").exists() and os.environ.get("WAYLAND_DISPLAY"):
        o = succeeds("busctl", "--user", "status", "org.freedesktop.impl.portal.desktop.noctra"); line(True if o else None, T("Abrir y guardar archivos"), T("lo atiende NOCTRA") if o else T("responderá cuando la shell esté en marcha"))
    if any(b["file"].endswith("xdph.conf") for b in d["blocks"]):
        o = picker(hypr_dir() / "xdph.conf"); mine = o == f"{ROOT}/bin/share-picker"; line(True if mine else None, T("Compartir pantalla"), T("lo atiende NOCTRA") if mine else T("lo atiende {}", o or "hyprland-share-picker"))
    if have("systemctl"):
        s = service("power-profiles-daemon.service", verb="is-active"); line(True if s == "active" else None, T("Perfiles de energía"), T("activos") if s == "active" else T("el servicio no está en marcha"))
    r = subprocess.run([str(HOME / ".local/bin/noctra"), "status"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True) if (HOME / ".local/bin/noctra").exists() else None
    if r and r.returncode == 0 and '"keeper"' in r.stdout:
        mine = '"keeper":true' in r.stdout.replace(" ", ""); line(True if mine else None, T("Contraseña de administrador"), T("la pide NOCTRA") if mine else T("la pide otro programa"))
    line(True if r and r.returncode == 0 else None, "Shell", T("en marcha") if r and r.returncode == 0 else T("no está en marcha en esta sesión"))
    return bad
