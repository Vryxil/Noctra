"""The record of everything NOCTRA touches, and the only code that writes to
the user's system. Each entry is saved before the change it describes, so an
interrupted install can still be undone."""
import configparser, hashlib, json, os, re, tempfile, time
from pathlib import Path
from common import *

def digest(data): return hashlib.sha256(data).hexdigest()
def read(p):
    try: return Path(p).read_bytes()
    except (OSError, PermissionError): return None

class Ledger:
    def __init__(self):
        self.path = LEDGER / "manifest.json"
        self.backups = LEDGER / "backups"
        self.d = {"format": 1, "version": "", "created": time.strftime("%F %T"), "files": {}, "dirs": [], "blocks": [], "keys": [], "runtime": [],
                  "packages": {"requested": [], "new": [], "before": []}, "services": []}
        if self.path.exists():
            try: self.d.update(json.loads(self.path.read_text()))
            except ValueError: raise Abort(f"el registro {self.path} está dañado; no sigo para no perder el rastro de los cambios")
        self.existed = self.path.exists()

    def save(self):
        if UI.dry: return
        self.path.parent.mkdir(parents=True, exist_ok=True)
        t = self.path.with_suffix(".tmp"); t.write_text(json.dumps(self.d, indent=1, ensure_ascii=False)); os.replace(t, self.path)

    # --- directories -----------------------------------------------------------------------
    def mkdir(self, d, root=False):
        d = Path(d); new = []
        p = d
        while not p.exists(): new.append(p); p = p.parent
        if not new or (UI.dry and str(d) in self.d["dirs"]): return
        for p in reversed(new):
            if str(p) not in self.d["dirs"]: self.d["dirs"].append(str(p))
        self.save()
        if root: sudo("install", "-d", "-m755", d)
        elif not UI.dry: d.mkdir(parents=True, exist_ok=True)

    # --- whole files ----------------------------------------------------------------------------
    def _backup(self, p, data):
        b = self.backups / str(p).lstrip("/")
        if not UI.dry and not b.exists():
            b.parent.mkdir(parents=True, exist_ok=True); b.write_bytes(data); os.chmod(b, 0o600)
        return str(b)

    def put(self, dest, data, mode=0o644, root=False, keep=False):
        """keep: the file belongs to the user once written; never overwrite it."""
        dest = Path(dest); key = str(dest); old = read(dest); e = self.d["files"].get(key)
        if old is None and dest.exists(): raise Abort(f"no puedo leer {dest}")
        if old is not None and keep: 
            if not e: UI.note(f"{pretty(dest)} ya existe: se respeta")
            return "kept"
        if old == data and e and (dest.stat().st_mode & 0o777) == mode: return "same"
        if e is None:
            e = {"origin": "replaced" if old is not None else "created", "root": root}
            if old is not None: e["backup"] = self._backup(dest, old); e["mode"] = dest.stat().st_mode & 0o7777
        elif old is not None and digest(old) not in (e.get("sha"), digest(data)):
            # edited since we wrote it: keep that version before moving on
            e.setdefault("edits", []).append(self._backup(Path(f"{dest}.editado-{time.strftime('%Y%m%d%H%M%S')}"), old))
            UI.warn(f"{pretty(dest)} tenía cambios tuyos; copia en {pretty(e['edits'][-1])}")
        e["sha"] = digest(data); self.d["files"][key] = e
        self.mkdir(dest.parent, root); self.save()
        if UI.dry:
            if root: UI.act(f"sudo install -D -m{mode:o} … {dest}")
            return "new"
        if root:
            self.staged(dest, data, mode)
        else:
            t = dest.with_name(dest.name + ".noctra-tmp"); t.write_bytes(data); os.chmod(t, mode); os.replace(t, dest)
        return "new"

    @staticmethod
    def staged(dest, data, mode):
        with tempfile.TemporaryDirectory(prefix="noctra-") as d:
            t = Path(d) / Path(dest).name; t.write_bytes(data)
            sudo("install", "-D", f"-m{mode:o}", t, dest)

    def tree(self, src, dest, root=False, skip=()):
        n = 0; src = Path(src); want = set()
        for f in sorted(src.rglob("*")):
            if f.is_dir() or "__pycache__" in f.parts or f.name in skip or f.is_symlink(): continue
            t = Path(dest) / f.relative_to(src); want.add(str(t))
            n += self.put(t, f.read_bytes(), 0o755 if os.access(f, os.X_OK) and not root else 0o644, root) == "new"
        # files of a previous version that no longer exist
        for k in [k for k, e in self.d["files"].items() if k.startswith(str(dest) + "/") and k not in want and e["origin"] == "created"]:
            self.drop(k)
        self.save()
        return n

    def drop(self, path):
        """A file an older version put and this one no longer needs. Edited or not ours: it stays."""
        k = str(path); e = self.d["files"].get(k)
        if not e or e["origin"] != "created": return
        if read(k) is not None and digest(read(k)) == e["sha"]:
            sudo("rm", "--", k) if e["root"] else (UI.dry or os.unlink(k))
        del self.d["files"][k]; self.save()

    # --- managed blocks in the user's own files ------------------------------------------------------
    MARK = ("{c} >>> noctra: bloque gestionado, no lo edites >>>", "{c} <<< noctra <<<")
    @classmethod
    def marks(cls, c): return [m.format(c=c) + (" */" if c == "/*" else "") for m in cls.MARK]
    @classmethod
    def strip(cls, text, c, top=False):
        a, b = map(re.escape, cls.marks(c))
        if top: return re.sub(rf"{a}\n.*?{b}\n\n?", "", text, flags=re.S)
        return re.sub(rf"\n?{a}\n.*?{b}\n?", "", text, flags=re.S)

    def block(self, path, lines, c="#", seed=None, top=False):
        path = Path(path); raw = read(path); text = (raw or b"").decode()
        if raw is None and path.is_symlink(): raise Abort(f"{path} es un enlace roto")
        if raw is None and seed is not None: text = seed
        clean = self.strip(text, c, top)
        a, b = self.marks(c); body = "\n".join([a, *lines, b]) + "\n"
        new = body + ("\n" + clean if clean else "") if top else clean + ("" if clean.endswith("\n") or not clean else "\n") + ("\n" if clean else "") + body
        if raw is not None and new == text: return False
        if not any(x["file"] == str(path) for x in self.d["blocks"]):
            x = {"file": str(path), "comment": c, "top": top, "created": raw is None, "seed": digest(self.strip(seed or "", c, top).encode())}
            if raw is not None: x["backup"] = self._backup(path, raw); x["sha"] = digest(raw)
            self.d["blocks"].append(x)
        self.mkdir(path.parent); self.save()
        if not UI.dry:
            real = path.resolve()          # follow dotfile managers' symlinks instead of breaking them
            t = real.with_name(real.name + ".noctra-tmp"); t.write_text(new)
            if real.exists(): os.chmod(t, real.stat().st_mode & 0o777)
            os.replace(t, real)
        return True

    # --- single keys in ini files -----------------------------------------------------------------------
    @staticmethod
    def ini(text, section, key, value):
        """Set (or with None, delete) one key, leaving every other byte alone. Returns (text, previous)."""
        L = text.splitlines(); cur = None; last = -1; hit = -1; prev = None; seen = False
        for i, l in enumerate(L):
            m = re.match(r"\s*\[(.+)\]\s*$", l)
            if m: cur = m.group(1); seen = seen or cur == section
            elif cur == section:
                k = re.match(r"\s*([^=#;]+?)\s*=\s*(.*)$", l)
                if k and k.group(1) == key: hit = i; prev = k.group(2)
            if cur == section and l.strip(): last = i
        if value is None:
            if hit >= 0:
                del L[hit]
                h = next((i for i, l in enumerate(L) if l.strip() == f"[{section}]"), -1)
                if h >= 0 and (h + 1 >= len(L) or not L[h + 1].strip() or L[h + 1].startswith("[")):   # nothing left in the section
                    del L[h]
                    while h < len(L) and not L[h].strip() and (h == 0 or not L[h - 1].strip()): del L[h]
        elif hit >= 0: L[hit] = f"{key}={value}"
        elif seen: L.insert(last + 1, f"{key}={value}")
        else: L += ([""] if L and L[-1].strip() else []) + [f"[{section}]", f"{key}={value}"]
        s = "\n".join(L).rstrip("\n")
        return (s + "\n" if s else ""), prev

    def key(self, path, section, key, value, root=False):
        path = Path(path); raw = read(path); text = (raw or b"").decode()
        new, prev = self.ini(text, section, key, value)
        known = next((x for x in self.d["keys"] if (x["file"], x["section"], x["key"]) == (str(path), section, key)), None)
        if prev == value and known: return False
        if not known:
            x = {"file": str(path), "section": section, "key": key, "before": prev, "after": value, "created": raw is None and not any(k["file"] == str(path) for k in self.d["keys"]), "root": root}
            if raw is not None: x["backup"] = self._backup(path, raw)
            self.d["keys"].append(x)
        else: known["after"] = value
        self.mkdir(path.parent, root); self.save()
        self._write(path, new, root)
        return True

    @staticmethod
    def _write(path, text, root):
        if UI.dry: return
        if root:
            Ledger.staged(path, text.encode(), 0o644)
        else: Path(path).resolve().write_text(text)
