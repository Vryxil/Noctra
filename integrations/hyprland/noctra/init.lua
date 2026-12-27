-- NOCTRA para Hyprland. Se carga con require("noctra") desde hyprland.lua.
-- No edites este archivo ni defaults.lua: usa binds.lua para tus atajos y
-- user.lua para lo demás.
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
    dwindle = { force_split = 2 },                     -- la nueva, a la derecha (o debajo); no donde esté el ratón
})
M.recolor()

hl.curve("noctraSettle", { type = "bezier", points = { { 0.16, 1.0 }, { 0.3, 1.0 } } })
hl.curve("noctraLeave",  { type = "bezier", points = { { 0.4, 0.0 }, { 1.0, 0.6 } } })
hl.animation({ leaf = "windowsIn",   enabled = true, speed = 4.2, bezier = "noctraSettle", style = "popin 94%" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 1.7, bezier = "noctraLeave",  style = "popin 96%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4.2, bezier = "noctraSettle" })
hl.animation({ leaf = "fade",        enabled = true, speed = 2.4, bezier = "noctraSettle" })
hl.animation({ leaf = "border",      enabled = true, speed = 6.0, bezier = "noctraSettle" })
-- Los escritorios están uno al lado del otro: se llega por el lado en el que
-- están. La configuración de serie anima aparte la entrada y la salida.
for _, leaf in ipairs({ "workspaces", "workspacesIn", "workspacesOut" }) do
    hl.animation({ leaf = leaf, enabled = true, speed = 6.4, bezier = "noctraSettle", style = "slide" })
end

-- La shell anima sus propias superficies; dos animaciones a la vez se pelean.
hl.layer_rule({ name = "noctra-quieta", match = { namespace = "^noctra-.*$" }, no_anim = true })
hl.layer_rule({ name = "noctra-dialogos", match = { namespace = "^noctra-(avisos|nivel)$" }, above_lock = 0 })

-- Las ventanas nuevas van siempre al lado derecho. Con force_split no basta:
-- Hyprland divide la ventana activa, que suele ser la que está bajo el ratón.
-- Por eso, mientras coloca la nueva, la activa pasa a ser la última de la
-- derecha; si la nueva no se queda con el foco, vuelve a la que lo tenía.
-- Con dwindle.force_split a 0 o a 1 en user.lua, esto no hace nada.
local before, lent
local function point(w)
    local still = hl.get_config("cursor.no_warps")
    hl.config({ cursor = { no_warps = true } })        -- el puntero no se mueve
    pcall(hl.dispatch, hl.dsp.focus({ window = w }))
    hl.config({ cursor = { no_warps = still } })
end
hl.on("window.open_early", function(new)
    before, lent = nil, nil
    if not new or new.floating or not new.workspace or new.workspace.tiled_layout ~= "dwindle" or hl.get_config("dwindle.force_split") ~= 2 then return end
    local here = hl.get_active_window()
    if here and (here.group or not here.workspace or here.workspace.id ~= new.workspace.id) then return end
    -- Abrir una ventana quita la pantalla completa, salvo que lo hayas cambiado.
    -- Se quita ya, para medir el sitio que ocupa cada una de verdad.
    local full = new.workspace.fullscreen_window
    if full then
        if hl.get_config("misc.on_focus_under_fullscreen") ~= 2 then return end
        pcall(hl.dispatch, hl.dsp.window.fullscreen({ window = full, mode = full.fullscreen == 1 and "maximized" or "fullscreen", action = "unset" }))
    end
    local last, x, y
    for _, w in ipairs(hl.get_windows({ workspace = new.workspace, floating = false, mapped = true })) do
        if w.address ~= new.address and not w.hidden then
            local r, b = w.at.x + w.size.x, w.at.y + w.size.y
            if not last or r > x + 2 or (r > x - 2 and b > y) then last, x, y = w, r, b end
        end
    end
    if not last or last.group or (here and here.address == last.address) then return end
    before, lent = here, last.address
    point(last)
end)
hl.on("window.open", function()
    local w, now = before, hl.get_active_window()
    before = nil
    if w and now and now.address == lent then point(w) end
end)

-- Las aplicaciones piden abrir y guardar al escritorio, que responde con el
-- selector de NOCTRA. Lo que tú hayas definido antes tiene prioridad.
-- Arch no incluye ~/.local/bin, que es donde vive la orden `noctra`.
local path, bin = os.getenv("PATH") or "/usr/local/bin:/usr/bin", (os.getenv("HOME") or "") .. "/.local/bin"
if not (":" .. path .. ":"):find(":" .. bin .. ":", 1, true) then hl.env("PATH", path .. ":" .. bin) end
if not os.getenv("GTK_USE_PORTAL") then hl.env("GTK_USE_PORTAL", "1") end
if not os.getenv("QT_QPA_PLATFORMTHEME") then hl.env("QT_QPA_PLATFORMTHEME", "xdgdesktopportal") end

-- Pantallas, touchpad y gestos elegidos en Ajustes.
load("settings")

-- Atajos: los de serie y, encima, los tuyos de binds.lua. Antes de asignar una
-- tecla se retira la que hubiera, porque Hyprland ejecutaría las dos.
local taken, known = {}, {}
local function id(combo)
    local mods, key = {}, ""
    for word in combo:gmatch("[^+%s]+") do
        local part = word:lower()
        if part == "super" or part == "ctrl" or part == "control" or part == "alt" or part == "shift" then mods[#mods + 1] = part:sub(1, 4) else key = part end
    end
    table.sort(mods)
    return table.concat(mods, "+") .. "+" .. key
end
local function assign(b, group)
    local combo, act, text, o = b[1], b[2], b[3], b[4] or {}
    if type(text) == "table" then text, o = text.description, text end      -- como se escribían antes
    local old = taken[id(combo)]
    pcall(hl.unbind, old or combo)
    if old and old ~= combo then pcall(hl.unbind, combo) end
    taken[id(combo)] = combo
    if act == false then return end
    local k = known[act]                                  -- una acción de serie en otra tecla conserva su nombre
    if k then text, group = text or k[1], group == "tuyos" and k[2] or group end
    text = text or (type(act) == "string" and act or combo)
    if type(act) == "string" then act = act:sub(1, 1) == "@" and hl.dsp.global("noctra:" .. act:sub(2)) or hl.dsp.exec_cmd(act) end
    local opts = { description = "NOCTRA/" .. group .. ": " .. text }
    for k, v in pairs(o) do if k ~= "description" then opts[k] = v end end
    hl.bind(combo, act, opts)
end
local defaults = load("defaults") or {}
for _, group in ipairs({ "abrir", "capturas", "sesion", "ventanas", "niveles" }) do
    for _, b in ipairs(defaults[group] or {}) do known[b[2]] = known[b[2]] or { b[3], group }; assign(b, group) end
end
for _, b in ipairs(load("binds") or {}) do assign(b, "tuyos") end

hl.on("hyprland.start", function() hl.exec_cmd("$HOME/.local/bin/noctra start") end)

load("user")
return M
