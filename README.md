# NOCTRA

Shell de escritorio para Arch Linux y Hyprland. Una sola pieza: barra, avisos, galería de fondos, panel principal, portapapeles, reproductor, ajustes, rendimiento, energía, bloqueo, selector de archivos y pantalla de inicio de sesión, todo con los colores del fondo que tengas puesto.

![Panel principal](docs/panel.jpg)

| Reproductor | Galería |
|---|---|
| ![Reproductor](docs/reproductor.jpg) | ![Galería](docs/galeria.jpg) |
| **Ajustes** | **Selector de archivos** |
| ![Ajustes](docs/ajustes.jpg) | ![Selector de archivos](docs/archivos.jpg) |

## Instalar

Necesitas Arch Linux con Hyprland 0.55 o posterior (configuración en Lua).

```bash
git clone https://github.com/Vryxil/Noctra
cd Noctra
./install.sh --dry-run
```

`--dry-run` enseña cada cambio sin hacer ninguno. Si te convence:

```bash
./install.sh
```

Pregunta antes de instalar paquetes o tocar algo fuera de tu carpeta personal. Se puede repetir para actualizar. Para dejar partes fuera: `--no-kitty`, `--no-dolphin`, `--no-sddm`, `--no-dialogs`, `--no-optional`. AUR solo se usa con `--aur`.

`noctra doctor` comprueba la instalación.

## Atajos

| | | | |
|---|---|---|---|
| `Super + A` | Panel principal | `Super + ,` | Ajustes |
| `Super + N` | Avisos | `Super + P` | Rendimiento |
| `Super + W` | Fondos | `Super + K` | Energía |
| `Super + V` | Portapapeles | `Super + L` | Bloquear |
| `Super + R` | Reproductor | `Super + Intro` | Kitty |
| `Super + E` | Dolphin | `Super + Alt + flechas` | Volumen y brillo |

Las teclas multimedia también funcionan. Los atajos están en `~/.config/hypr/noctra/binds.lua`; tus propios ajustes de Hyprland, en `user.lua` al lado. Las actualizaciones no tocan ninguno de los dos.

Hyprland usa de serie `Super + V` y `Super + P` para ventana flotante y pseudo: pasan a `Super + Mayús + V` y `Super + Mayús + P`.

## Quitar

```bash
noctra uninstall --dry-run
```

```bash
noctra uninstall
```

Restaura los archivos que había antes, retira solo lo que puso NOCTRA y conserva en una copia lo que hayas editado después. Los paquetes que ya tenías no se tocan; los que instaló se quitan si nada más los necesita, y pregunta aparte por programas como Kitty o Dolphin. Si borraste la instalación a mano, `./uninstall.sh` desde el repositorio hace lo mismo.

## Conviene saber

- **Diálogos de abrir y guardar.** NOCTRA hace de selector de archivos mediante `xdg-desktop-portal`. Firefox, las aplicaciones GTK 4 y las Qt lo usan sin más. Las que dibujan su propio diálogo GTK reciben la paleta. Una aplicación ya abierta lo nota al reiniciarla.
- **Dolphin** toma los colores nuevos en la siguiente ventana que abras. Kitty y Hyprland, al momento.
- **Portapapeles.** El historial vive en memoria. Se descarta lo que los gestores de contraseñas marcan como secreto y lo que parece una clave.
- **Monitores externos.** Brillo y color por DDC/CI necesitan `ddcutil` y permiso sobre `/dev/i2c-*`. Solo aparecen los controles que el monitor declara.
- **Equipos modestos.** Ajustes → Movimiento → Efectos → Reducidos: superficies opacas, sin 3D y con animaciones mucho más cortas.

## Estructura

```
engine/        noctrad: paleta, miniaturas, portapapeles, sensores, brillo, portal de archivos (C++/Qt)
  templates/   lo que se genera para Kitty, Dolphin, GTK, Hyprland y SDDM
shell/         la interfaz (Quickshell/QML)
  design/      tokens: color, letra, movimiento, iconos
  components/  piezas compartidas
  core/        estado, preferencias, conexión con el motor
  services/    audio, red, energía, avisos… una sola instancia de cada uno
  modules/     un módulo por carpeta
  surfaces/    barra, avisos emergentes, selector de archivos
  lock/        bloqueo con PAM
integrations/  Hyprland, Kitty, SDDM, systemd, portal
installer/     instalación con registro de cambios
uninstaller/   restauración a partir de ese registro
assets/        fondos y sonidos originales
```

Las reglas visuales están en [DESIGN.md](DESIGN.md).

Para trabajar sobre el código sin instalar, `tools/dev.sh` compila el motor y arranca la shell desde esta carpeta, recargando al guardar. Tras cambiar un shader, `tools/build-shaders.sh`.
