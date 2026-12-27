[Español](DESIGN.md) · **English**

# Penumbra

The idea that gives NOCTRA its order: **a single light, and what it does not reach**. The wallpaper sets the color, an ambient light travels across it, and surfaces exist only where there is something to read or touch. With animations off it should be just as recognisable: by the side light, the large titles and the emptiness.

## Composition

- One protagonist per screen (the time, the song title, the wallpaper's name), and everything else smaller and quieter.
- Asymmetry: weight on one side, air on the other. Empty space is not filled.
- Each module has its own layout and does not lend it:

| Module | Layout |
|---|---|
| Dashboard | Time and celestial body; cards of different heights resting at the bottom |
| Player | Cover in perspective facing the title; the scene takes the color of the record |
| Gallery | The wallpaper fills the screen; a reel with depth at the foot |
| Settings | An index of words, a reading page and a context panel |
| Notifications | A written summary on the left, stacks by application on the right |
| Clipboard | A list and a preview of the chosen item |
| Performance | One figure and its line over the last minute; sections enter from the side you are moving towards |
| Power | One choice among a few, explained |
| Files | A floating window: places, contents, preview |
| Sharing | What there is, in plain sight: every screen and window with its picture, and a single choice |
| Permission | Who asks and what for, one field and two ways out; nothing else on the screen |

## Surfaces and depth

- Three planes: blurred background, glass panel, active element. Glass is never stacked on glass.
- Continuous, soft corners. The edge lights up only on the side facing the light.
- Long, soft shadows. No bevels, reliefs or imitated physical objects.
- Real 3D only where it informs or is the protagonist: cover, reel.

## Type and icons

- Mona Sans. Seven sizes: 13, 15, 18, 26, 44, 76 and 236, scaled with the screen. Hierarchy comes from size and tone, not from capitals or boxes.
- Sentences are written the way you would say them: "Four are urgent", not "URGENT: 4".
- One stroke for every icon. An icon stands alone only if its meaning is universal; otherwise it carries a word.

## Color

- Everything comes from the wallpaper. The palette is computed in OKLCH and corrected until it meets contrast; text is checked against each surface.
- The accent marks what is active and little else. The main action is light, almost white.
- Red, amber and green are reserved for states and always come with text.
- No component writes a color by hand: it uses a token from `shell/design/Theme.qml`.
- Every visible text goes through `Lang.t("…")`: it is written in Spanish and its English goes in `shell/i18n/en.json`.

## Motion

- What enters arrives from the back and slows down; what leaves goes sooner. 170 ms to respond, 280 to open, 520 to change scene.
- No bouncing. Layers are staggered by 32 ms.
- Nothing moves if it cannot be seen: with no module open, the shell does not draw.

## Before calling something good

Does it look like a device, an equaliser, a cockpit or an old film? Is anything glowing for no reason? Has a gap been filled just because it was empty? Could it be another module's screen with different text? If any answer is yes, it gets redone.
