**Español** · [English](DESIGN.en.md)

# Penumbra

La idea que ordena NOCTRA: **una sola luz y lo que no alcanza**. El fondo de pantalla pone el color, una luz ambiental lo recorre y las superficies existen solo donde hay algo que leer o tocar. Con las animaciones apagadas debe reconocerse igual: por la luz lateral, los títulos grandes y el vacío.

## Composición

- Un protagonista por pantalla (la hora, el título de la canción, el nombre del fondo) y todo lo demás más pequeño y más callado.
- Asimetría: el peso a un lado, el aire al otro. El vacío no se rellena.
- Cada módulo tiene su esquema y no lo presta:

| Módulo | Esquema |
|---|---|
| Panel | Hora y astro; tarjetas de alturas distintas apoyadas abajo |
| Reproductor | Portada en perspectiva frente al título; la escena toma el color del disco |
| Galería | El fondo ocupa la pantalla; carrete con profundidad al pie |
| Ajustes | Índice de palabras, página de lectura y panel de contexto |
| Avisos | Un resumen escrito a la izquierda, pilas por aplicación a la derecha |
| Portapapeles | Lista y vista previa del elemento elegido |
| Rendimiento | Una cifra y su línea del último minuto; las secciones entran por el lado hacia el que te mueves |
| Energía | Una elección entre pocas, explicada |
| Archivos | Ventana flotante: lugares, contenido, vista previa |
| Compartir | Lo que hay, a la vista: cada pantalla y cada ventana con su imagen, y una sola elección |
| Permiso | Quién lo pide y para qué, un campo y dos salidas; nada más en la pantalla |

## Superficies y profundidad

- Tres planos: fondo desenfocado, panel de cristal, elemento activo. No se apila cristal sobre cristal.
- Esquinas continuas y suaves. El canto solo se ilumina por el lado de la luz.
- Sombras largas y blandas. Nada de biseles, relieves ni objetos físicos imitados.
- 3D real solo donde informa o es el protagonista: portada, carrete.

## Letra e iconos

- Mona Sans. Siete tamaños: 13, 15, 18, 26, 44, 76 y 236, escalados con la pantalla. La jerarquía sale del tamaño y del tono, no de mayúsculas ni de cajas.
- Las frases se escriben como se dirían: «Cuatro son urgentes», no «URGENTES: 4».
- Un trazo para todos los iconos. Un icono va solo únicamente si su significado es universal; si no, lleva palabra.

## Color

- Todo sale del fondo. La paleta se calcula en OKLCH y se corrige hasta cumplir contraste; los textos se comprueban sobre cada superficie.
- El acento señala lo activo y poco más. La acción principal es clara, casi blanca.
- Rojo, ámbar y verde se reservan para estados y siempre van con texto.
- Ningún componente escribe un color a mano: usa un token de `shell/design/Theme.qml`.
- Todo texto visible pasa por `Lang.t("…")`: se escribe en español y su inglés va en `shell/i18n/en.json`.

## Movimiento

- Lo que entra llega desde el fondo y frena; lo que sale se va antes. 170 ms para responder, 280 para abrir, 520 para cambiar de escena.
- Sin rebotes. Las capas se escalonan 32 ms.
- Nada se mueve si no se ve: sin módulo abierto, la shell no dibuja.

## Antes de dar algo por bueno

¿Parece un aparato, un ecualizador, una cabina o una película antigua? ¿Hay algo que brilla sin motivo? ¿Se ha llenado un hueco solo por estar vacío? ¿Podría ser la pantalla de otro módulo con otro texto? Si alguna respuesta es sí, se rehace.
