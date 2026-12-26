# UNDERSKY: design

Freelancer's skies, Underground 2's streets, one crew. The world is an archipelago of islands held up by
**lift rock**. You fly between them, drive on them, and steal from them.

## Pillars
1. **The getaway is the game.** Every heist is judged by how good leaving felt.
2. **Altitude is a resource.** Lift rock wants to be at one height. Everywhere else costs energy.
3. **Two vehicles, one identity.** Your ship and car are both yours, tuned and painted, and look it.
4. **Easy to pick up, deep to master.** Arcade handling with real weight. Never fiddly, never a sim.

## Tone and look
Perpetual dusk ("the Long Dusk"): violet zenith, hot pink and amber horizon, an endless sea of cloud below.
Streets are always wet, always reflecting neon. Stylised, chunky, confident shapes with clean bevels, not
photorealism. Each island owns a key colour and an accent (`Db.ISLANDS`). Humour is dry. Everyone on the
radio is an anthropomorphic animal and nobody remarks on it. All names, characters and designs are original:
never copy an existing game's characters, logos, vehicles, music or UI.

## Core loop
Take a job -> fly out -> land -> roll the car out of the hold -> do the crime -> heat rises -> lose or outrun the
law -> back up the ramp -> fight out through the interceptors -> cruise home -> spend it on both vehicles.

## Flight (law: 80 m/s full throttle, 300 m/s cruise, for every ship)
- Mouse flight: the ship turns toward the cursor, harder the further out it is. Guns converge on the cursor.
- Throttle is persistent. Strafe on A/D, rise/sink on R/Ctrl. Afterburner 145 m/s burns energy.
- **Engine kill** (X): keep your momentum and turn freely. The signature dogfight move.
- **Cruise** (C): 4 s spool-up, then 300 m/s with weak steering. No guns while cruising. Disruptors and
  hits from them knock you out. Fly past things fast enough to feel it.
- **Lift**: within the shard's free band, hovering is free and energy regenerates fully. Outside it,
  `lift_strain` rises with distance and eats regeneration, then energy. At zero energy the shard wins: the ship
  drifts back toward its altitude, still steerable. Diving away from a high-shard enemy, or climbing above
  a low-shard one, is a real tactic. H drifts you back to level.
- Energy is shared by guns, afterburner and lift. Shields recharge separately after a delay.

## Driving
- Arcade weight: instant to read, easy to drift, hard to spin. 60 m/s must feel fast, 85 terrifying.
- Handbrake or lift-off starts a drift, throttle and steering hold it, drifting refills nitrous. So do near misses,
  airtime and clean fast driving.
- Collisions with traffic and props are fun, not run-ending. Glancing a wall scrubs speed, it never stops you dead.
- Falling off the island is possible, funny, and costs a towing fee.

## The law
Heat 0-5, shared by the crew. 1: patrol cars. 2: more, boxing in. 3: roadblocks and spike strips.
4: Bastions that ram head-on, EMP. 5: everything, and Lancers waiting above the pads.
Break line of sight to start a cooldown; hideouts and the jammer shorten it. Being stopped and boxed in for
several seconds is **busted**: lose the loot and a fine, wake up at your ship. Leaving the island with heat
brings Lancers after you in the air; lose them by distance, clouds, or force.

## Danger clouds
Four named clouds, each with its own hazard and one relic that grants a unique weapon.
Visibility is short, radar is noisy, radio breaks up. Lightning (Weeping Choir), drifting mines (Rust Veil),
something enormous (Pale Maw), static that drains energy (Blackglass). Police and pirates will not follow you in.

## Heists and jobs
Kinds: vault (hold to crack while the alarm brings police), truck (ram the bullion truck until it gives up the
cargo), cores (several terminals, any order; a crew can split up), courier (fragile, timed), air raid (disable a freighter,
tractor the crates), hunt (bounty), relic. All jobs end the same way: get the loot back to your ship and off the island.
Payout is split by nobody: every crew member gets the full amount.

## Story: ten jobs
Juno Vex is building a crew to rob the Palisade, the Constabulary fortress, of the **Keystone**: the lift rock that sets
every other shard's altitude. Whoever holds it decides which islands float.
1. *First Drop* (Halcyon): fetch a bag, learn the ropes, meet Bram and Pip.
2. *Smash and Grab* (Halcyon): the pawn vault. First real heat. Meet Thorne, on the wrong end of the radio.
3. *Hot Metal* (Cinder Row): ram a bullion truck.
4. *Cold Corners* (Mirrorlake): Vesper Lune only sells her route maps to someone who can beat her down the mountain.
5. *Air Mail* (sky lanes): raid a freighter mid-flight.
6. *The Weeping Choir* (cloud): Isolde needs a relic. The rock is singing, and it is answering the Keystone.
7. *Soft Landing* (Tumbledown): buy fortress codes from Rook Calloway. Rook sells you out.
8. *Glass Ceiling* (Vantage): four terminals, four towers, one very angry private police force.
9. *Dress Rehearsal* (Palisade approaches): break the Lancer screen.
10. *Keystone* (The Palisade): the big one. Everyone on the radio, everything behind you.

## Cast (ids in `Db.CHARACTERS`)
Juno Vex, lynx, fixer: warm, amused, always two steps ahead. Bram Oduya, badger, mechanic: gruff, loves your car more than you.
Sable Quill, raven, hacker: precise, deadpan, slightly alarming. Pip Marrow, red panda, wingmate: eager, brave, talks too much.
Dr. Isolde Wren, axolotl, relic scholar: delighted by dangerous things. Vesper Lune, snow leopard, rival racer: cool, competitive, fair.
Cmdr. Ansel Thorne, mastiff, Constabulary: weary, principled, relentless. Rook Calloway, crocodile, pirate lord: charming until paid.
Dispatch, greyhound, Constabulary: clipped radio procedure.
Barks are short (under 90 characters), specific, and in character. Never explain a joke.

## Co-op
2-4 players, one hosts. Everyone has their own ship and car. Heat, missions and story progress in the session are shared;
money, parts and garage are personal. Everything works solo.
