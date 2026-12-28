# Art direction

Rocks uses a PS2-era cassette-futurism look: chunky retro-industrial hardware, worn concrete and gunmetal, and a strict four-family palette. The source of truth in code is `scripts/palette.gd`.

## Palette

| Token | Hex | Role |
| --- | --- | --- |
| WHITE | `#F3EEE4` | UI highlights, lamp cores, crystal cores |
| BONE | `#E8DCC4` | Miner suits, Tool Store hull, panel faces |
| ORANGE | `#E36B12` | Hazard stripes, UI accents, crystal/ore glow |
| ORANGE_DIM | `#A34A0C` | Worn orange, deep hazard shadow |
| AMBER | `#C9842A` | Ore metal, warm work lights |
| CONCRETE | `#8D8982` | Loose rock, dusty floors |
| GRAY | `#6A6E72` | Hard rock, cave floors, roof faces, secondary machinery |
| GUNMETAL | `#3E4448` | Cave roof grit, machine frames, Tool Store trim |
| SLATE | `#24282C` | Deep rock, recessed panels |
| BLACK | `#0A0A0B` | UI chrome, visors, deep shadow |
| VOID | `#050506` | Fog, background, cave dark |

Do not introduce cyan, green, teal, or toy-plastic colours. Crystals glow orange/white. Ore reads as amber metal in gray rock.

## Readability

Keep the playable cave bright enough to separate surfaces at a glance:

- Wall faces: CONCRETE / BONE
- Floors: GUNMETAL / SLATE
- Roof and distant void: SLATE / BLACK / VOID
- Fog uses depth fade and starts beyond the nearby chambers

Hazard orange/black diagonal stripes mark the Tool Store trim, HUD panel edges, queued digs, and selected miners.

## Miners

Miners stay small against the cave. The silhouette is a bulky cassette-futurism worker, not a toy figure:

- Grounded proportions, about 1:6 to 1:7 head-to-body, with a wide bottom-heavy coverall, thick cylindrical legs, and heavy boots.
- Big readable shapes: rounded parka torso, a boxy backpack high on the shoulders, and a full-coverage helmet. No visible neck and no face.
- One mining drill in the right hand. Carry pose holds a helmet-sized crystal or ore chunk in front of the chest. The crystal is strongly emissive and carries a small glow light so it reads at gameplay zoom and on a phone.
- Matte flat colours, no specular and no outlines. Suit blocking is desaturated hazard orange, bone, and worn orange-dim so the three miners read apart. Pants, boots, backpack, and gloves stay gunmetal, slate, or black. A small hazard-stripe band is enough.
- Helmets read as gear, not gray balls: a dark visor band with a painted highlight strip, a chunky glowing headlamp housing, an orange indicator, and a hazard-stripe or orange accent.
- One warm `SpotLight3D` headlamp per miner lights the floor and walls ahead. A faint additive cone mesh with dithered falloff shows where the miner is looking. Shadows stay off for mobile and web.
- Procedural smoothed meshes in `scripts/miner_rig.gd`, roughly 500–1500 triangles.
- Animation is hand-keyed and sampled at 10 fps: idle, walk, dig, and carry. Readability over realism.

## Rendering notes

- Compatibility renderer, nearest-filtered low-res textures.
- The 3D view renders at a low internal height (`PS2_INTERNAL_HEIGHT`, default 270, so 1280×720 becomes 480×270) and upscales with `SCALING_3D_MODE_NEAREST`. Aspect is preserved on portrait phones. HUD and text stay at full window resolution. Override the height at launch with `--ps2-height 360` (or similar) when checking readability.
- Distance fog fades to VOID.
- A cheap grade adds light colour banding and scanline hints on the 3D view. A 4×4 Bayer dither runs before the quantize so lamp falloff does not form hard concentric rings. The dither grid follows the low-res 3D pixels.
- UI is chunky black panels with orange bevels, hazard-stripe headers, and bundled JetBrains Mono (`assets/fonts/`).
