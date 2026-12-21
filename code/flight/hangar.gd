extends RefCounted
# [FICTIONAL] Only the requested display model is loaded. Waiting on a
# production card overlaps the player's existing queue, previews and UI.
# The requests and the eight possible scene references live across fields.
const WINGS=[
	"res://assets/units/flight/falcon.glb",
	"res://assets/units/flight/chengdu.glb",
	"res://assets/units/flight/flanker.glb",
	"res://assets/units/flight/phantom.glb"
]
const ROTARY=[
	"res://assets/units/flight/apache.glb",
	"res://assets/units/flight/storm.glb",
	"res://assets/units/flight/hind.glb",
	"res://assets/units/flight/cobra.glb"
]
static var edges={}
static var pending={}
static var scenes={}

static func path(kind:int,style:int)->String:
	return ROTARY[style] if kind==8 else WINGS[style]

static func prepare(kind:int,style:int):
	if kind!=7 and kind!=8: return
	_request(path(kind,style))

static func _request(source:String):
	if scenes.has(source) or pending.has(source): return
	if ResourceLoader.load_threaded_request(source,"PackedScene")==OK:
		pending[source]=true

static func acquire(kind:int,style:int)->PackedScene:
	return _scene(path(kind,style))

static func partitions(kind:int,style:int)->String:
	var model=path(kind,style).get_file().get_basename()
	return "res://assets/units/flight/debris/"+model+"_parts.glb"

static func _scene(source:String)->PackedScene:
	if not scenes.has(source):
		# Direct keyboard changes and immediate Sandbox placements must
		# still see the real model on the very first frame.
		if pending.erase(source):
			scenes[source]=ResourceLoader.load_threaded_get(source)
		else:
			scenes[source]=load(source)
	return scenes[source]

static func close():
	# Balance requests even for cards the player hovered without picking.
	for source in pending: ResourceLoader.load_threaded_get(source)
	edges.clear()
	pending.clear()
	scenes.clear()
