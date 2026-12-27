extends SceneTree
# [FICTIONAL] Check the engine's shader language and the declared inputs for
# the game's visual models. This does not run driver code or render any pixels.
var failures=0
var count=0
const NEEDED={
	"code/field/finish.gdshader":["base_map","grain_map","falls","distance_crown","snowfall"],
	"code/hamlet/aggregate.gdshader":["rubble_color","rubble_detail","landing","extent","snow","wood"],
	"code/terrain/uplands.gdshader":["groves","lime","alder","fir","spruce","height_gain","region","snow"],
	"art/foothills.gdshader":["valley","height_gain","mosaic","bank","north"],
	"art/weather.gdshader":["air","luna","stars","shelves","wisps","cloud","pattern","weather_layer","exposure_key"],
	"code/atmos/fragments.gdshader":["soil","stone","turf","bed","born","powder","heights","deposits","surface_map"],
	"code/atmos/wake.gdshader":["pigment","samples","turbulence"],
	"code/atmos/wake_shadow.gdshader":["turbulence"],
	"code/atmos/soil.gdshader":["ochre","samples","turbulence"],
	"code/atmos/fumes.gdshader":["turbulence","quality","heat_gain"],
	"code/atmos/exhaust_rolls.gdshader":["turbulence","samples"],
	"code/atmos/exhaust_cast.gdshader":["turbulence"],
	"code/atmos/streamer.gdshader":["turbulence","fine"],
	"code/atmos/screen_volume.gdshader":["region","lattice","field_light","detail","turbulence"],
	"code/atmos/screen_depth.gdshader":["region","lattice","field_light"],
	"code/atmos/screen_bank.gdshader":["bank","feed","grade","turbulence"],
	"code/atmos/screen_shadow.gdshader":["bank","feed","grade","turbulence"],
	"code/atmos/cinders.gdshader":["plume","draft","fuel","turbulence"],
	"code/hamlet/snowcap.gdshader":["movement","release_clock","photos","detail","fall"],
	"code/atmos/ash.gdshader":["origin_age","opacity"],
	"code/atmos/thermal.gdshader":["plume","draft","fuel","turbulence"],
	"code/atmos/column_shade.gdshader":["plume","draft","fuel","turbulence"],
	"code/atmos/propellant.gdshader":["turbulence","pocket","ground","grade","weather"],
	"code/atmos/overpressure.gdshader":["turbulence","pocket","ground","grade","weather"],
	"code/atmos/backwash.gdshader":["cue","drift","grade","clay","turbulence"],
	"code/atmos/ribbon.gdshader":["cue","drift","sky","turbulence","arc"],
	"code/port/steam.gdshader":["cue","drift","vents","turbulence"],
	"code/port/ascent.gdshader":["cue","drift","turbulence"],
	"code/atmos/discharge.gdshader":["burst","turbulence","ports","footprint"],
	"code/atmos/gas.gdshader":["turbulence","cue","flow","up"],
	"code/atmos/streak.gdshader":["pigment","exposure"],
	"code/atmos/plume.gdshader":["plume","draft","fuel","turbulence"],
	"code/atmos/spray.gdshader":["fall_rate"],
	"code/terrain/casting.gdshader":["pigment","relief","granules","winter","deposits","fracture","broken"],
	"code/terrain/pavement.gdshader":["powder","heights","deposits","detail","gravel","scree"],
	"code/terrain/ledge.gdshader":["powder","heights","deposits"],
	"code/terrain/rainwater.gdshader":["filling","pool_clock","ring0","ring5"],
	"code/terrain/skywater.gdshader":["filling","pool_clock","ring0","ring5"],
	"code/terrain/shingle.gdshader":["rut_pages","rut_index","rut_active"],
	"code/growth/litter.gdshader":["break_time","impact_time"],
	"code/growth/broken.gdshader":["split_at","foliage_tone","old_root","collapse","bed_axis","bed_slope","bed_curve","canopy","groves","rind"],
	"code/growth/leaves.gdshader":["rut_pages","rut_index","rut_active","pressed","press_map","blades","wild","transition","sprays","ribbons","rind"],
	"code/hamlet/stock.gdshader":["pigments","relief","fibre","bark","ageing","frost","powder","patina"],
	"code/terrain/surface.gdshader":["gardens","has_gardens","rut_pages","rut_index","rut_grain","rut_active","rs_forms","rs_mounds","rs_earthworks","spoil_slope","density","quality","cloudlets","clearings"],
	"code/flight/laminate.gdshader":["wear_fields","film","dichroic"],
	"code/flight/instruments.gdshader":["wear_fields","consoles","aviation_pose"],
	"code/flight/castings.gdshader":["wear_fields","enclosed","pivot"],
	"code/flight/shutter.gdshader":["wear_fields","radius","exposure","tail","variant","support_plane"],
	"code/flight/combiner.gdshader":["aviation_pose"],
	"code/flight/alloy.gdshader":["tube","lip_radius","dry_heat"],
	"code/flight/condensation.gdshader":["turbulence","lift_state"],
	"code/flight/efflux.gdshader":["turbulence","flow_state"],
	"code/flight/line.gdshader":["valve","bow","bend","chest"],
	"code/flight/rotor_shadow.gdshader":["breadth","radius","tail","support_plane"],
	"code/flight/enamel.gdshader":["wear_fields","film","relief","pinched","hot_spot"],
	"code/flight/torn.gdshader":["wear_fields","exposed","joint_mask","pinched"],
	"code/column/footprint.gdshader":["primary_z","middle_z","stance","tracked"],
	"code/column/fittings.gdshader":["patina","pickup","loss","strike2","fire_seed","grain","wear_fields","creases","sediment","arches","cab_axis"],
	"code/column/lamps.gdshader":["patina","signals","intact","cab_axis","creases","wear_fields","tree_line","cracks","strike1","grain"],
	"code/column/tread.gdshader":["movement","grain","sediment","pickup","mould","release_weight"],
	"code/column/rolling.gdshader":["primary_z","middle_z","contour","burnout","pickup","sediment","chip0","chip5","stripped"],
	"code/column/inside.gdshader":["cab_axis","creases","loss","wear_fields","strike1"],
	"code/column/cab_trim.gdshader":["grain","motion"],
	"code/column/cab_glass.gdshader":["washer","linkage","passes","panes","creases","wear_fields","glass","grain"],
	"code/column/scrap.gdshader":["scale_map","tint"],
	"code/column/finish.gdshader":["scale_map","fixed_seat","existing_wheel","washer","linkage","passes","cab_axis","panes","creases","loose","wear_fields","grain","sand_wash","pickup","sediment","arches"],
	"code/drones/shell.gdshader":["wear_fields","grain","finish"],
	"code/hamlet/parked.gdshader":["dusk","enamel","region","finishes","courtyard","frost"],
	"code/hamlet/auto_glass.gdshader":["dusk","finishes","courtyard","fractures"],
	"code/hamlet/rubble.gdshader":["deposited","buried","rs_earthworks","rs_mounds","pigments","surface_detail"],
	"code/hamlet/chip.gdshader":["released"],
	"code/hamlet/pieces.gdshader":["fractures","entry","movement","pigments","completion","released","part","variant","opening","pivot","burned","banner"],
	"code/hamlet/coping.gdshader":["canopy","groves","micro","frost"],
	"code/hamlet/interior.gdshader":["stationery","exposure","room_time","desk_light","pigments","relief"],
	"code/hamlet/sheet.gdshader":["building_id","frame_tag","room_time","fractures","finishes","courtyard"],
	"code/hamlet/chipped.gdshader":["loss0","loss1","loss2","cut_mask","viewed_frame","window_marks","window_row","fractures","entry","hinge","pigments","distress","built","demolish","fall_time","powder"],
	"code/hamlet/mortar.gdshader":["mortar","grit","pigments","relief","landings","scale_y","grimed","released","flight_row"],
	"code/hamlet/masonry.gdshader":["viewed_frame","window_marks","window_row","fractures","entry","hinge","pigments","distress","built","demolish","fall_time","powder"],
	"code/people/cloth.gdshader":["page_focus","water_marks","twill","gloves","canvas","strap_swing","boom_follow","hairline","tissue_field","follicles","irides"],
	"art/emulsion.gdshader":["iris","gain","restore_detail"],
	"code/people/costume.gdshader":["webbing","loop_a","loop_b","shirt_x","shirt_y","shirt_z","cloth_tint","marks","dye","finish","enamel","weave","thread","grain"],
	"code/fieldwork.gdshader":["work","seating","pigment","weave","thread","sawn","enamel","timber","rings","handoff","cloth_pivot","webbing"]
}

func examine(path:String):
	for entry in DirAccess.get_files_at("res://"+path):
		if not entry.ends_with(".gdshader"): continue
		var key=path+"/"+entry
		var shader=load("res://"+key)
		if not shader is Shader:
			print("FAIL resource ",key)
			failures+=1
			continue
		var names=[]
		for value in shader.get_shader_uniform_list(): names.append(value.name)
		# Instance parameters are kept separately by the rendering server.
		var probe=MeshInstance3D.new()
		probe.mesh=BoxMesh.new()
		var surface=ShaderMaterial.new()
		surface.shader=shader
		probe.material_override=surface
		for value in probe.get_property_list():
			if value.name.begins_with("instance_shader_parameters/"):
				names.append(value.name.get_file())
		for variable in NEEDED.get(key,[]):
			if variable in names: continue
			# The headless driver omits object-level parameters from enumeration.
			var declaration=RegEx.create_from_string("instance\\s+uniform\\s+\\w+\\s+"+variable+"\\b")
			if declaration.search(shader.code): continue
			print("FAIL parameter ",key," ",variable)
			failures+=1
		probe.free()
		count+=1
		print("Checked ",key," ",names.size()," inputs")
	for child in DirAccess.get_directories_at("res://"+path):
		examine(path+"/"+child)

func _initialize():
	# Screen and depth are engine inputs and intentionally absent from
	# material parameter enumeration in both headless and editor builds.
	var screen=FileAccess.get_file_as_string("res://code/atmos/screen_bank.gdshaderinc")
	if not "scene_depth : hint_depth_texture" in screen:
		print("FAIL smoke depth input")
		failures+=1
	for file in ["exhaust_flow.gdshaderinc","fumes.gdshader"]:
		var air=FileAccess.get_file_as_string("res://code/atmos/"+file)
		if not "scene_depth : hint_depth_texture" in air or (file=="fumes.gdshader" and
			not "opaque : hint_screen_texture" in air):
			print("FAIL exhaust depth or screen input ",file)
			failures+=1
	var water=FileAccess.get_file_as_string("res://code/terrain/shallow.gdshaderinc")
	for tag in ["water_depth : hint_depth_texture","water_scene : hint_screen_texture","RADIANCE=local_light"]:
		if not tag in water:
			print("FAIL rain reflection ",tag)
			failures+=1
	for path in ["code","art"]: examine(path)
	if count<28: failures+=1
	if failures==0: print("PASS ",count," game shaders parsed by Godot")
	print("END failures=",failures)
	quit(failures)
