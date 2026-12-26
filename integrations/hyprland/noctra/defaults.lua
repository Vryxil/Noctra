-- Atajos de serie de NOCTRA. Cada actualización reescribe este archivo:
-- los tuyos van en binds.lua, que manda sobre este.
--   { combinación, acción, descripción, opciones }
-- Ninguno lleva «locked = true»: con la sesión bloqueada solo se puede desbloquear.
local key = { repeating = true }

return {
    abrir = {
        { "SUPER + Space",  "@launcher",      "Buscar y abrir aplicaciones" },
        { "SUPER + A",      "@dashboard",     "Ahora: hora, calendario y controles" },
        { "SUPER + N",      "@notifications", "Avisos" },
        { "SUPER + W",      "@wallpapers",    "Fondos de pantalla" },
        { "SUPER + V",      "@clipboard",     "Portapapeles" },
        { "SUPER + R",      "@player",        "Música" },
        { "SUPER + P",      "@performance",   "Rendimiento" },
        { "SUPER + comma",  "@settings",      "Ajustes" },
        { "SUPER + Q",      "$HOME/.local/bin/noctra terminal", "Terminal" },
        { "SUPER + E",      "$HOME/.local/bin/noctra files",    "Archivos" },
    },
    capturas = {
        { "Print",             "@shot-screen", "Capturar la pantalla" },
        { "ALT + Print",       "@shot-window", "Capturar la ventana" },
        { "SHIFT + Print",     "@shot-area",   "Capturar un sector" },
        { "SUPER + SHIFT + C", "@shot",        "Elegir qué capturar" },     -- también para teclados sin Impr
    },
    sesion = {
        { "SUPER + L",      "@lock",          "Bloquear" },
        { "SUPER + Escape", "@session",       "Suspender, reiniciar o apagar" },
        { "SUPER + K",      "@power",         "Perfil de energía" },
    },
    ventanas = {
        { "SUPER + F",         hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), "Pantalla completa" },
        -- Super+V y Super+P son de serie en Hyprland; aquí siguen con Mayús.
        { "SUPER + SHIFT + V", hl.dsp.window.float({ action = "toggle" }), "Ventana flotante" },
        { "SUPER + SHIFT + P", hl.dsp.window.pseudo(), "Ventana a su tamaño" },
    },
    niveles = {
        { "XF86AudioRaiseVolume",  "@volume-up",       "Subir el volumen", key },
        { "XF86AudioLowerVolume",  "@volume-down",     "Bajar el volumen", key },
        { "XF86AudioMute",         "@volume-mute",     "Silenciar" },
        { "XF86AudioMicMute",      "@mic-mute",        "Silenciar el micrófono" },
        { "XF86MonBrightnessUp",   "@brightness-up",   "Subir el brillo", key },
        { "XF86MonBrightnessDown", "@brightness-down", "Bajar el brillo", key },
        { "XF86AudioPlay",         "@media-play",      "Reproducir o pausar" },
        { "XF86AudioPause",        "@media-play",      "Reproducir o pausar" },
        { "XF86AudioNext",         "@media-next",      "Siguiente" },
        { "XF86AudioPrev",         "@media-prev",      "Anterior" },
        -- Sin teclas multimedia:
        { "SUPER + ALT + Up",      "@volume-up",       "Subir el volumen", key },
        { "SUPER + ALT + Down",    "@volume-down",     "Bajar el volumen", key },
        { "SUPER + ALT + M",       "@mic-mute",        "Silenciar el micrófono" },
        { "SUPER + ALT + Right",   "@brightness-up",   "Subir el brillo", key },
        { "SUPER + ALT + Left",    "@brightness-down", "Bajar el brillo", key },
    },
}
