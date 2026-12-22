extends RefCounted

# In menu/shortcut order. Speeds are m/s, drive and brake rates are m/s².
# Turn and snow drag are multipliers relative to the original Scout.
const MODELS = {
	"Truck": {
		"label":"Scout", "paint":Color("f46739"), "summary":"Agile in tight turns",
		"top_speed":9.3, "powder_speed":6.5, "snow_drag":1.0,
		"drive":5.6, "low_drive":8.8, "brake":14.0, "turn":1.0,
		"mass":920.0, "cg_height":1.12, "cargo":Vector3(0,1.175,1)
	},
	"Pickup": {
		"label":"Pickup", "paint":Color("f5ad36"), "summary":"Strong climbs, wide turns",
		"top_speed":8.0, "powder_speed":7.2, "snow_drag":.55,
		"drive":7.4, "low_drive":11.0, "brake":12.5, "turn":.82,
		"mass":1240.0, "cg_height":1.02, "cargo":Vector3(0,1.175,1)
	},
	"Van": {
		"label":"Van", "paint":Color("26b4af"), "summary":"Fast on roads, tips easily",
		"top_speed":11.2, "powder_speed":5.6, "snow_drag":1.22,
		"drive":4.9, "low_drive":7.8, "brake":11.5, "turn":.91,
		"mass":1080.0, "cg_height":1.26, "cargo":Vector3(0,2.255,.798)
	}
}
