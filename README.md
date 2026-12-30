**Español** · [English](README.en.md)

# NOCTRA

Shell de escritorio para Arch Linux y Hyprland. Una sola pieza: barra, avisos, galería de fondos, panel principal, portapapeles, reproductor, ajustes, rendimiento, energía, bloqueo, selector de archivos y pantalla de inicio de sesión, todo con los colores del fondo que tengas puesto.

![Panel principal](docs/panel.jpg)

| Reproductor | Galería |
|---|---|
| ![Reproductor](docs/reproductor.jpg) | ![Galería](docs/galeria.jpg) |
| **Ajustes** | **Selector de archivos** |
| ![Ajustes](docs/ajustes.jpg) | ![Selector de archivos](docs/archivos.jpg) |

NOCTRA habla español e inglés. Sigue el idioma de tu sistema; para elegirlo tú, Ajustes → Idioma. La pantalla de acceso, el instalador y la orden `noctra` van detrás.

## Instalar

Necesitas Arch Linux con Hyprland 0.55 o posterior (configuración en Lua).

```bash
curl -fsSL https://raw.githubusercontent.com/Vryxil/Noctra/main/get.sh | bash
```

Enseña lo que va a hacer y pregunta antes de instalar paquetes o tocar algo fuera de tu carpeta personal. Para verlo todo sin cambiar nada:

```bash
curl -fsSL https://raw.githubusercontent.com/Vryxil/Noctra/main/get.sh | bash -s -- --dry-run
```

Las opciones van detrás de `-s --`. Para dejar partes fuera: `--no-kitty`, `--no-dolphin`, `--no-sddm`, `--no-dialogs`, `--no-optional`. AUR solo se usa con `--aur`. Si prefieres clonar el repositorio, `./install.sh` acepta lo mismo.

## Actualizar

```bash
noctra update
```

Si la terminal dice que no encuentra `noctra`, abre otra con `Super + Q`: la orden vive en `~/.local/bin` y solo la ven las que se abren después de instalar. Equivale a repetir la instalación: pone los archivos nuevos, cambia los que cambiaron y retira los que ya no se usan. Tus ajustes, `binds.lua` y `user.lua` se quedan como están.

`noctra doctor` comprueba la instalación.

## Atajos

| | | | |
|---|---|---|---|
| `Super + Espacio` | Buscar y abrir aplicaciones | `Super + ,` | Ajustes |
| `Super + A` | Panel principal | `Super + P` | Rendimiento |
| `Super + N` | Avisos | `Super + K` | Perfil de energía |
| `Super + W` | Fondos | `Super + Esc` | Suspender, reiniciar o apagar |
| `Super + V` | Portapapeles | `Super + L` | Bloquear |
| `Super + R` | Reproductor | `Super + F` | Pantalla completa |
| `Super + Q` | Terminal | `Super + E` | Archivos |
| `Super + Alt + flechas` | Volumen y brillo | `Super + Alt + M` | Micrófono |

| Capturas de pantalla | |
|---|---|
| `Impr` | Elegir entre un sector, una ventana o la pantalla |
| `Mayús + Impr` | La pantalla completa, al momento |
| `Alt + Impr` | La ventana activa, al momento y con sus esquinas transparentes |
| `Super + Mayús + C` | Lo mismo que `Impr`, para teclados que no la tienen |

Van al portapapeles y a `Capturas`, dentro de tu carpeta de imágenes. Las dos cosas se cambian en Ajustes → Capturas.

La lista completa, con los tuyos incluidos, está en Ajustes → Atajos. Para cambiarlos, escribe los que quieras en `~/.config/hypr/noctra/binds.lua`: mandan sobre los de serie. Tus propios ajustes de Hyprland van en `user.lua`, al lado.

Hyprland usa de serie `Super + V` y `Super + P` para ventana flotante y pseudo: pasan a `Super + Mayús + V` y `Super + Mayús + P`.

En el reproductor, las flechas cambian de canción y `Mayús + flechas` de aplicación.

## Fondos

`Super + W` abre la galería. Al elegir uno, los colores de todo el sistema salen de él. La papelera, o `Supr` dos veces, elimina el archivo para siempre, sea tuyo o descargado de Wallhaven. Las carpetas, el cambio automático y las dos fuentes opcionales están en Ajustes → Fondos.

**Wallhaven** añade un estante «En línea»: entra y escribe, también en español, o mira sin escribir nada los últimos, el toplist, los que están en alza o unos al azar. Lo que descargues va a la carpeta que elijas.

**Wallpaper Engine** mueve los fondos que tienes en Steam. Al activarlo se descarga y configura solo (unos 220 MB, 530 MB en disco) y aparece su estante en la galería.

- Hace falta tener Wallpaper Engine en tu biblioteca de Steam. Los fondos se eligen y descargan desde allí; NOCTRA solo los lee.
- Valen los vídeos, las escenas y las páginas web. Los que son un programa de Windows, no.
- Se paran con una ventana a pantalla completa y con la sesión bloqueada; también sin el cargador, si quieres.
- Cada 2 días mira si hay versión nueva. Puedes dejarlo en manual, que se instalen solas o que solo te avise. Si una versión nueva no funciona, se queda la anterior.
- Al apagarlo eliges si borrar todo lo descargado. Está en `~/.local/share/noctra/live`, y no toca un waywallen que ya tuvieras.

## Quitar

```bash
noctra uninstall --dry-run
```

```bash
noctra uninstall
```

Lo quita todo: archivos, ajustes, servicios que activó, temas, cachés y los paquetes que instaló, con todas sus dependencias, también las que hayan llegado después con las actualizaciones del sistema. Lo que había antes vuelve a su sitio. La vista previa lo enumera, y avisa si entre esos paquetes hay algo que quizá uses a diario, como la terminal o la pantalla de acceso.

Wallpaper Engine, si lo activaste, se va con lo demás. Tus capturas, los fondos que descargaste y los de Steam son tuyos y no se tocan. Aparte de eso, solo se quedan los paquetes que ya tenías y los que otro programa necesita. `--keep-packages` conserva los que instaló NOCTRA; `--keep-data`, tus preferencias y una copia de lo que hayas editado. Si borraste la instalación a mano, `./uninstall.sh` desde el repositorio hace lo mismo.

## Conviene saber

- **Diálogos de abrir y guardar.** NOCTRA hace de selector de archivos mediante `xdg-desktop-portal`. Firefox, las aplicaciones GTK 4 y las Qt lo usan sin más. Las que dibujan su propio diálogo GTK reciben la paleta. Una aplicación ya abierta lo nota al reiniciarla.
- **Telegram.** Con «Color de acento del sistema» activado en sus ajustes de chat, toma el acento de NOCTRA al arrancar: si cambias de fondo, ciérralo del todo y vuelve a abrirlo. El paquete de Arch lo recibe cuando se abre desde el lanzador de NOCTRA.
- **Compartir pantalla.** Cuando OBS, un navegador o una videollamada quiere ver algo, NOCTRA pregunta qué: una pantalla, una ventana, un escritorio o el sector que dibujes. «No volver a preguntar» deja que esa aplicación recuerde la elección.
- **Contraseña de administrador.** La pide NOCTRA cuando una aplicación necesita permiso, en lugar del agente de polkit que hubiera. Se apaga en Ajustes → Energía y bloqueo. `sudo` en una terminal sigue preguntando en la terminal.
- **Clima.** El panel principal enseña el cielo de tu ciudad; al pulsar la tarjeta, las próximas horas dejan sitio a los próximos días. La ciudad, las unidades y el interruptor están en Ajustes → Clima. Sin ciudad, o apagado, no se consulta nada.
- **Notas.** En el panel principal, pulsa la tarjeta o `Tab` y escribe; `Intro` la guarda y al salir a medias también. Se quedan en tu equipo, en `~/.local/state/noctra/notes.txt`, una por línea. Al desinstalar se borran, salvo con `--keep-data`.
- **Modo oscuro.** Navegadores y aplicaciones siguen el modo de Ajustes → Color. Los que estén en «claro» u «oscuro» fijo en sus propias preferencias no hacen caso al sistema.
- **Puntero.** Sale del fondo, como lo demás, y cambia con él. En Ajustes → Color se elige el tamaño o se apaga, y entonces vuelve el que tenías. Una aplicación ya abierta puede tardar en notarlo hasta que la reinicies.
- **Pantalla completa y bloqueo.** Los avisos esperan en silencio y al salir uno solo dice qué ha llegado; los críticos sí aparecen a pantalla completa. Con la sesión bloqueada solo se puede desbloquear: `Intro` o un clic abren la contraseña, y ningún atajo responde, tampoco el volumen, el brillo ni la música.
- **DNS.** El de Ajustes → Red se aplica mientras NOCTRA está en marcha, sin contraseña y sin tocar el perfil guardado de la red.
- **Dolphin** toma los colores nuevos en la siguiente ventana que abras. Kitty y Hyprland, al momento.
- **Portapapeles.** El historial vive en memoria. Se descarta lo que los gestores de contraseñas marcan como secreto y lo que parece una clave.
- **Monitores externos.** Brillo y color por DDC/CI necesitan `ddcutil` y permiso sobre `/dev/i2c-*`. Solo aparecen los controles que el monitor declara.
- **Equipos modestos.** Ajustes → Movimiento → Efectos → Reducidos: superficies opacas, sin 3D y con animaciones mucho más cortas.

## Estructura

```
engine/        noctrad: paleta, miniaturas, portapapeles, sensores, brillo, portales de archivos y pantalla (C++/Qt)
  templates/   lo que se genera para Kitty, Dolphin, GTK, Hyprland y SDDM
shell/         la interfaz (Quickshell/QML)
  design/      tokens: color, letra, movimiento, iconos
  components/  piezas compartidas
  core/        estado, preferencias, idioma, conexión con el motor
  services/    audio, red, energía, avisos… una sola instancia de cada uno
  modules/     un módulo por carpeta
  surfaces/    barra, avisos emergentes, capturas, archivos, compartir, permisos
  lock/        bloqueo con PAM
  i18n/        el libro en inglés: el español va escrito en el código
integrations/  Hyprland, Kitty, SDDM, systemd, portal
installer/     instalación con registro de cambios
uninstaller/   restauración a partir de ese registro
assets/        fondos y sonidos originales
```

Las reglas visuales están en [DESIGN.md](DESIGN.md).

Para trabajar sobre el código sin instalar, `tools/dev.sh` compila el motor y arranca la shell desde esta carpeta, recargando al guardar. Tras cambiar un shader, `tools/build-shaders.sh`; tras cambiar un texto, `tools/check-lang.py` dice qué falta por traducir.

## Créditos

Diseñado y desarrollado por [Vryxil](https://github.com/Vryxil).

Los fondos animados son obra de [waywallen](https://github.com/waywallen/waywallen), con sus complementos de imagen, vídeo y glTF (licencia MIT), y de [Open Wallpaper Engine](https://github.com/waywallen/open-wallpaper-engine), el complemento que entiende las escenas y páginas de Wallpaper Engine (GPL 2). Los dos son de [hypengw](https://github.com/hypengw). NOCTRA no los incluye: los descarga de sus páginas si activas la función.

Los datos del clima son de [Open-Meteo](https://open-meteo.com/) (CC BY 4.0).

## Licencia

Copyright 2026 Vryxil. NOCTRA es software libre con [licencia GPL 3](LICENSE): puedes usarla, cambiarla y compartirla con esas mismas condiciones. Los iconos, sonidos y fondos son originales y van con la misma licencia.

