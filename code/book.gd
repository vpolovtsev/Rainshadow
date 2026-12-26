extends RefCounted

# [FICTIONAL] Game rules and numeric assumptions. Unit ratings and economy are in data/balance.json.

# Stable order is shared with saved deployment choices, icons and art families.
const FACTIONS = ["NATO", "China", "Russia", "Iran"]
const REGIONS = ["Village", "Forest", "City", "Desert", "Tundra"]
const WEATHER = ["Regional", "Clear", "Rain", "Snow"]
const TIMES = ["Dawn", "Day", "Dusk", "Night"]
const SPEEDS = [0.5, 0.8, 1.0, 2.0, 4.0]
const UNITS = [
	{name="Rifle section", radius=0.85, count=5, producer=1, air=false, tracked=false},
	{name="Anti-armor section", radius=0.72, count=3, producer=1, air=false, tracked=false},
	{name="Tank", radius=0.91, count=1, producer=2, air=false, tracked=true},
	{name="Artillery", radius=0.90, count=1, producer=2, air=false, tracked=true},
	{name="Recon UAV", radius=0.40, count=1, producer=3, air=true, tracked=false},
	{name="Loitering drone", radius=0.45, count=1, producer=3, air=true, tracked=false},
	{name="FPV flight", radius=0.30, count=1, producer=3, air=true, tracked=false},
	{name="Fixed wing", radius=1.15, count=1, producer=3, air=true, tracked=false},
	{name="Helicopter", radius=0.96, count=1, producer=3, air=true, tracked=false},
	{name="Signal carrier", radius=0.75, count=1, producer=2, air=false, tracked=false},
	{name="Scouts", radius=.68, count=3, producer=1, air=false, tracked=false},
	{name="Engineers", radius=.78, count=4, producer=1, air=false, tracked=false},
	{name="Medics", radius=.69, count=3, producer=1, air=false, tracked=false},
	{name="Patrol car", radius=.75, count=1, producer=2, air=false, tracked=false},
	{name="Rocket group", radius=.93, count=1, producer=2, air=false, tracked=false},
	{name="Recovery", radius=.74, count=1, producer=2, air=false, tracked=false},
]
const SITE_KEYS = ["headquarters", "barracks", "motor_pool", "flight_deck", "bunker", "trench", "cluster", "wire", "trap"]
static var BUILDINGS = [
	{name="Command house", size=Vector2(14.4, 12.6)},
	{name="Barracks", size=Vector2(11.4, 9)},
	{name="Motor pool", size=Vector2(12.6, 10.8)},
	{name="Flight deck", size=Vector2(15, 12)},
	{name="Sector bunker", size=Vector2(7.8, 6.3)},
	{name="Field trench", size=Vector2(9.9, 3.9)},
	{name="Mine cluster", size=Vector2(2.1, 2.1)},
	{name="Wire belt", size=Vector2(7.8, 1.8)},
	{name="Tank trap", size=Vector2(4.5, 3.3)},
]
const TITLES = [
	["Rifle section", "Anti-armor section", "M1A2 SEP", "M109A7 Paladin", "Recon UAV", "Switchblade 600", "FPV flight", "F-16 Falcon", "AH-64 Apache", "Signal carrier"],
	["Rifle section", "Anti-armor section", "Type 99A", "PLZ-05", "Recon UAV", "CH-901", "FPV flight", "J-10", "Z-10", "Signal carrier"],
	["Rifle section", "Anti-armor section", "T-90A", "2S19 Msta", "Recon UAV", "Lancet-3", "FPV flight", "Flanker", "Mi-24 Hind", "R-330Zh Zhitel"],
	["Rifle section", "Anti-armor section", "Karrar", "Raad-2", "Recon UAV", "Meraj-521", "FPV flight", "F-4 Phantom", "AH-1 Cobra", "Signal carrier"],
]

const CHASSIS = [0,1,2,3,4,5,6,7,8,9,0,0,0,9,9,9]
const CODES = ["section","support","tank","artillery","recon","loiter","fpv","wing","helicopter","signals","scouts","engineers","medics","patrol","rockets","recovery"]
const SPECIALISTS = [
	["Cavalry scouts","Field engineers","Aid team","M-ATV","M142 HIMARS","Recovery team"],
	["Recon section","Bridge crew","Medical section","CSK-181 Mengshi","PHL-03","Field workshop"],
	["Recon patrol","Sappers","Aid section","GAZ Tigr","BM-21 Grad","Recovery truck"],
	["Light scouts","Field pioneers","Relief team","Toofan","Fajr-5","Supply convoy"]
]
static var roster = []
static var balance_notice = ""
static var rate = 0.
static var rules = {}

static func title(kind:int, faction:int) -> String:
	return TITLES[faction][kind] if kind<10 else SPECIALISTS[faction][kind-10]

static func unit(kind:int, faction:int) -> Dictionary:
	if roster.is_empty(): configure()
	return roster[faction][kind]

# [FICTIONAL] Validation ranges are UI / game limits. All point values are
# arbitrary. A sparse local override inherits any omitted values from the pack.
const LIMITS = {
	"credits_per_hectare":[.01,100.], "cost":[0,10000], "time":[1,1800], "hp":[1,100000],
	"speed":[.1,30.], "sight":[0.,100.], "reach":[0.,160.], "contact":[1,100],
	"damage":[0.,10000.], "cooldown":[1,3600], "penetration":[0.,10000.],
	"armor_front":[0.,10000.], "armor_side":[0.,10000.], "armor_back":[0.,10000.],
	"opening_credits":[0,100000], "base_claim":[20,200], "bunker_claim":[10,160],
	"foot_claim":[10,160], "vehicle_claim":[10,160], "corridor_claim":[16,100],
	"fortification_bonus":[0,60], "scout_bonus":[0,60], "fortification_price":[0,10000],
	"fortification_time":[1,1800], "occupied_multiplier":[.01,1.], "fortified_multiplier":[.01,1.],
	"rock_multiplier":[.01,1.], "hedge_multiplier":[.01,1.], "fence_multiplier":[.01,1.],
	"foot_smoke_cooldown":[2,3600], "tank_smoke_cooldown":[2,3600],
	"foot_smoke_radius":[2.,15.], "tank_smoke_radius":[2.,15.],
	"smoke_time":[4,60], "fallback_distance":[8,70],
	"support_gain":[0.,100.],
	"support_distance":[0.,80.], "engineer_bonus":[0,200], "fortify_speed_bonus":[0,200],
	"kit_price":[0,10000], "radio_price":[0,10000], "kit_health_bonus":[0,200],
	"kit_strength_bonus":[0,200], "radio_view_bonus":[0,100], "survey_price":[0,10000],
	"relay_price":[0,10000], "repair_price":[0,10000], "survey_view_bonus":[0,100],
	"fabrication_time":[1,1800], "transit_time":[1,1800], "launch_time":[1,1800],
}
static var issues = PackedStringArray()
static var loaded_from = ""
static var defaults = {}
static var local = {}
static var settings = {}

# [FICTIONAL] Every shipped point must have a valid fallback. The local
# override is deliberately allowed to omit any combination of these fields.
const UNIT_KEYS = ["cost","time","hp","speed","sight","contact","damage","reach",
	"cooldown","penetration","armor_front","armor_side","armor_back"]
const RULE_KEYS = ["opening_credits","base_claim","bunker_claim","foot_claim",
	"vehicle_claim","corridor_claim","fortification_bonus","scout_bonus",
	"fortification_price","fortification_time","occupied_multiplier","fortified_multiplier",
	"rock_multiplier","hedge_multiplier","fence_multiplier",
	"foot_smoke_cooldown","tank_smoke_cooldown","foot_smoke_radius","tank_smoke_radius",
	"smoke_time","fallback_distance","support_gain",
	"support_distance", "engineer_bonus", "fortify_speed_bonus", "kit_price",
	"radio_price", "kit_health_bonus", "kit_strength_bonus", "radio_view_bonus",
	"survey_price", "relay_price", "repair_price", "survey_view_bonus",
	"fabrication_time", "transit_time", "launch_time"]

static func _fields(list) -> Dictionary:
	var fields = {}
	for key in list: fields[key] = true
	return fields

static func schema() -> Dictionary:
	var shape = {credits_per_hectare=true,rules=_fields(RULE_KEYS),sites={}}
	for key in SITE_KEYS:
		shape.sites[key] = _fields(["hp","sight"] if key=="headquarters" else ["hp","sight","cost","time"])
	shape.sites.trench.merge(_fields(["occupied_multiplier","fortified_multiplier"]))
	shape.sites.bunker.merge(_fields(["damage","reach","cooldown","penetration"]))
	var unit_fields = _fields(UNIT_KEYS)
	for faction in FACTIONS:
		shape[faction] = {}
		for code in CODES: shape[faction][code] = unit_fields
	return shape

static func invalid_default(value, shape:Dictionary, prefix="") -> String:
	if not value is Dictionary: return prefix+"group"
	if prefix.is_empty() and not str(value.get("_notice","")).begins_with("[FICTIONAL]"):
		return "_notice"
	for key in value:
		if not key.begins_with("_") and not shape.has(key): return prefix+key
	for key in shape:
		if not value.has(key): return prefix+key
		if shape[key] is Dictionary:
			var error = invalid_default(value[key],shape[key],prefix+key+" / ")
			if not error.is_empty(): return error
		elif not valid(key,value[key]): return prefix+key
	return ""

static func valid(field:String, value) -> bool:
	var limit = LIMITS[field]
	return (value is int or value is float) and is_finite(value) and value>=limit[0] and value<=limit[1] and (limit[0] is float or value==floorf(value))

static func _issue(message:String):
	if issues.is_empty():
		balance_notice = "Check the balance file for invalid keys." if "[FICTIONAL]" in message else message
	issues.append(message)

static func _read(path:String) -> Dictionary:
	var parser = JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path))!=OK:
		_issue("Balance file error at line %d. Built-in values active."%parser.get_error_line())
		return {}
	if not parser.data is Dictionary:
		_issue("Expected a balance object. Built-in values active.")
		return {}
	return parser.data

static func _resolve(default_value:Dictionary, entry, prefix:String) -> Dictionary:
	var result = {}
	if not entry is Dictionary:
		_issue("Invalid %s group. Defaults used."%prefix)
		entry = {}
	for field in entry:
		if not default_value.has(field) and not field.begins_with("_"):
			_issue("Unknown key %s%s. Ignored."%[prefix,field])
	for field in default_value:
		if field.begins_with("_"): continue
		var baseline = default_value[field]
		if baseline is Dictionary:
			result[field] = _resolve(baseline,entry.get(field,{}),prefix+field+" / ")
			continue
		var value = entry.get(field,baseline)
		if not valid(field,value):
			_issue("Invalid %s%s. Default used."%[prefix,field])
			value = baseline
		result[field] = int(value) if LIMITS[field][0] is int else float(value)
	return result

static func configure(path=""):
	issues.clear()
	balance_notice = ""
	defaults = _read("res://data/balance.json")
	var problem = invalid_default(defaults,schema())
	if not problem.is_empty():
		push_error("Invalid data/balance.json entry "+problem+". Restore the project defaults.")
		return false
	if path=="" and not OS.has_feature("editor"):
		path = OS.get_executable_path().get_base_dir().path_join("balance.json")
	loaded_from = path if path!="" and FileAccess.file_exists(path) else ""
	local = _read(loaded_from) if not loaded_from.is_empty() else {}
	settings = _resolve(defaults,local,"")
	rate = settings.credits_per_hectare
	rules = settings.rules
	for index in SITE_KEYS.size():
		BUILDINGS[index].merge(settings.sites[SITE_KEYS[index]],true)
	roster.clear()
	for faction in FACTIONS:
		var units = []
		for k in UNITS.size():
			var spec = UNITS[k].duplicate()
			spec.merge(settings[faction][CODES[k]],true)
			units.append(spec)
		roster.append(units)
	for warning in issues: print(warning)
	return true

static func boosted(percent:int) -> float:
	return 1.+percent*.01

# Keep decimal edits legible on both the F4 and command panels.
static func points(value:float, digits=2) -> String:
	if value>0. and value<.005: return "<0.01"
	return String.num(value,digits)

static func ratings(spec) -> String:
	var line=""
	for digits in [2,1,0]:
		line="ARM %s/%s/%s  PEN %s  DMG %s"%[points(spec.armor_front,digits),
			points(spec.armor_side,digits),points(spec.armor_back,digits),
			points(spec.penetration,digits),points(spec.damage,digits)]
		if line.length()<=43: break
	return line

static func weather(cfg) -> int:
	return [2, 2, 1, 1, 3][cfg.region] if cfg.weather == 0 else cfg.weather
