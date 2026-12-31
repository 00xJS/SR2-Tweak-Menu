# Saints Row '22 HUD assets

`hud_polish.bin` adds the user's supplied artwork to otherwise transparent
cells of the native HUD sheets. No original icon or recruited homie head is
replaced. `patch.lua` registers three images and applies this patch after the
existing `hud_images.bin` head patch.

- `srt_slate_digits`: Slate Bold digits 0-9, white with a baked black drop
  shadow. Source: `D:\Graphic Design\Fonts\SlateBold.TTF`.
- `srt_brush_left/right`: halves of overlapping samples 0 and 11 from the supplied
  `D:\Graphic Design\GFX Packs\Brushes\paint brush strokes.abr`.
  The renderer tints and offsets two copies in dark and lighter purple.
- Font: hud_sheet_10, x384/y448, 128x64 (ten padded 24x32 cells).
- Brush: hud_sheet_08 x320/y384 and hud_sheet_10 x448/y384, each 64x64.

Rebuild with `stage/tools/build_hud_polish.py`, Python/Pillow, the source
font/brush, the original game packs and the project's `extract_heads.py`
decoder. Pass an explicit output mod directory to build a staging copy.
The output uses the existing SRT2 block-patch format and Xbox tiled DXT3.
The TTF and ABR are not bundled in the playable release.

The original implementation module names and toggle id (`tribal_hud`) are
retained internally; the visible feature name is Saints Row '22 HUD.

In 1.9.15, actual brush alpha supplies every purple pixel. There is no solid
underpaint. Overlapping ABR strokes cover most of the ammo area while retaining
bristle gaps and rough outside edges. Lighter paint is offset behind dark
paint. `hud_font.lua` records each digit's white-ink bounds for optical
centring and spacing, independently of its transparent cell/drop shadow.
Native `radial_circle`, `radial_circle_glow` and
`radial_bar_empty/fill` supply the original weapon wheel art.

The wheel uses rigid XYZ rotation and perspective division for slot centres.
Each native circular sprite faces the camera and receives one uniform depth
scale (billboard rendering). This adds perspective motion without shearing
the artwork; it does not introduce replacement mesh/model assets. Slots
are sorted from back to front. Native quarter-arc textures are angularly
clipped using bitmap-relative UV corners supported by `gameui.lua`.

The HUD uses the same uniform sprite scaling around perspective-transformed
centres, driven by changes in final camera forward direction (+104..112 of
G.CAMERA). It never reads/consumes mouse-look input. Large camera cuts reset
the target; motion eases back to rest. Health glow listens to original sound
submissions through the existing feature hook; synthetic echo requests are
excluded. Wheel selection ticks use SYS_RADIAL_SELECT with duplicate protection.
