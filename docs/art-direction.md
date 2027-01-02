# Art direction

Rocks uses a PS2-era cassette-futurism look: chunky retro-industrial hardware, worn concrete and gunmetal, and a strict palette. The source of truth in code is `scripts/palette.gd`.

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
| WATER_DEEP | `#1E5A9A` | Deep cave water |
| WATER | `#2F7FD4` | Cave water body |
| WATER_LIGHT | `#7EB6EA` | Water ripples and pale shore |
| CONCRETE | `#8D8982` | Loose rock, dusty floors |
| GRAY | `#6A6E72` | Hard rock, cave floors, roof faces, secondary machinery |
| GUNMETAL | `#3E4448` | Cave roof grit, machine frames, Tool Store trim |
| SLATE | `#24282C` | Deep rock, recessed panels |
| BLACK | `#0A0A0B` | UI chrome, visors, deep shadow |
| VOID | `#050506` | Fog, background, cave dark |

Do not introduce cyan, teal, or toy-plastic colours. Green is reserved for crystals. Blue is reserved for cave water. Crystals glow green, with pale facet highlights. Ore reads as amber metal in gray rock.

## Readability

Keep the playable cave bright enough to separate surfaces at a glance:

- Wall faces: CONCRETE / BONE
- Floors: GUNMETAL / SLATE
- Roof and distant void: SLATE / BLACK / VOID
- Fog uses depth fade and starts beyond the nearby chambers
- Unexplored caves stay dim, darker than the lit rooms and still readable as rock, until the crew opens them

Hazard orange/black stripes mark the Tool Store trim, HUD panel edges, and selected miners. On the store the stripes are worn and broken into short plates. A queued or ordered dig is an orange outline that follows the exposed faces of that wall.

## Miners

Miners stay small against the cave. They are humanoid robots built to a human crew's proportions and wearing its gear, not toys:

- About six heads tall, with sloping shoulders, a narrow waist, and jointed elbows and knees. Limbs and plating are lofted cross-sections that taper, not stacked primitives.
- Worn painted plates (chest, shoulders, forearms, thighs, shins) over a dark frame. Hinge pins, pistons, and a ribbed waist show in the gaps, so joints read at gameplay zoom.
- Head: cast skull with a dark optics bay, two mismatched orange lenses, and a jaw grille, under a scuffed hard hat with a painted ridge, headlamp, and rear blinker.
- Human kit on top: harness, leather tool belt and pouches, and a tall pack with a power cell and coolant bottle.
- Miners must stand out from the cave at default zoom. Every humanoid wears the same lightened AMBER plates, helmet, and pack, because helmet and pack are most of what the camera sees. Frame, feet, and hands stay gunmetal or gray.
- Each robot carries its name above it in the HUD face, bone white, and orange while that robot is selected. Idle robots stay where they finished and keep a flock distance, so bodies and names stay separate. They stand clear of the Tool Store and finished buildings.
- A key light on its own render layer (`MinerRig.KEY_LIGHT_LAYER`) lights miners only. Miner grime is less than half of what clutter gets.
- Grit comes from two cheap layers: grime baked into vertex colours, heavier towards the shins, and one shared texture of soot, rust blooms, and scratches. Matte, no specular, no outlines.
- Boots and hands are placed with two-bone IK. Boots stay planted at walking speed, and both hands hold the drill or the carried crystal. If `Miner._speed` changes, retune `STRIDE` and `STANCE` in `scripts/miner_rig.gd`.
- Carried crystals are helmet-sized clusters with bright facets and a small glow light. The drill hangs on the pack while hauling.
- One warm `SpotLight3D` headlamp per miner aims below the horizon to light the floor and walls ahead, with a faint dithered cone. Shadows stay off for mobile and web.
- About 1,700 triangles per miner. Animation is sampled at 12 fps: idle, walk, dig, carry, and ride.

## Vehicles

The hauler, drone, quad, and hover are one product line, built from the shared kit in `scripts/vehicle_rig.gd`:

- Chamfered cream cases over a gunmetal frame, with dark recessed panels. Chamfers are a shade paler, so edges read at a distance.
- Cassette-era hardware: tape reels that turn, amber CRT screens with a stepped trace, key caps, vents, and stencilled unit codes.
- Orange, amber, and dark orange racing stripes, hazard plates, and orange bumpers. Orange beacons blink. Everything stays in the palette, and green belongs to crystals.
- The paint is cleaner than miner plating, with smudges and scratches, so machines stand out from the crew and the rock.
- Detail sits on top surfaces, because the camera looks down. Reels, screens, and wheels move faster while a machine is working.
- Lamps are the only real lights. Screens and beacons are emissive, to stay cheap on mobile and web. A vehicle is about 1,800 to 4,300 triangles.
- They share the miner key light and the orange selection ring.

### Hauler

A six-wheeled tape-deck truck, stencilled HL-6:

- A raked cab with a dark visor and a scanning orange eye, a CRT on each side, and two large reels on the roof.
- Twin stacks, a whip aerial, and a beacon behind the cab.
- An open, ribbed hopper with a hazard tailgate holds the collected lump.
- The hauler only collects ore and crystals. It does not dig or build.

### Drone

A flying camcorder, stencilled D-2, smaller than the hauler:

- A tape body with a stepped zoom lens and a lit iris, a viewfinder, two reels in the lid window, and raked tail fins.
- Four ducted fans with cream shrouds. The drone tips forward as it flies.
- It hovers above the floor. A three-finger claw under the belly holds a collected lump. The selection ring stays on the floor below it.
- The drone only collects ore and crystals. It flies over open floor and cannot pass through walls. It does not dig or build.

### Quad

A wedge-nosed buggy, stencilled Q4, a little longer than the hauler:

- A raked hood with offset stripes, a bull bar, cream fenders on orange springs, and four knobbly tyres.
- An orange tank, a ribbed seat, and handlebars with a small dash CRT that faces the driver.
- A roll bar and a hauler bed at the back, with a hazard tailgate and a pennant. The bed holds one collected lump.
- A mounted miner sits astride the seat, boots on the running boards and both hands on the grips.
- The quad stays parked until a miner mounts it. A mounted quad collects ore and crystals on its own. It cannot cross water. It does not dig or build.

### Hover

A flying sled, stencilled HV-1, a little wider than the quad:

- A cream hull over a gunmetal skirt, four ducted fans, and orange nose plates.
- A ribbed seat, handlebars, a small dash CRT, and two reels behind the driver.
- A short rear bed with a hazard tailgate holds one collected lump. The selection ring stays on the floor below.
- A mounted miner sits astride the seat, boots on the pegs and both hands on the grips.
- The hover stays parked until a miner mounts it. A mounted hover flies over floor and water and collects ore and crystals on its own. It does not dig or build.

## Cave

- Walls are cut rock: a steep lower face, a ledge, then an upper face up to the dark roof. Each facet has its own shade, with soot at the foot. Rock behind the crest always uses the roof material, so only the face says what the wall is made of.
- Each wall type has its own cracks and tones. Ore shows amber veins, crystal walls show glowing green cracks, and unstable rock is orange and pulses before it falls.
- Rock and floor are cool, dark gray, so warm colours belong to miners, ore, and hazards. Crystal green is the one cool accent. Props are grimy and dull for the same reason.
- While a wall is drilled it darkens steadily toward charcoal, the way Rock Raiders showed dig progress. The outline stays on until the wall breaks.
- Only walls that touch reachable floor can be queued or ordered. Buried or sealed walls stay unmarked.
- Floors stay darker and quieter than the walls and miners: packed dust and gravel, sooty at the edges. Steel deck plates surround the Tool Store, darkened and sooted so the pad sits in the cave floor.
- Water is a blue pool, a little below the floor, with lighter ripple highlights and a pale shore rim. It reads as blue at gameplay zoom and stays distinct from crystal green.
- The Tool Store is a worn concrete-and-gunmetal shelter: panel seams, a sooty plinth, a recessed door, and hazard stripes dulled toward ORANGE_DIM. It uses the same grit material as the cave clutter.
- Built paths use the same steel-plate language as the Tool Store deck: seams, corner bolts, and tread bars. A worn orange line runs across each plate. Built light pods match the tripod work lights. A marked site shows the same shape unfinished and rises as a miner constructs it.
- The production bay is a dark open works, distinct from the cream Tool Store: no front wall, side pylons, a rolled-up door, a crane that reaches out of the mouth, a tall stack, and a side tank. A finished bay shows an orange ring while it is selected.
- Clutter tells the mining story in explored caves: crates, drums, cable spools, gas bottles, toolboxes, hoses, spent drill bits, oil, and loose stone. Steel props and a cable run line the walls that face the default camera. Computers, pickaxes, rails, and ore carts stay off the cave floor. A sealed cave stays bare and dark until the crew opens it, then it lights up and gets its tripod work light.
- Clutter is decoration only. Large pieces sit in corners, small ones at tile edges. Placement is seeded by tile, so a level always looks the same.
- `scripts/cave_terrain.gd` and `scripts/cave_clutter.gd` mesh the cave in 4×4-tile chunks. Digging rebuilds at most one terrain chunk and one clutter chunk per frame, then relights the cave so a newly opened room comes out of the dark.

## Rendering notes

- Compatibility renderer, nearest-filtered low-res textures.
- The 3D view renders at `PS2_INTERNAL_HEIGHT`, default 720, and upscales with `SCALING_3D_MODE_NEAREST` only when the window is taller than that. A 1280×720 window shows the cave at full resolution, so robot names and wall detail stay readable when the view is stretched to a laptop screen. Aspect is preserved on portrait phones. HUD and text stay at full window resolution. Override the height at launch with `--ps2-height 540` (or similar).
- Distance fog fades to VOID.
- A cheap grade adds light colour banding and scanline hints on the 3D view. A 4×4 Bayer dither runs before the quantize so lamp falloff does not form hard concentric rings. The dither grid follows the low-res 3D pixels.
- UI is chunky black panels with orange bevels, hazard-stripe headers, and bundled JetBrains Mono (`assets/fonts/`).
