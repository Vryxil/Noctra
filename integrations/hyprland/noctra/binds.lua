-- Atajos de NOCTRA. Este archivo es tuyo: las actualizaciones no lo tocan.
--   "@nombre"  abre un módulo o acción de la shell
--   "orden"    ejecuta un programa
--   función    cualquier cosa de la API hl
local key = { locked = true, repeating = true }
local once = { locked = true }

return {
    { "SUPER + N",      "@notifications" },
    { "SUPER + W",      "@wallpapers" },
    { "SUPER + A",      "@dashboard" },
    { "SUPER + Return", "$HOME/.local/bin/noctra terminal" },
    { "SUPER + E",      "$HOME/.local/bin/noctra files" },
    { "SUPER + V",      "@clipboard" },
    { "SUPER + R",      "@player" },
    { "SUPER + comma",  "@settings" },
    { "SUPER + P",      "@performance" },
    { "SUPER + K",      "@power" },
    { "SUPER + L",      "@lock" },

    { "XF86AudioRaiseVolume",  "@volume-up", key },
    { "XF86AudioLowerVolume",  "@volume-down", key },
    { "XF86AudioMute",         "@volume-mute", once },
    { "XF86AudioMicMute",      "@mic-mute", once },
    { "XF86MonBrightnessUp",   "@brightness-up", key },
    { "XF86MonBrightnessDown", "@brightness-down", key },
    { "XF86AudioPlay",         "@media-play", once },
    { "XF86AudioPause",        "@media-play", once },
    { "XF86AudioNext",         "@media-next", once },
    { "XF86AudioPrev",         "@media-prev", once },
    -- Sin teclas multimedia:
    { "SUPER + ALT + Up",      "@volume-up", key },
    { "SUPER + ALT + Down",    "@volume-down", key },
    { "SUPER + ALT + M",       "@mic-mute", once },
    { "SUPER + ALT + Right",   "@brightness-up", key },
    { "SUPER + ALT + Left",    "@brightness-down", key },

    -- La configuración de serie de Hyprland usa Super+V y Super+P para estas
    -- dos; aquí siguen disponibles con Mayús.
    { "SUPER + SHIFT + V", hl.dsp.window.float({ action = "toggle" }), { description = "Ventana flotante" } },
    { "SUPER + SHIFT + P", hl.dsp.window.pseudo(), { description = "Ventana pseudo" } },
}
