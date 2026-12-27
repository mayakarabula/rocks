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

## Rendering notes

- Compatibility renderer, nearest-filtered low-res textures, slight 3D downscale.
- Distance fog fades to VOID.
- A cheap fullscreen grade adds light colour banding and scanline hints. A 4×4 Bayer dither runs before the quantize so lamp falloff does not form hard concentric rings.
- UI is chunky black panels with orange bevels, hazard-stripe headers, and bundled JetBrains Mono (`assets/fonts/`).
