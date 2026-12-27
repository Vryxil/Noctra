"""Shared ground for the installer and the uninstaller: output, commands,
paths and pacman. Standard library only."""
import json, os, re, shlex, shutil, subprocess, sys, time
from pathlib import Path

HOME = Path.home()
def _xdg(var, default): return Path(os.environ.get(var) or HOME / default)
CONFIG, DATA = _xdg("XDG_CONFIG_HOME", ".config"), _xdg("XDG_DATA_HOME", ".local/share")
STATE, CACHE = _xdg("XDG_STATE_HOME", ".local/state"), _xdg("XDG_CACHE_HOME", ".cache")
ROOT = DATA / "noctra"
LEDGER = STATE / "noctra" / "ledger"
RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
SDDM_VAR = Path("/var/lib/noctra/sddm")
SDDM_THEME = Path("/usr/share/sddm/themes/noctra")

# --- language -----------------------------------------------------------------------------
def language():
    """What NOCTRA_LANG says, what was chosen in Settings, or the system's own."""
    v = os.environ.get("NOCTRA_LANG", "")
    if not v:
        try: v = json.loads((CONFIG / "noctra/config.json").read_text())["locale"]["language"]
        except (OSError, ValueError, KeyError, TypeError): v = ""
    if v in ("es", "en"): return v
    said = next((x for k in ("LC_ALL", "LC_MESSAGES", "LANG") if (x := os.environ.get(k, "")) and not re.match(r"(C|POSIX)\b", x)), "es")
    return "es" if re.match("es|ca|gl|eu|ast", said) else "en"

LANGUAGE = language()
_book = {}
if LANGUAGE == "en":
    try: _book = json.loads((Path(__file__).resolve().parent / "en.json").read_text(encoding="utf-8"))
    except (OSError, ValueError): pass

def T(text, *values):
    """The text in the user's language, with its {} filled in. Spanish when nobody translated it."""
    text = _book.get(text, text)
    return text.format(*values) if values else text

class Abort(Exception):
    """A stop with an explanation, not a crash."""

class UI:
    dry = False
    yes = False
    log = None
    tty = sys.stdout.isatty() and not os.environ.get("NO_COLOR")

    @classmethod
    def _c(cls, code, s): return f"\033[{code}m{s}\033[0m" if cls.tty else s
    @classmethod
    def _w(cls, text, plain=None):
        print(text, flush=True)
        if cls.log: cls.log.write(time.strftime("%H:%M:%S ") + (plain if plain is not None else text) + "\n"); cls.log.flush()
    @classmethod
    def title(cls, s): cls._w("\n" + cls._c("1", s), "\n== " + s)
    @classmethod
    def ok(cls, s): cls._w("  " + s)
    @classmethod
    def act(cls, s): cls._w("  " + (cls._c("2", T("simulado  ")) if cls.dry else "") + s, ("simulado: " if cls.dry else "") + s)
    @classmethod
    def note(cls, s): cls._w("  " + cls._c("2", s), s)
    @classmethod
    def warn(cls, s): cls._w("  " + cls._c("33", T("Atención: ")) + s, "AVISO: " + s)
    @classmethod
    def bad(cls, s): cls._w("  " + cls._c("31", "Error: ") + s, "ERROR: " + s)

    @classmethod
    def ask(cls, question, default=True):
        if cls.yes or cls.dry: return default
        if not sys.stdin.isatty(): return False
        while True:
            a = input(f"  {question} [{T('S/n') if default else T('s/N')}] ").strip().lower()
            if cls.log: cls.log.write(f"pregunta: {question} -> {a or 'por defecto'}\n")
            if not a: return default
            if a[0] in "sy": return True
            if a[0] == "n": return False

    @classmethod
    def open_log(cls, name):
        d = STATE / "noctra"
        if cls.dry: return
        d.mkdir(parents=True, exist_ok=True)
        cls.log = open(d / name, "a", encoding="utf-8")
        cls.log.write(f"\n---- {time.strftime('%Y-%m-%d %H:%M:%S')} {' '.join(sys.argv)}\n")

def pretty(p):
    s = str(p)
    return "~" + s[len(str(HOME)):] if s.startswith(str(HOME) + "/") else s

def have(cmd): return shutil.which(cmd) is not None

def out(*cmd, **kw):
    """Read-only query; empty string when it fails."""
    try: return subprocess.run([str(c) for c in cmd], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=kw.get("timeout", 30)).stdout.strip()
    except (OSError, subprocess.TimeoutExpired): return ""

def succeeds(*cmd, timeout=30):
    try: return subprocess.run([str(c) for c in cmd], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=timeout).returncode == 0
    except (OSError, subprocess.TimeoutExpired): return False

def run(*cmd, quiet=False, check=True, cwd=None):
    cmd = [str(c) for c in cmd]
    if UI.dry: UI.act(shlex.join(cmd)); return True
    if UI.log: UI.log.write("$ " + shlex.join(cmd) + "\n"); UI.log.flush()
    r = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE if quiet else None, stderr=subprocess.STDOUT if quiet else None, text=True)
    if quiet and UI.log and r.stdout: UI.log.write(r.stdout)
    if r.returncode and check:
        if quiet and r.stdout: print("\n".join(r.stdout.splitlines()[-15:]))
        raise Abort(T("falló: {}", shlex.join(cmd)))
    return r.returncode == 0

_granted = False
def sudo(*cmd, quiet=False, check=True):
    """Every privileged command is shown before it runs, and the first asks."""
    global _granted
    line = shlex.join(str(c) for c in cmd)
    if UI.dry: UI.act("sudo " + line); return True
    if os.geteuid() == 0: return run(*cmd, quiet=quiet, check=check)
    if not _granted:
        UI.note(T("Hacen falta permisos de administrador. Cada orden se muestra antes de ejecutarse."))
        if not UI.ask(T("¿Continuar con sudo?")): raise Abort(T("se necesitan permisos para: ") + line)
        _granted = True
    UI._w("  " + UI._c("2", "sudo " + line), "sudo " + line)
    return run("sudo", *cmd, quiet=quiet, check=check)

# --- pacman -------------------------------------------------------------------------------
def installed(): return set(out("pacman", "-Qq").split())
def missing(pkgs):
    """pacman -T understands provides, so quickshell-git satisfies quickshell."""
    r = subprocess.run(["pacman", "-T", *pkgs], stdout=subprocess.PIPE, text=True)
    return r.stdout.split()
def in_repos(pkg): return succeeds("pacman", "-Si", pkg)
def version(pkg):
    m = re.match(r"\S+ (?:\d+:)?([\d.]+)", out("pacman", "-Q", pkg))
    return tuple(int(x) for x in m.group(1).split(".") if x) if m else ()

def packages():
    """name -> (who needs it, came as a dependency), read in one go."""
    text = subprocess.run(["pacman", "-Qi"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, env={**os.environ, "LC_ALL": "C"}).stdout; all_ = {}
    for block in re.split(r"\n\n(?=Name )", text):
        name = re.search(r"^Name\s*: (\S+)", block, re.M); by = re.search(r"^Required By\s*: (.*(?:\n {10,}.*)*)", block, re.M)
        if name: all_[name.group(1)] = (set(by.group(1).split()) - {"None"} if by else set(), "Installed as a dependency" in block)
    return all_

def service(name, user=False, verb="is-enabled"):
    return out("systemctl", *(["--user"] if user else []), verb, name)
