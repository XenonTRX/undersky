class_name RaceTalk
## What gets said over the radio around a race. Only the main cast has a radio face; Vesper does most of the talking.

const VESPER_GRID := [
	["You again. Good. I was getting bored winning alone.", &"happy"],
	["Brake where I brake. Then a little later, if you dare.", &"neutral"],
	["No excuses at the bottom. The mountain doesn't take them.", &"neutral"],
	["Try to stay close enough to learn something.", &"happy"],
]
const VESPER_WON := [["Fair. Clean and fair. Don't let it ruin you.", &"happy"], ["You had that corner before I did. Well driven.", &"happy"]]
const VESPER_LOST := [["Closer than last time. Still behind me.", &"happy"], ["You drive the car you have. Buy better, or drive better.", &"neutral"]]
const WATCHING_GRID := [
	["I raced this one at nineteen. In reverse, for a bet.", &"happy"],
	["Nice car. Shame about the other ones in front of it.", &"happy"],
	["I'm only watching. Pretend I'm not.", &"neutral"],
]
const WATCHING_WON := [["Not bad. Come find me when you want a real one.", &"happy"], ["Someone's been practising.", &"happy"]]
const WATCHING_LOST := [["You lifted. I heard it from here.", &"neutral"], ["Second is a place. Just not a good one.", &"neutral"]]
const PIP_WON := ["You WON! Did you see their faces? I saw their faces!", "First! Again! I'm telling everyone!"]
const BRAM_DNF := ["Car's fine. That's the only good news I've got.", "Bring it in. I'll pretend I didn't watch."]
const HOT_GRID := ["Patrols on the wall. Two minutes, tops, before they care.", "They will hear this. Everyone will hear this."]


static func _pick(a: Array) -> Variant: return a[randi() % a.size()]


static func _vesper(lines: Array) -> void:
	var l: Array = _pick(lines)
	Radio.say(&"vesper", l[0], l[1], 1)


static func at_grid(spec: Dictionary, roster: Array) -> void:
	if roster.any(func(r: Dictionary) -> bool: return r.get("rival", &"") == &"vesper"): _vesper(VESPER_GRID)
	elif float(spec.get("hot", 0.0)) > 0.0: Radio.say(&"sable", _pick(HOT_GRID), &"worried", 1)
	else: Radio.say(&"vesper", (_pick(WATCHING_GRID) as Array)[0], &"happy", 1, &"race_watch", 240.0)


static func at_finish(spec: Dictionary, r: Dictionary) -> void:
	var with_her: bool = spec.get("rival", &"") == &"vesper"
	if r.quit or r.time <= 0.0: Radio.say(&"bram", _pick(BRAM_DNF), &"neutral", 1, &"race_dnf", 60.0)
	elif r.won:
		if with_her: _vesper(VESPER_WON)
		elif randf() < 0.5: Radio.say(&"pip", _pick(PIP_WON), &"happy", 1)
		else: _vesper(WATCHING_WON)
	elif with_her: _vesper(VESPER_LOST)
	else: _vesper(WATCHING_LOST)
