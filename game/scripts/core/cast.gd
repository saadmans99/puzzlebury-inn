class_name Cast
extends RefCounted
## The guest characters: looks, traits and personalities.
## Personalities decide which wishes a guest can have, so every wish has a reason
## that fits the character (Count Fangsworth avoids windows because of sunlight, etc.).
##
## Per character:
##   traits        what others may care about ("loud", "smelly"...)
##   likes/avoids  seat features they want / refuse, with the reason shown in game
##   avoid_traits  won't sit next to anyone with that trait (reason)
##   seek_traits   wants to sit next to someone with that trait (reason)
##   seek_across   wants to sit across from someone with that trait (reason)
##   social        "alone" (no neighbors) or "crowd" (neighbors on both sides), with reason
##   eyes/mouth    idle face while waiting; keep = eye gear kept in every mood

const TRAITS := {
	"loud": {"label": "loud", "color": Color("#e8894a")},
	"smelly": {"label": "smelly", "color": Color("#8a9a3c")},
	"spooky": {"label": "spooky", "color": Color("#8b6cc4")},
	"furry": {"label": "furry", "color": Color("#b07a4a")},
	"frosty": {"label": "frosty", "color": Color("#4f9fd6")},
	"fancy": {"label": "fancy", "color": Color("#d2649a")},
	"dusty": {"label": "dusty", "color": Color("#a08a6a")},
}

const CHARACTERS := {
	"barnacle": {
		"name": "Cap'n Barnacle", "color": "#5fa8c9", "traits": ["loud", "smelly"],
		"likes": {"window": "watches for ships", "view": "keeps an eye on the sea"},
		"seek_traits": {"fancy": "eyeing their jewels"},
		"eyes": "dot", "mouth": "grin", "keep": "patch",
	},
	"smokey": {
		"name": "Smokey", "color": "#a3acb8", "traits": ["smelly"],
		"likes": {"window": "puffs out the window", "end": "likes a quiet corner"},
		"avoids": {"plant": "plants wilt near him"},
		"avoid_traits": {"frosty": "his cigar keeps going out"},
		"eyes": "lidded", "mouth": "smirk",
	},
	"bob": {
		"name": "Bob", "color": "#f4a261", "traits": ["loud", "dusty"],
		"likes": {"end": "needs elbow room"},
		"avoids": {"lamp": "keeps bumping his hard hat"},
		"avoid_traits": {"fancy": "too fussy for him"},
		"social": {"crowd": "the more the merrier"},
		"eyes": "brave", "mouth": "grin",
	},
	"granny": {
		"name": "Granny Purl", "color": "#c7b3e6", "traits": [],
		"likes": {"fire": "has cold hands", "lamp": "needs light to knit"},
		"avoid_traits": {"loud": "needs peace and quiet", "frosty": "catches a chill"},
		"eyes": "closed", "mouth": "smile",
	},
	"count": {
		"name": "Count Fangsworth", "color": "#cfc6e6", "traits": ["spooky", "fancy"],
		"avoids": {"window": "sunlight!", "lamp": "far too bright"},
		"avoid_traits": {"smelly": "garlic breath? no thanks"},
		"eyes": "lidded", "mouth": "fangs",
	},
	"chilly": {
		"name": "Chilly", "color": "#f2f6fa", "traits": ["frosty"],
		"likes": {"window": "loves a cool breeze"},
		"avoids": {"fire": "would melt!"},
		"eyes": "round", "mouth": "coal",
	},
	"chef": {
		"name": "Chef Gusto", "color": "#f6c9a0", "traits": ["loud", "smelly"],
		"likes": {"end": "closest to the kitchen"},
		"avoid_traits": {"dusty": "not near the food!", "furry": "no hair in the soup!"},
		"eyes": "closed", "mouth": "mustache",
	},
	"snooze": {
		"name": "Sir Snooze", "color": "#a9c8ea", "traits": ["loud"],
		"likes": {"end": "naps against the wall"},
		"avoids": {"lamp": "too bright to nap"},
		"avoid_traits": {"loud": "needs his beauty sleep"},
		"social": {"alone": "hates being woken"},
		"eyes": "sleepy", "mouth": "o",
	},
	"dj": {
		"name": "DJ Wub", "color": "#7fd1ae", "traits": ["loud"],
		"avoids": {"plant": "the leaves tickle"},
		"seek_traits": {"loud": "loves a party"},
		"social": {"crowd": "loves a crowd"},
		"eyes": "dot", "mouth": "grin", "keep": "shades",
	},
	"duchess": {
		"name": "Duchess Dazzle", "color": "#f4a6c6", "traits": ["fancy"],
		"likes": {"window": "best light for her jewels", "lamp": "loves a spotlight"},
		"avoid_traits": {"smelly": "how dreadful!", "dusty": "her gown is spotless"},
		"eyes": "lashes", "mouth": "lips",
	},
	"boo": {
		"name": "Boo", "color": "#eef1ff", "traits": ["spooky"],
		"likes": {"end": "haunts the corners"},
		"avoids": {"lamp": "prefers the dark"},
		"social": {"alone": "likes to be left alone"},
		"eyes": "round", "mouth": "o", "body": "ghost",
	},
	"whiskers": {
		"name": "Whiskers", "color": "#f6b26b", "traits": ["furry"],
		"likes": {"fire": "loves a warm nap", "window": "watches the birds"},
		"avoid_traits": {"loud": "startles easily", "frosty": "hates the cold"},
		"eyes": "dot", "mouth": "cat",
	},
	"archie": {
		"name": "Achoo Archie", "color": "#a8c686", "traits": [],
		"avoids": {"plant": "pollen!"},
		"avoid_traits": {"furry": "allergic to fur", "smelly": "makes him sneeze"},
		"eyes": "watery", "mouth": "wavy",
	},
	"hunch": {
		"name": "Inspector Hunch", "color": "#d9b38c", "traits": [],
		"likes": {"lamp": "reads his clues", "view": "watches the door"},
		"seek_across": {"spooky": "keeps an eye on suspects"},
		"eyes": "dot", "mouth": "flat", "keep": "magnifier",
	},
}


static func ids() -> Array:
	return CHARACTERS.keys()


static func get_char(id: String) -> Dictionary:
	return CHARACTERS.get(id, CHARACTERS["bob"])


static func display_name(id: String) -> String:
	return get_char(id)["name"]


static func color(id: String) -> Color:
	return Color(get_char(id)["color"])


static func traits(id: String) -> Array:
	return get_char(id).get("traits", [])


static func has_trait(id: String, t: String) -> bool:
	return traits(id).has(t)


## Text color for a guest's name: the body color, darkened enough to read on cream.
## Very light characters (snowman, ghost) get a blue-grey instead.
static func ink(id: String) -> Color:
	var c := color(id)
	if c.get_luminance() > 0.85:
		return Color("#5b6f8f")
	return c.darkened(0.45)
