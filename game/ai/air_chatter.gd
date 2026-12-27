class_name AirChatter
extends RefCounted
## Who says what over the radio about what happens in the air. The host picks the line and the whole crew hears it.
## Each key has its own cooldown and nothing unimportant is said within GAP of the last thing.

const GAP := 9.0

## key: {cool = seconds, prio, lines = [[who, text, mood], ...]}
const LINES := {
	&"ambush": {cool = 45.0, prio = 2, lines = [
		["rook", "Evening. You're flying through my sky with your pockets full.", "happy"],
		["rook", "Toll road, friend. Exact change or spare parts.", "happy"],
		["rook", "Nothing personal. Well. A little personal.", "happy"],
		["pip", "Cold engines behind that rock! Those are NOT cold any more!", "worried"],
		["pip", "Undertow! They were just sitting there! Who just sits there?", "worried"]]},
	&"ambush_cruise": {cool = 45.0, prio = 2, lines = [
		["rook", "Slow down, sweetheart. There's a speed limit and it's me.", "happy"],
		["pip", "Disruptor! They want you out of cruise! Don't let them!", "worried"],
		["rook", "All that hurry, and look, you still ended up here.", "happy"]]},
	&"ambush_cloud": {cool = 45.0, prio = 2, lines = [
		["rook", "Whatever you found in there, thank you for carrying it out.", "happy"],
		["rook", "We don't go in. We just wait for people who do.", "happy"],
		["pip", "They're parked outside the cloud! That's cheating! I think!", "worried"]]},
	&"taunt": {cool = 38.0, prio = 1, lines = [
		["rook", "Keep the shiny bits intact, boys. Those are mine.", "happy"],
		["rook", "My youngest nephew is out there. Do try to miss him.", "neutral"],
		["rook", "I've seen barges turn faster. I've robbed them, too.", "happy"],
		["rook", "Leave the ship, keep the hat. That's my best offer.", "neutral"],
		["rook", "They fly like they've already been paid.", "angry"],
		["rook", "Somebody shoot straight. I'm embarrassed on this channel.", "angry"]]},
	&"behind": {cool = 26.0, prio = 1, lines = [
		["pip", "Behind you! Behind you! Different behind you!", "worried"],
		["pip", "One on your tail. Kill the engines and swing round!", "worried"],
		["pip", "Break! Any direction! I believe in all of them!", "worried"],
		["pip", "You've got a passenger. Six o'clock, very rude.", "worried"]]},
	&"missile": {cool = 14.0, prio = 2, lines = [
		["pip", "Missile! Flares! Flares flares flares!", "worried"],
		["pip", "Smoke trail, coming at you! Drop something hot!", "worried"],
		["pip", "That's a missile and it knows your name!", "worried"]]},
	&"hurt": {cool = 40.0, prio = 2, lines = [
		["pip", "You're on fire. I'm sure you know. I just wanted to say it.", "worried"],
		["bram", "That's my hull you're wearing out. Get clear!", "angry"],
		["pip", "Please stop getting shot. That's my whole advice.", "worried"]]},
	&"kill_pirate": {cool = 22.0, prio = 1, lines = [
		["pip", "Got one! I'm counting that as half mine. Emotionally.", "happy"],
		["pip", "Boom! Sorry. Tactical boom.", "happy"],
		["rook", "That was a rental.", "angry"],
		["rook", "I'm putting that one on your bill.", "angry"],
		["pip", "One less! I drew a tiny ship on my window for you.", "happy"]]},
	&"kill_hulk": {cool = 30.0, prio = 2, lines = [
		["rook", "Do you know how long I spent stealing that?", "angry"],
		["pip", "The BIG one! You got the BIG one!", "happy"]]},
	&"kill_law": {cool = 25.0, prio = 1, lines = [
		["dispatch", "Lancer down. Pilot is out and floating. Send a boat.", "neutral"],
		["thorne", "Every one of those is a form I fill in by hand.", "angry"],
		["dispatch", "Lancer down. Units, revise your spacing.", "worried"]]},
	&"clear_pirate": {cool = 30.0, prio = 1, lines = [
		["pip", "That's all of them! Check for crates before somebody else does.", "happy"],
		["pip", "Sky's clean. My paws are not. I was very nervous.", "happy"],
		["rook", "Fine. Keep your cargo. I'll want it back when it's worth more.", "neutral"]]},
	&"flee_pirate": {cool = 30.0, prio = 1, lines = [
		["pip", "He's running! Go on, or don't. Mercy's free.", "happy"],
		["rook", "Where are you going? We talked about this.", "angry"],
		["rook", "Yes, very wise. Bring back my ship.", "angry"]]},
	&"flee_law": {cool = 30.0, prio = 1, lines = [
		["dispatch", "Lancer withdrawing with hull damage. Cleared to land.", "neutral"]]},
	&"cloud_pirate": {cool = 30.0, prio = 2, lines = [
		["rook", "In THERE? No. I like my crew with the lights on.", "worried"],
		["rook", "Let it have them, boys. It doesn't leave change.", "neutral"]]},
	&"cloud_law": {cool = 30.0, prio = 2, lines = [
		["dispatch", "Suspect has entered a hazard volume. Do not follow. Hold outside.", "worried"],
		["thorne", "Nobody goes in after them. That is an order and a favour.", "neutral"]]},
	&"cloud_wait_over": {cool = 40.0, prio = 1, lines = [
		["rook", "I'm bored. If they come out glowing, call me.", "neutral"],
		["pip", "They left! You can come out! Please come out!", "happy"]]},
	&"scramble": {cool = 20.0, prio = 2, lines = [
		["dispatch", "Suspect is airborne. Lancers, launch, launch.", "neutral"],
		["dispatch", "Pad control reports an unscheduled departure. Lancers up.", "neutral"],
		["thorne", "This is Thorne. You have made me climb stairs. Heave to.", "angry"],
		["dispatch", "All Lancers, suspect vessel outbound. Weapons free.", "angry"]]},
	&"overwatch": {cool = 90.0, prio = 1, lines = [
		["dispatch", "Lancers on station over the pads. Nobody leaves.", "neutral"],
		["pip", "Two Lancers over your ship. Just circling. Like gulls with guns.", "worried"]]},
	&"reinforce": {cool = 24.0, prio = 1, lines = [
		["dispatch", "Second flight is up. Suspect bearing to follow.", "neutral"],
		["pip", "More of them! They have MORE of them!", "worried"],
		["thorne", "Send the next pair. I have the budget and the mood.", "neutral"]]},
	&"law_fight": {cool = 42.0, prio = 1, lines = [
		["thorne", "I have a warm office and you are keeping me from it.", "angry"],
		["dispatch", "Suspect is resisting. Note the time.", "neutral"],
		["thorne", "You fly well. It will read well in the report.", "neutral"],
		["dispatch", "Lancers, keep them off the lanes. There are ferries out.", "neutral"]]},
	&"lost_them": {cool = 10.0, prio = 2, lines = [
		["dispatch", "Contact lost. All Lancers, return to station.", "neutral"],
		["thorne", "Let them go. They always land somewhere.", "neutral"],
		["dispatch", "Suspect is off the board. Closing the file. Loosely.", "neutral"],
		["pip", "They're turning back! You're clear! We're clear! I need a sit down.", "happy"]]},
	&"lancers_dead": {cool = 10.0, prio = 2, lines = [
		["thorne", "Nobody left to send. Enjoy the quiet. I will be using it to think.", "neutral"],
		["dispatch", "No Lancers remaining in sector. Suspect is... departing.", "worried"]]},
	&"freighter_down": {cool = 30.0, prio = 1, lines = [
		["pip", "Its engines are out! Crates loose! Get close, the tractor does the rest!", "happy"],
		["dispatch", "Freighter reports loss of engines and of patience.", "neutral"]]},
	&"law_meets_pirate": {cool = 90.0, prio = 1, lines = [
		["dispatch", "Patrol engaging Undertow vessels. Civilians, find another sky.", "neutral"],
		["pip", "The law's shooting pirates! For once we're the audience!", "happy"]]},
}

var _next: Dictionary = {}
var _quiet_until := 0.0
var _clock := 0.0
var _last: Dictionary = {}


## important lines skip the general gap, never their own cooldown.
func say(key: StringName, important: bool = false) -> bool:
	if not Net.is_host() or _clock < float(_next.get(key, -1.0)) or (not important and (_clock < _quiet_until or Radio.busy())):
		return false
	var e: Dictionary = LINES[key]
	var k: int = randi() % (e.lines as Array).size()
	if k == _last.get(key, -1): k = (k + 1) % e.lines.size()
	_last[key] = k
	_next[key] = _clock + e.cool
	_quiet_until = _clock + GAP
	Radio.script([e.lines[k]], e.prio)
	return true


## Looks at the fights near the crew and says something if there is something to say.
func think(dt: float, sky: AirDirector) -> void:
	_clock += dt
	var flying := sky.crew_flying()
	if flying.is_empty(): return
	for s in flying:
		if sky.hunted.has(s.entity_id) and Combat.missiles_tracking(s.entity_id) > 0:
			for m: Dictionary in Combat.incoming(s.entity_id, 900.0):
				if m.weapon != &"disruptor":
					say(&"missile", true)
					break
		if s.hull_ratio() < 0.35 and sky.trouble_near(s.global_position, 1500.0): say(&"hurt", true)
	for id: int in sky.pilots:
		var p := sky.pilots[id] as FighterPilot
		if p == null or not p.fighting() or not p.has_target(): continue
		var t := p.target
		if t.owner_peer <= 0:
			if p.faction_pair_is_law_and_pirate() and sky.nearest_crew(p.ship.global_position) < 1600.0: say(&"law_meets_pirate")
			continue
		var rel := p.ship.global_position - t.global_position
		var d := rel.length()
		if d < 330.0 and p.mode == FighterPilot.Mode.PURSUE and (-t.global_basis.z).dot(rel / maxf(d, 1.0)) < -0.6: say(&"behind")
		elif p._seen_for > 9.0: say(&"law_fight" if p.ship.faction == Tuning.FACTION_LAW else &"taunt")


func on_kill(s: Ship, p: AirPilot) -> void:
	if s.faction == Tuning.FACTION_LAW: say(&"kill_law")
	elif s.faction == Tuning.FACTION_PIRATE:
		var last: bool = p is FighterPilot and p.squad and p.squad.pilots.size() <= 1
		if s.build.id == &"hulk": say(&"kill_hulk", true)
		elif last: say(&"clear_pirate", true)
		else: say(&"kill_pirate")
