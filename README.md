# Rocks

Working title for a modern spiritual successor to the 1999 cave-digging RTS Rock Raiders. Concept name: **Planet U, Deeper**.

This repository is the first playable vertical slice: a generated cave with rooms, a river, ore, and crystals, three miners, one wheeled hauler, one flying drone, one quad car, one flying hover, a Tool Store, dig / collect jobs, and a crystal quota. Water pools sit in the cave. Miners and ground vehicles cannot cross water. Only flying units can. The look is PS2-era cassette futurism: worn concrete, gunmetal, bone-white suits, and hazard orange, locked to the palette in `docs/art-direction.md`. Wall faces read as concrete, floors as darker gunmetal, and the roof as near-black. HUD panels use chunky bevels, hazard-stripe headers, and bundled JetBrains Mono. On a narrow phone screen the top bar wraps to compact counters, and job priority stays behind a **JOBS** toggle so the cave remains visible. Cave walls use the same grid structure as classic cave-digging RTS maps: full-height rock from floor to a shared roof, with corner slopes carved by neighbouring tiles.

The slice runs in the Godot editor and as a **single-threaded Web export** (Compatibility / WebGL 2), including phones.

## Open and run in Godot

1. Install [Godot 4.8 stable](https://godotengine.org/download) (standard build, not .NET).
2. Import this folder (`project.godot`).
3. Press Play.

The project uses the **GL Compatibility** renderer so the same scenes work on desktop, web, and mobile browsers.

Headless check:

```bash
godot --headless --path . --import
godot --headless --path . -- --smoke
godot --path . -- --ps2-height 720
godot --path . -- --seed 17
godot --headless --path . -- --gendump --seed 17
godot --path . -- --hand
```

## Play in the browser

After a web export, serve `build/web` over HTTP (opening `index.html` as a file will not work):

```bash
./tools/export_web.sh
python3 -m http.server 8080 --directory build/web
```

Then open `http://localhost:8080`.

The Web preset is **single-threaded** (`variant/thread_support=false`), so it does not need SharedArrayBuffer or COOP/COEP headers and can be hosted on ordinary static hosts.

### GitHub Pages

The workflow in `.github/workflows/web.yml` exports the web build, runs the smoke test, and deploys `main` to GitHub Pages.

One-time repo setup:

1. GitHub → **Settings → Pages**.
2. Source: **GitHub Actions**.
3. Merge to `main` (or run the workflow manually).

The playable URL is `https://<owner>.github.io/rocks/` once Pages is enabled. Pull requests still upload a `rocks-web` artifact you can download and serve locally.

## Controls

### Desktop

| Action | Input |
| --- | --- |
| Pan | WASD, arrow keys, middle-mouse drag, or screen-edge scroll |
| Rotate | Q / E |
| Zoom | Mouse wheel |
| Select miner, hauler, drone, quad, or hover | Left-click |
| Box select | Left-drag |
| Add/remove from selection | Shift + click |
| Move | Right-click floor |
| Collect | Right-click ore or a crystal |
| Dig | Right-click a diggable wall |
| Queue a dig | Right-click a wall with nobody selected |
| Build | **LIGHT**, **PATH**, or **WORKS**, then click open floor. Right-click cancels |
| Cost | A light pod costs 3 ore. A path costs 1 ore. A production bay costs 8 ore. Ore is spent when the site is marked |
| Production | Click a finished bay, then **MINER** (4 ore), **HAULER** (6 ore), **DRONE** (5 ore), **QUAD** (7 ore), or **HOVER** (8 ore). The new unit leaves the bay |
| Construction | A miner walks to the site and builds it. Unfinished paths do not speed movement |
| Light pods | Must stand within 3 tiles of the Tool Store, a finished light pod, or a finished production bay |
| Paths | Steel deck plates with an orange line across. Miners walk about 30% faster on a finished path |
| Production bay | A dark open works. It costs 8 ore, stays off the Tool Store deck, and makes miners, haulers, drones, quads, and hovers one at a time |
| Hauler | The six-wheeled truck collects ore and crystals and carries them to the Tool Store. It does not dig or build |
| Drone | The small quadcopter flies above open floor and water, collects ore and crystals, and carries them to the Tool Store. Walls still block it. It does not dig or build |
| Quad | A four-wheel car with a small rear hauler bed. Select a miner and right-click the quad to mount. The driven quad moves faster, collects nearby ore and crystals on its own, and carries them to the Tool Store. Right-click the driven quad to dismount. An empty quad stays parked. It cannot cross water. It does not dig or build |
| Hover | A flying sled a miner can mount. Select a miner and right-click the hover to mount. The driven hover flies over floor and water, collects nearby ore and crystals on its own, and carries them to the Tool Store. Right-click the driven hover to dismount. An empty hover stays parked. It does not dig or build |
| Water | Blue pools in the cave floor. Miners, the hauler, and the quad cannot stand on or cross water. The drone and a mounted hover can |
| Names | Each robot shows its name above it. Humanoid miners all wear the same light amber gear |
| Standing | Idle robots stay where they finished and keep a flock distance from each other. They walk back to the Tool Store only while carrying ore or a crystal. Robots stay out of the Tool Store and finished buildings |

### Touch / phone

| Action | Input |
| --- | --- |
| Pan | One-finger drag |
| Zoom | Pinch |
| Rotate | Two-finger twist, or **Rotate L / R** |
| Select | Tap a miner, the hauler, the drone, the quad, or the hover |
| Order | Select, then tap a wall or the floor |
| Box select | **Box select**, or long-press then drag |
| Build | **LIGHT**, **PATH**, or **WORKS**, then tap open floor. A miner constructs the site |
| Mount | Select a miner, then tap the quad or hover. Tap the driven vehicle to dismount |
| Production | Tap a finished bay, then **MINER**, **HAULER**, **DRONE**, **QUAD**, or **HOVER** |

A direct order always overrides automation. Idle miners then pick the highest-priority reachable job from the panel. Digging starts at the top, then collect crystals, build, and collect ore. Reorder that list with the UP / DN buttons. On a phone, open that panel with **JOBS**. When the crystal quota is met, **CONTINUE** keeps the same cave open and **PLAY AGAIN** restarts the mission.

## Mission

Dig out of the starting pocket, collect ore and energy crystals, and carry them back to the Tool Store. Collect **5 crystals** to finish. After that, **CONTINUE** keeps the same cave open and **PLAY AGAIN** rebuilds the same generated cave. Each launch picks a new seed unless you pass `--seed`. `--hand` loads the old authored map. One wall is unstable and will rumble, then collapse and block a neighbouring tile. Unexplored caves stay dark until the crew opens them.

`scripts/cave_generator.gd` builds the cave from a seed. It fills a rock field, carves a sealed starting pocket and separate rooms, cuts a winding river, then sprinkles ore and crystal walls. The same seed always builds the same cave.

Wall types:

- Loose rock — crumbly, quick to dig
- Hard rock — darker and denser, slow to dig
- Solid basalt — cannot be dug
- Ore veins and crystal seams — drop pickups when dug

Walls rise to a common roof. Outer corners cut into sloped wedges, inner corners fill in, and digging a tile reshapes that tile and its neighbours immediately.

## Folder structure

```
project.godot          Godot 4.8 project, Compatibility renderer
export_presets.cfg     Single-threaded Web export
levels/cave_01.json    Hand-made tile map used by smoke and `--hand`
scenes/main.tscn       Root scene
scripts/               Gameplay (GDScript)
  game.gd              Autoload: resources, priorities, win
  palette.gd           Shared WHITE / ORANGE / GRAY / BLACK palette, plus crystal green and water blue
assets/fonts/          Bundled JetBrains Mono for the HUD
  cave_generator.gd    Seeded rooms, river, ore, and crystal placement
  cave_world.gd        Grid, corner-height terrain meshes, AStarGrid2D
  rock_factory.gd      Procedural rock textures, crystal, and ore meshes
docs/art-direction.md  Palette hex values and rendering notes
shaders/crt_grade.gdshader  Bayer dither, light banding, and scanline grade
shaders/headlamp_beam.gdshader  Cheap additive headlamp cone with dithered falloff
  miner.gd             Units, path following, dig/carry
  hauler.gd            Wheeled collector that only hauls ore and crystals
  hauler_rig.gd        Six-wheeled tape-deck truck with an open hopper
  drone.gd             Flying collector that hovers and hauls ore and crystals
  drone_rig.gd         Flying camcorder with ducted fans, a claw, and a floor ring
  quad.gd              Buggy that a miner mounts and drives
  quad_rig.gd          Wedge-nosed buggy, driver seat points, and rear bed
  hover.gd             Flying sled a miner mounts and drives over water
  hover_rig.gd         Four-fan hover hull, driver seat points, and rear bed
  vehicle_rig.gd       Shared vehicle kit: wheels, reels, CRTs, lamps, hazard plates
  cave_terrain.gd      Chunked rock walls and floors
  cave_clutter.gd      Mining props in the starting cave, work lights, loose stone
  build_yard.gd        Player-built light pods, paths, and the production bay
  miner_rig.gd         Humanoid robot miner: plating, drill, headlamp, IK poses
  body_mesh.gd         Lofted, grime-tinted mesh builder
  task_board.gd        Job queue
  camera_rig.gd        Angled RTS camera
  input_controller.gd  Mouse, keyboard, touch
  hud.gd               Resources, priority panel, win screen
  landslide.gd         Simple collapse hazard
web/shell.html         Mobile-friendly HTML shell
tools/                 Export and smoke scripts
.github/workflows/     Web export + Pages deploy
```

Play generates a 32×32 cave. To load the authored map instead, launch with `--hand`. That map is `levels/cave_01.json`; copy it and edit the 24×24 glyph rows if you want another hand-made layout.

Glyphs: `.` floor, `#` loose, `H` hard, `S` solid, `O` ore, `C` crystal, `B` Tool Store floor, `L` unstable wall, `~` water.

## Next steps

- Multi-level digging (ramps, caverns above and below)
- More vehicles (tunnelers, scanners)
- More buildings (power, support station, teleport pad)
- Cave creatures and simple combat
- Local co-op
- In-game level editor and a mod-friendly map format
- Native Android / iOS exports
