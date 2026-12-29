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

Miners stay small against the cave. They read as tired people in heavy gear, not toys or robots:

- Human proportions, about six heads tall, with sloping shoulders, a belted waist, and jointed elbows and knees. Limbs and clothing are lofted cross-sections that taper, not stacked primitives.
- Layered workwear: jacket with a loose hem, harness, belt pouches, scarf, gauntlets, knee pads, heavy boots, and a tall pack with a lid, bedroll, and air bottle.
- Head: scuffed hard hat with a painted ridge, headlamp in front and an orange blinker behind, dark goggles with a glare strip, and a scarf over mouth and jaw. Only a sooty strip of nose and cheek shows.
- Suits are muted rust, dirty bone, and ochre, so the three miners read apart. Pants, boots, pack, and gloves stay gunmetal, slate, or dark leather. Accents are small: helmet ridge, sternum strap, drill housing, hazard patch.
- Grit comes from two cheap layers: grime baked into vertex colours, heavier towards hems and shins, and one shared soot texture. Matte, no specular, no outlines.
- Boots and hands are placed with two-bone IK. Boots stay planted at walking speed, and both hands hold the drill or the carried crystal. If `Miner._speed` changes, retune `STRIDE` and `STANCE` in `scripts/miner_rig.gd`.
- Carried crystals are helmet-sized clusters with bright facets and a small glow light. The drill hangs on the pack while hauling.
- One warm `SpotLight3D` headlamp per miner aims below the horizon to light the floor and walls ahead, with a faint dithered cone. Shadows stay off for mobile and web.
- About 1,500 triangles per miner. Animation is sampled at 12 fps: idle, walk, dig, and carry.

## Rendering notes

- Compatibility renderer, nearest-filtered low-res textures.
- The 3D view renders at a low internal height (`PS2_INTERNAL_HEIGHT`, default 270, so 1280×720 becomes 480×270) and upscales with `SCALING_3D_MODE_NEAREST`. Aspect is preserved on portrait phones. HUD and text stay at full window resolution. Override the height at launch with `--ps2-height 360` (or similar) when checking readability.
- Distance fog fades to VOID.
- A cheap grade adds light colour banding and scanline hints on the 3D view. A 4×4 Bayer dither runs before the quantize so lamp falloff does not form hard concentric rings. The dither grid follows the low-res 3D pixels.
- UI is chunky black panels with orange bevels, hazard-stripe headers, and bundled JetBrains Mono (`assets/fonts/`).
