-- NOCTRA para Hyprland. Se carga con require("noctra") desde hyprland.lua.
-- No edites este archivo: usa binds.lua para los atajos y user.lua para lo demás.
local M = {}

local function load(name)
    package.loaded["noctra." .. name] = nil
    local ok, r = pcall(require, "noctra." .. name)
    if ok then return r end
    if not tostring(r):find("not found", 1, true) then print("noctra: " .. tostring(r)) end
    return nil
end

local neutral = { accent = "b8becb", second = "b5aeb9", line = "2d3037", lineStrong = "40444c", shadow = "000000", base = "0d0f12" }

-- Bordes y sombras salen del wallpaper. La shell llama aquí tras cada cambio.
function M.recolor()
    local c = load("colors") or neutral
    hl.config({
        general = { col = {
            active_border   = { colors = { "rgba(" .. c.accent .. "cc)", "rgba(" .. c.lineStrong .. "66)" }, angle = 45 },
            inactive_border = "rgba(" .. c.line .. "66)",
        } },
        decoration = { shadow = { color = "rgba(" .. c.shadow .. "99)" } },
        misc = { background_color = "rgb(" .. c.base .. ")" },
    })
end

hl.config({
    general = { gaps_in = 6, gaps_out = 14, border_size = 1, resize_on_border = true },
    decoration = {
        rounding = 18, rounding_power = 3.2,           -- la misma esquina continua que la shell
        shadow = { enabled = true, range = 34, render_power = 3, offset = { 0, 10 } },
        blur = { enabled = true, size = 9, passes = 3, noise = 0.02, contrast = 1.0, brightness = 0.9, vibrancy = 0.25 },
    },
    misc = {
        disable_hyprland_logo = true, disable_splash_rendering = true, force_default_wallpaper = 0,
        allow_session_lock_restore = true,             -- si la shell cae bloqueada, puede volver a bloquear
        key_press_enables_dpms = true, mouse_move_enables_dpms = true,
    },
    animations = { enabled = true },
})
M.recolor()

hl.curve("noctraSettle", { type = "bezier", points = { { 0.16, 1.0 }, { 0.3, 1.0 } } })
hl.curve("noctraLeave",  { type = "bezier", points = { { 0.4, 0.0 }, { 1.0, 0.6 } } })
hl.animation({ leaf = "windowsIn",   enabled = true, speed = 4.2, bezier = "noctraSettle", style = "popin 94%" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 1.7, bezier = "noctraLeave",  style = "popin 96%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4.2, bezier = "noctraSettle" })
hl.animation({ leaf = "fade",        enabled = true, speed = 2.4, bezier = "noctraSettle" })
hl.animation({ leaf = "border",      enabled = true, speed = 6.0, bezier = "noctraSettle" })
hl.animation({ leaf = "workspaces",  enabled = true, speed = 4.4, bezier = "noctraSettle", style = "slidefade 18%" })

-- La shell anima sus propias superficies; dos animaciones a la vez se pelean.
hl.layer_rule({ name = "noctra-quieta", match = { namespace = "^noctra-.*$" }, no_anim = true })
hl.layer_rule({ name = "noctra-dialogos", match = { namespace = "^noctra-(avisos|nivel)$" }, above_lock = 0 })

-- Las aplicaciones piden abrir y guardar al escritorio, que responde con el
-- selector de NOCTRA. Lo que tú hayas definido antes tiene prioridad.
if not os.getenv("GTK_USE_PORTAL") then hl.env("GTK_USE_PORTAL", "1") end
if not os.getenv("QT_QPA_PLATFORMTHEME") then hl.env("QT_QPA_PLATFORMTHEME", "xdgdesktopportal") end

-- Pantallas, touchpad y gestos elegidos en Ajustes.
load("settings")

-- Atajos. Antes de asignar una tecla se retira la que hubiera: Hyprland
-- ejecutaría las dos. El instalador avisa de cuáles eran.
local binds = load("binds") or {}
for _, b in ipairs(binds) do
    pcall(hl.unbind, b[1])
    local act = b[2]
    if type(act) == "string" then act = act:sub(1, 1) == "@" and hl.dsp.global("noctra:" .. act:sub(2)) or hl.dsp.exec_cmd(act) end
    local o = b[3] or {}
    o.description = o.description or ("NOCTRA: " .. (type(b[2]) == "string" and b[2] or b[1]))
    hl.bind(b[1], act, o)
end

hl.on("hyprland.start", function() hl.exec_cmd("$HOME/.local/bin/noctra start") end)

load("user")
return M
