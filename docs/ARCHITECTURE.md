# UNDERSKY: architecture and working agreement

Godot 4.8, GDScript, Forward+, Jolt. Tabs. Static types everywhere. Comments say why, not what.

## Commands
- `tools/check.sh` imports, parses, then runs unit tests, a headless boot and a two-peer session side by side (~10 s). `FAST=1` skips the session. Must print CHECK OK before every commit.
- `tools/run.sh [opts]` launches into a situation; options are documented at the top of `core/dev.gd`. Windowed runs take screenshots; `HEADLESS=1` for logic. The real mouse and keyboard are ignored in dev runs unless `--human`.
- `tools/blender.sh script.py` runs background Blender. `$BPY` (from `tools/env.sh`) is a Python with numpy.
- Heavy jobs queue for shared slots automatically. Always go through these scripts, never launch Godot or Blender directly.
- Keep bots and measurements under a minute. Run independent ones in parallel in one command. `--time=3` speeds up logic-only bots (not handling or performance measurements).

## Shape
Autoloads (`project.godot`): `Events` signal bus, `Db` data, `Settings`, `Controls` input actions, `Profile` save, `Net` session, `Entities` replication,
`Combat` weapons fire, `Sfx`, `Radio`, `Heat`, `Missions`, `Races`, `Game` flow, `Dev` harness.
`World.build()` makes the sky, the six `Island`s, and the directors. `PlayerController` (`Game.player`) is the local human.

## Networking rules (solo runs the same code path)
- Never ask "is this multiplayer?". Ask `Net.is_host()` (world, AI, missions, heat) or `node.is_multiplayer_authority()` (my vehicle).
- Everything that moves is an entity spawned through `Entities`. The authority simulates; others interpolate through `NetSmoother`.
- Damage always goes through `Entities.damage(id, info)`. Death is announced by the authority via `Entities.report_destroyed`.
- One-shots on an entity go through `Entities.event` -> `on_net_event`. Cosmetic world effects go through `Combat.fx`.
- Static world is deterministic from ids and seeds: only use a seeded `RandomNumberGenerator` when building it. Never `randf()` there.
- Host-run systems (`Heat`, `Missions`, `Races`) implement `sync_to(peer)` for late joiners.

## Conventions
- Forward is **-Z**, up is +Y, metres. In Blender: nose/bonnet toward **+Y**, up +Z, right +X; export glTF with +Y up and that becomes -Z forward.
- Physics interpolation is on: move bodies in `_physics_process`; after a teleport call `reset_physics_interpolation()`; cameras and attached effects read `get_global_transform_interpolated()`.
- Collision layers are in `Tuning`. World geometry is `LAYER_WORLD`.
- Interactions: create an `Interactable`, connect `used`. Never read the interact key yourself.
- Full-screen menus open through `Events.open_menu` and must set/unset `Game.in_menu` and the mouse mode.
- Missing models fall back to boxes (`ModelLib`) and missing sounds to silence. Reference the agreed ids below even before they exist.
- `Db` ids are a contract. Add data if you must; do not rename.

## Model contract (.glb, from scripts in tools/blender so they can be regenerated)
Materials are found **by name**: `Paint` (primary), `Paint2` (secondary), `Trim` (dark plastic/metal), `Glass`, `LightFront`, `LightRear`, `Glow` (emissive accent, neon), `Metal`, `Rubber`. Cars also have `Plate`, the face of a number plate: `game/car/car_plate.gd` writes on it from `build.plate` (the text, 8 characters) and `build.issue` (whose plate, so its colours and top line).
Game code replaces Paint/Paint2/Glow at runtime. Flat/bevelled geometry with vertex normals; UVs only where a decal needs them.
- **Cars** `assets/models/cars/<Db id>.glb`: origin on the ground at the wheelbase centre. ~4.3 m long. Body nodes, plus empties
  `wheel_fl wheel_fr wheel_rl wheel_rr` at hub centres (+ custom property-free; radius ~0.34), `light_f_l light_f_r light_r_l light_r_r`, `exhaust_0..1`.
  Kit variants are sibling nodes `front_0..2 rear_0..2 skirt_0..2 hood_0..2 spoiler_0..3` (`spoiler_0` = none/lip), only one of each visible at a time. Wheels are not in the car file.
  `Paint` surfaces need UVs: a side/top projection so decals can run nose to tail (U along length, V across/height).
  NPC cars have no kit variants; `cruiser` and `bastion` have `siren_l siren_r` nodes with materials `SirenRed` and `SirenBlue`.
- **Rims** `assets/models/cars/rims.glb`: nodes `rim_0..rim_5`, axle along X, radius 0.34 including a `Rubber` tyre, width 0.24, face toward +X.
- **Ships** `assets/models/ships/<Db id>.glb`: origin at centre of mass, length = `Db.SHIPS[id].length`. Empties `gun_0..n` and `missile_0..n` (nose direction -Z in Godot),
  `engine_0..n` at nozzle exits, `cockpit`, `ramp` (rear underside), `shard` (visible glowing lift rock, material `Shard`). Kit variants `nose_0..1 wing_0..2 tail_0..1` on player ships.
- **City** `assets/models/city/<name>.glb`, one object each, origin at ground centre. Emissive windows use material `Windows`; neon signage uses `Neon`.
- **Portraits** `assets/portraits/<character id>_<frame>.png`, 512x512, transparent background, frames `idle talk blink` plus `happy angry worried` and `happy_talk angry_talk worried_talk`.

## Sound ids (assets/audio/sfx/<id>.wav; numbered variants `_1.._4` allowed). Loops marked *
ship: ship_engine* ship_boost* cruise_charge* cruise_on cruise_loop* cruise_off ship_land ship_launch lift_strain* shield_down shield_up shield_hit hull_hit flare ship_explode
guns: gun_pulse gun_autocannon gun_scatter gun_lance gun_singer gun_glasswind gun_undertow missile_dart missile_disruptor missile_swarm missile_stormseed explosion lock_on lock_warning*
car: car_engine_low* car_engine_high* car_shift car_turbo nitro_start nitro_loop* tire_screech* car_crash car_scrape* car_land car_horn car_explode siren* engine_traffic*
gadgets: emp oil ram jammer spike
world: cloud_wind* thunder leviathan_call creature_hit relic_hum* crate_pickup rain* city_ambience* wind_high*
heist: alarm* hack_loop* hack_done vault_open loot_bag
ui: ui_move ui_accept ui_back ui_buy ui_denied ui_open notify_good notify_bad cash heat_up heat_clear busted mission_start mission_done mission_fail race_beep race_go checkpoint drift_tick
radio: radio_open radio_close voice_<character id>_1..4 (short babble syllables)
music (assets/audio/music/<id>.ogg, seamless loops): menu flight combat cloud island_cruise island_chase race heist garage finale

## Who creates what in the world
`World.build()` instances these if they exist: `game/world/clouds.tscn`, `game/ai/air_director.tscn`, `game/police/ground_director.tscn`, `ui/hud/hud.tscn`, `ui/menus/menu_host.tscn`.
Interactables at places: menu_host owns `garage` and `jobs`; Missions owns `vault terminal stash truck_depot`; Races owns `race_start`; the ground director owns `hideout`.
The streets, on the host (`GroundDirector.instance`, node `GroundDirector` under the world): `alarm(pos, amount)`; `spawn_truck(island_id, from, to, opts) -> int`
(0 = no road; opts `name loot escort speed armor heat`, see `convoy.gd`), signals `truck_cracked(id, pos)` and `truck_arrived(id)`, `recall_truck(id)`; `set_quiet(bool)` thins traffic and calls off patrols for races.
`Heat` (any peer reads): `level progress state evade island last_seen airborne`, `bust` 0..1 for the local player. Any peer: `add(amount, reason, pos)`. `add(amount, &"lancers", pos)` calls the sky police even to an island without law. Host: `sight(pos)` whenever the law sees a wanted
crew vehicle, on the ground or in the air; that alone keeps a pursuit alive. `air_targets()`, `clear()`. Drive any NPC car with `RoadDriver`.
HUD and menus share `UiKit` (colours, fonts, panels). The `Music` autoload picks tracks from game state; do not call `Sfx.music` yourself.
Damage info may carry `shield_mult` and `hull_mult`; use `Combat.split_damage(info, shield)` to apply them.

## Working in parallel
You are on your own branch in your own worktree. Edit only the files your brief says you own. If you need a change in a file you do not own, keep it tiny, and
list it in your report. Files marked PLACEHOLDER are for their owner to replace; keep the public API that others call.
Commit as you go, with messages ending `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`. Never push, never touch other branches or worktrees.
Look at your work: take screenshots, open them, be critical, fix, repeat. Numbers passing is not the same as it being good.
Add unit tests in `tests/unit/test_<area>.gd` and bots in `tests/bots/<area>_*.gd` for behaviour that could silently break.
Report briefly: what works (with evidence), what does not, anything outside your files that others must know.
