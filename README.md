# UNDERSKY

Fly between floating islands, roll your car out of the hold, rob something, get out. For 1 to 4 players.

![A courier ship chases two pirates past the edge of a floating city at sunset](docs/pictures/sky.jpg)

## Getting it
Zips for Windows, Linux and macOS are on the [Releases page](https://github.com/XenonTRX/undersky/releases), once a
version has been released. The game is not signed with a paid certificate, so the first start needs a click more:

- **Windows** says it protected your PC: click *More info*, then *Run anyway*.
- **macOS** refuses to open it: go to System Settings, Privacy & Security, scroll down and click *Open Anyway*.

The first start takes up to a minute while the game prepares itself for your graphics card; after that it takes seconds.
It needs a graphics card with Vulkan, or Metal on a Mac.

To run it from the source instead, get Godot 4.8 and start `tools/play.sh`. If Godot is not where `tools/env.sh` expects
it: `GODOT=/path/to/Godot tools/play.sh`.

![A purple hatchback drifts through a neon-lit street](docs/pictures/street.jpg)

## Playing together
One person hosts, the others join with the host's IP address, on the same network or over the internet. Over the
internet the host's router must pass on **UDP port 27415**. Everyone keeps their own ship, car, money and garage.
Jobs, police and heat are shared.

## Keys
The game lists them too, under Controls. They cannot be changed yet. A gamepad is wired up but has not been tried.

| Ship | | Car | |
|---|---|---|---|
| Mouse | steer | W S A D / arrows | drive |
| W S | throttle, stays where you leave it | Space | handbrake: hold to drift |
| A D, R, Ctrl | thrust sideways, up, down | Shift | nitrous |
| Q E | roll | E | gadget |
| Shift | afterburner, 145 m/s | C | look back |
| C | cruise, 300 m/s | R | back on the road: any time you are off it |
| Left, right mouse | guns, missiles | H | horn |
| G | flares, against missiles | | |
| X | engine kill: slide one way, aim another | | |
| H | drift back to your own height | | |
| T, Tab, 1-6 | target: under the cursor, next, that line of the scanner list | | |
| Space | free the mouse cursor | | |

Everywhere: **F** land, roll out, load up, pick up. **J** jobs. **M** map. **V** camera (near, far, hood in a car; the game remembers it). **Z** wingman orders.
**Enter** chat. **Backspace** skip radio. **Esc** pause.

## Worth knowing
- Your ship hangs from a piece of lift rock that wants to be at **one height**. Hovering there is free. Anywhere else
  eats energy, and an empty ship sinks or rises back.
- Throttle gives 80 m/s. Cruise gives 300, takes four seconds to wind up, and stops when a disruptor hits you.
- Lose the police by breaking their line of sight and hiding. Being boxed in and stopped gets you arrested, and they
  keep the loot. No police drive on Tumbledown, but Lancers may still come by air.
- Ships you shoot down drop a **repair kit** when you are hurt. Fly close to pull it in.
- Danger clouds: go in slowly, watch for the glow before lightning, and turn back while you still can.
- A failed step in a job gets a little easier with every try. Alone, you meet fewer enemies than a crew does.

## For developers
`docs/DESIGN.md` is what the game is, `docs/ARCHITECTURE.md` how it is built.

    tools/check.sh                      # tests, a world boot and a two-player session, about 25 s
    tests/bots/mission_all.sh           # every job, played by a bot that skips the travelling
    tests/bots/honest_all.sh            # the ten story jobs, played by a bot that skips nothing
    tests/bots/race_peers.sh --fast=2   # two players in one race
    tests/export_check.sh <the game>    # does a packaged game start and find all its files

`.github/workflows/build.yml` tests and packages the game on GitHub and starts each package on its own system. Start it by
hand under Actions, *Build*, *Run workflow*: the zips are then under Artifacts of that run. To release a version, set
`config/version` in `project.godot` and push a tag with the same number:

    git tag v0.1.0 && git push origin v0.1.0

## Licence
Copyright (C) 2026 XenonTRX

UNDERSKY is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as
published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. It
comes without any warranty. That covers the code, models, pictures, music and sounds. The full text is in
[LICENSE](LICENSE).
