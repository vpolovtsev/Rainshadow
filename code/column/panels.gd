extends RefCounted
# [FICTIONAL] These extra vertices only carry cosmetic folds. Keep the
# imported mesh in service, including all strike positions, until the
# shared copy with finer near indices has finished loading.
const ROOT="res://assets/units/column/shaped/"
const ANCHORS=preload("res://assets/units/column/shaped/anchors.res")
static var pending={}
var sites:PackedVector3Array
var joints:PackedByteArray
var path:String
var skin:ArrayMesh

func _init(key:int):
	path=ROOT+"body%d.res"%key
	sites=ANCHORS.get_meta("body%d"%key)
	joints=ANCHORS.get_meta("joints%d"%key,PackedByteArray())
	assert(not sites.is_empty() and (joints.is_empty() or sites.size()==joints.size()))

func attachment(at:Vector3) -> int:
	if joints.is_empty(): return 0
	var index=sites.find(at)
	return joints[index] if index>=0 else -1

func request(ride):
	if skin:
		ride.fit_skin(skin)
		return
	if not pending.has(path):
		if ResourceLoader.has_cached(path):
			skin=ResourceLoader.get_cached_ref(path) as ArrayMesh
			if skin:
				ride.fit_skin(skin)
				return
		if ResourceLoader.load_threaded_request(path,"ArrayMesh")!=OK:
			push_error("Could not queue panel mesh ",path)
			return
		pending[path]=[]
	pending[path].append([self,weakref(ride)])
	_watch()

# Use the tree signal because a paused close inspection and settled remains
# have no pose tick. A group can disappear or be retired before completion.
static func _watch():
	if pending.is_empty(): return
	var tree=Engine.get_main_loop() as SceneTree
	if tree and not tree.process_frame.is_connected(_poll):
		tree.process_frame.connect(_poll,CONNECT_ONE_SHOT)

static func _poll():
	for file in pending.keys():
		var status=ResourceLoader.load_threaded_get_status(file)
		if status!=ResourceLoader.THREAD_LOAD_IN_PROGRESS: _finish(file)
	_watch()

static func _finish(file:String):
	var mesh=ResourceLoader.load_threaded_get(file) as ArrayMesh
	var clients=pending[file]
	pending.erase(file)
	if not mesh:
		push_error("Could not load panel mesh ",file)
		return
	for pair in clients:
		pair[0].skin=mesh
		var unit=pair[1].get_ref()
		if unit and not unit.is_queued_for_deletion(): unit.fit_skin(mesh)
