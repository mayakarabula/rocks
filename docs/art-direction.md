# Art direction

Rocks uses a PS2-era cassette-futurism look: chunky retro-industrial hardware, worn concrete and gunmetal, and a strict four-family palette. The source of truth in code is `scripts/palette.gd`.

## Palette

| Token | Hex | Role |
| --- | --- | --- |
| WHITE | `#F3EEE4` | UI highlights, lamp cores, crystal highlights |
| BONE | `#E8DCC4` | Miner suits, panel faces, worn Tool Store paint |
| ORANGE | `#E36B12` | Hazard stripes, UI accents, ore glow |
| ORANGE_DIM | `#A34A0C` | Worn orange, deep hazard shadow |
| AMBER | `#C9842A` | Ore metal, warm work lights |
| GREEN | `#3F9A4C` | Crystal facets, crystal glow |
| GREEN_DIM | `#246B32` | Deep crystal shadow |
| CONCRETE | `#8D8982` | Loose rock, dusty floors |
| GRAY | `#6A6E72` | Hard rock, cave floors, roof faces, secondary machinery |
| GUNMETAL | `#3E4448` | Cave roof grit, machine frames, Tool Store trim |
| SLATE | `#24282C` | Deep rock, recessed panels |
| BLACK | `#0A0A0B` | UI chrome, visors, deep shadow |
| VOID | `#050506` | Fog, background, cave dark |

Do not introduce cyan, teal, or toy-plastic colours. Green is reserved for crystals. Crystals glow green, with pale facet highlights. Ore reads as amber metal in gray rock.

## Readability

Keep the playable cave bright enough to separate surfaces at a glance:

- Wall faces: CONCRETE / BONE
- Floors: GUNMETAL / SLATE
- Roof and distant void: SLATE / BLACK / VOID
- Fog uses depth fade and starts beyond the nearby chambers

Hazard orange/black stripes mark the Tool Store trim, HUD panel edges, and selected miners. On the store the stripes are worn and broken into short plates. A queued or ordered dig is an orange outline that follows the exposed faces of that wall.

## Miners

Miners stay small against the cave. They are humanoid robots built to a human crew's proportions and wearing its gear, not toys:

- About six heads tall, with sloping shoulders, a narrow waist, and jointed elbows and knees. Limbs and plating are lofted cross-sections that taper, not stacked primitives.
- Worn painted plates (chest, shoulders, forearms, thighs, shins) over a dark frame. Hinge pins, pistons, and a ribbed waist show in the gaps, so joints read at gameplay zoom.
- Head: cast skull with a dark optics bay, two mismatched orange lenses, and a jaw grille, under a scuffed hard hat with a painted ridge, headlamp, and rear blinker.
- Human kit on top: harness, leather tool belt and pouches, and a tall pack with a power cell and coolant bottle.
- Miners must stand out from the cave at default zoom. Every humanoid wears the same lightened AMBER plates, helmet, and pack, because helmet and pack are most of what the camera sees. Frame, feet, and hands stay gunmetal or gray.
- Each robot carries its name above it in the HUD face, bone white, and orange while that robot is selected. Idle robots gather in front of the Tool Store and keep a flock distance, so bodies and names stay separate.
- A key light on its own render layer (`MinerRig.KEY_LIGHT_LAYER`) lights miners only. Miner grime is less than half of what clutter gets.
- Grit comes from two cheap layers: grime baked into vertex colours, heavier towards the shins, and one shared texture of soot, rust blooms, and scratches. Matte, no specular, no outlines.
- Boots and hands are placed with two-bone IK. Boots stay planted at walking speed, and both hands hold the drill or the carried crystal. If `Miner._speed` changes, retune `STRIDE` and `STANCE` in `scripts/miner_rig.gd`.
- Carried crystals are helmet-sized clusters with bright facets and a small glow light. The drill hangs on the pack while hauling.
- One warm `SpotLight3D` headlamp per miner aims below the horizon to light the floor and walls ahead, with a faint dithered cone. Shadows stay off for mobile and web.
- About 1,700 triangles per miner. Animation is sampled at 12 fps: idle, walk, dig, and carry.

## Hauler

The hauler is a small wheeled box, not a second humanoid. It stays readable beside the miners and the cave:

- Two stacked cases: a cream lower shell with round headlights and vent slots, and a gray upper shell with an orange charge panel, a dark hatch, and a short control stick.
- Four gunmetal wheels with cream hubs, on a dark chassis with short springs. The body rides a little above the floor.
- Headlights light the floor ahead, weaker than a miner headlamp. A collected lump rides on the hatch.
- It uses the same worn material and miner key light as the crew, and the same orange selection ring.
- The hauler only collects ore and crystals. It does not dig or build.

## Drone

The drone is a small quadcopter, smaller than the hauler. It stays readable as a flying collector:

- A cream body with a gray lid, an orange charge panel, and a short nose lamp. Four gunmetal arms carry spinning rotors.
- It hovers above the floor. A claw under the belly holds a collected lump. The orange selection ring stays on the floor below it.
- It uses the same worn material and miner key light as the crew.
- The drone only collects ore and crystals. It flies over open floor and cannot pass through walls. It does not dig or build.

## Quad

The quad is a four-wheel car, a little longer than the hauler, with room for a miner to sit and drive:

- A cream body over a gunmetal chassis, four larger wheels, a short handlebar, and a dark seat.
- A small hauler bed at the back holds one collected lump. Headlights and an orange charge panel match the other machines.
- A mounted miner sits on the seat. The orange selection ring stays on the floor around the car.
- The quad stays parked until a miner mounts it. It does not dig or build.

## Cave

- Walls are cut rock: a steep lower face, a ledge, then an upper face up to the dark roof. Each facet has its own shade, with soot at the foot. Rock behind the crest always uses the roof material, so only the face says what the wall is made of.
- Each wall type has its own cracks and tones. Ore shows amber veins, crystal walls show glowing green cracks, and unstable rock is orange and pulses before it falls.
- Rock and floor are cool, dark gray, so warm colours belong to miners, ore, and hazards. Crystal green is the one cool accent. Props are grimy and dull for the same reason.
- While a wall is drilled it darkens steadily toward charcoal, the way Rock Raiders showed dig progress. The outline stays on until the wall breaks.
- Only walls that touch reachable floor can be queued or ordered. Buried or sealed walls stay unmarked.
- Floors stay darker and quieter than the walls and miners: packed dust and gravel, sooty at the edges. Steel deck plates surround the Tool Store, darkened and sooted so the pad sits in the cave floor.
- The Tool Store is a worn concrete-and-gunmetal shelter: panel seams, a sooty plinth, a recessed door, and hazard stripes dulled toward ORANGE_DIM. It uses the same grit material as the cave clutter.
- Built paths use the same steel-plate language as the Tool Store deck: seams, corner bolts, and tread bars. A worn orange line runs across each plate. Built light pods match the tripod work lights. A marked site shows the same shape unfinished and rises as a miner constructs it.
- The production bay is a dark open works, distinct from the cream Tool Store: no front wall, side pylons, a rolled-up door, a crane that reaches out of the mouth, a tall stack, and a side tank. A finished bay shows an orange ring while it is selected.
- Clutter tells the mining story: crates, drums, cable spools, gas bottles, a terminal, ore carts on rails, hand tools, hoses, spent bits, oil, and loose stone. Steel props and a cable run line the walls that face the default camera. A room gets its tripod work light only after the crew opens that cave.
- Clutter is decoration only. Large pieces sit in corners, small ones at tile edges, and nothing but rails and a cart marks the haulage line. Placement is seeded by tile, so a level always looks the same.
- `scripts/cave_terrain.gd` and `scripts/cave_clutter.gd` mesh the cave in 4×4-tile chunks. Digging rebuilds at most one terrain chunk and one clutter chunk per frame.

## Rendering notes

- Compatibility renderer, nearest-filtered low-res textures.
- The 3D view renders at `PS2_INTERNAL_HEIGHT`, default 720, and upscales with `SCALING_3D_MODE_NEAREST` only when the window is taller than that. A 1280×720 window shows the cave at full resolution, so robot names and wall detail stay readable when the view is stretched to a laptop screen. Aspect is preserved on portrait phones. HUD and text stay at full window resolution. Override the height at launch with `--ps2-height 540` (or similar).
- Distance fog fades to VOID.
- A cheap grade adds light colour banding and scanline hints on the 3D view. A 4×4 Bayer dither runs before the quantize so lamp falloff does not form hard concentric rings. The dither grid follows the low-res 3D pixels.
- UI is chunky black panels with orange bevels, hazard-stripe headers, and bundled JetBrains Mono (`assets/fonts/`).
