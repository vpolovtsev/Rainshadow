extends RefCounted
# [FICTIONAL] Game instructions. Price tokens resolve against the active roster.

# Each spread fits the short edge of a 720p display without a scroll area.
const TITLES = ["First moves", "Orders", "View & time", "Base", "Spaceport", "Lighting", "Studies", "Sandbox"]
const PAGES = [
	[
		["01   Objective", "Keep a command house standing for your team. The last team with a command house wins."],
		["02   Select", "Find the people outside your base. Left-click a section, or drag a box around several formations."],
		["03   Move", "Right-click the ground inside the nearest neutral sector. Stay inside the boundary while the capture indicator fills."],
		["04   Hold ground", "Ground units extend the green front from headquarters. Aircraft cannot claim land. Sectors extend sight and command links."],
		["05   Earn credits", "Surviving commanders share income from connected land. Press I for payments, area and cut-off pockets."],
		["06   Reinforce", "Press H to find your command house. Select the barracks beside it and choose a section to train. Leave space at the exit."],
		["07   Expand", "Place another production site near held ground. The central spaceport offers a survey or a relay for your whole team."],
	],
	[
		["Left click / drag", "Select a unit or building. Drag for a group. Hold Shift to add to a selection; double-click for the same class."],
		["Right click", "Move, engage or set a rally point. With one foot section, click a rock, hedge or fence for cover from the other side."],
		["A   /   F", "Choose Advance with A or a ground order with F. Left-click the destination or right-click to cancel."],
		["X   /   Z   /   Shift Z", "X stops. Z deploys smoke with tanks or infantry. Shift + Z adds a withdrawal. A move away under fire can trigger smoke."],
		["Ctrl + 1–9", "Store the selection as a numbered group. Press its number to recall the group; press twice to follow it."],
		["G   /   Shelter", "Right-click a vacant house or finished trench with infantry. U fortifies. Press G to leave by the door or ramp."],
		["Command links", "A disconnected formation still takes orders, with a short delay. A signal carrier, radio or relay can extend coverage. Amber rings mark new contacts."],
	],
	[
		["Arrows / middle drag", "Pan across the field. Click the north-up chart to move directly to another part of the map."],
		["Wheel   /   Q · E", "Roll the wheel to change distance. Use Q and E to turn the camera; Page Up and Page Down change its tilt."],
		["Ctrl + middle drag", "Orbit the view. Camera controls work independently of the simulation rate."],
		["Space   /   H", "Click a person and press Space to follow them up close. Press Space again to release the view. H returns to the command house."],
		["P   /   Esc", "P pauses. Escape backs out. A day takes 48 minutes by default. Choose Fixed at deployment to hold the start time."],
		["F1   /   F2   /   F3", "Open this manual with F1. F2 changes the sound mix. F3 clears the instruments from the picture or brings them back."],
		["F5 / F6 / F7 / F11", "F5 opens options. F6 toggles sync. F7 switches night vision between Auto and Off. F11 toggles fullscreen."],
	],
	[
		["Construction", "Choose a structure and move its footprint over open ground near your headquarters, a held sector or friendly ground formations."],
		["R   /   Shift", "R rotates the footprint. Click to place it when valid; hold Shift for repeat placement. Escape cancels the blueprint."],
		["T   /   B", "T digs a trench. G assigns infantry, U fortifies the banks and G leaves by a ramp. B builds a bunker for extra sector presence."],
		["Production", "Select a completed producer to spend credits on new formations. Up to five orders fit in the queue, including the one in progress."],
		["Blocked exit", "A finished order waits if there is no room to leave. Move formations clear and set a rally point away from the exit."],
		["New sites", "Engineers speed nearby builds. Medics restore surviving personnel. Recovery vehicles restore ground vehicles."],
		["Section upgrades", "Select a foot section. Kit costs {kit_price} credits and improves vitality and strength. Radio costs {radio_price} and improves sight and command links."],
	],
	[
		["01   Secure", "Take the central spaceport with ground formations. Press L to open orbital operations."],
		["02   Choose", "Survey costs {survey_price} credits and improves team vision. Relay costs {relay_price} and improves team links. Pick one to start fabrication."],
		["03   Fabricate", "The works produce the project over time. Keep the port active while the order is in progress."],
		["04   Dispatch", "When the cargo is ready, choose Dispatch. Follow the freight from the works to the launch site."],
		["05   Repair", "A blocked freight lane stops the delivery. Keep {repair_price} credits in reserve to repair the lane and resume transit."],
		["06   Hold", "Contesting the port interrupts progress. If the other team takes control before launch, it inherits the project."],
		["07   Launch", "The team benefit takes effect after arrival and launch, not at purchase. Check orbital operations for the active benefit."],
	],
	[
		["F5   /   Graphics", "High and Cinematic use TAA to calm shimmer. For sharper edges, try FSR 2 or MSAA. Fast uses FXAA. All run at native resolution."],
		["O   /   Lens", "Clear keeps every distance sharp. Field uses short exposures. Cinema softens backgrounds. Fast always uses Clear."],
		["Hardware tracing", "Ray tracing powers indirect light, sun shadows and Hybrid reflections. Unavailable choices are dimmed."],
		["Indirect light", "Light picks up color as it bounces off surfaces. Try Balanced before Full to save GPU time."],
		["Sun shadows", "Trace the path of sunlight to cast shadows. Switch this off to use standard shadows instead."],
		["Reflections & fog", "Screen reflects visible surfaces. Hybrid adds nearby objects outside the view. Fog scatters light in the air."],
		["Camera motion", "Still turns off drift and motion blur. Press O in a match or model study to cycle lenses. Fast keeps your choices."],
	],
	[
		["F4   /   Model studies", "On foot, B recovers balance, D shows falls, R replays and M exits. H shows kit. In a tank, V fires, H follows the gun and Y shows tracks."],
		["Tab   /   1–4", "Tab cycles subjects. 1–4 picks a force. On wheels use L for lights, W for glass, W then C for a driver or Y for tyres. R cycles."],
		["Drag   /   Wheel", "Drag to orbit and scroll to zoom. T opens terrain. Try Single then Soil for the rim or Trees then Break for the stump."],
		["D   /   Damage", "D steps through cuts, wear or collapse. It changes the subject in Cover, Tracks and Pools, and the pace in Boots."],
		["Build   /   Fortify", "L follows a lift. Entry follows a group. Fortify adds cover. K shows wall damage. N changes walls."],
		["C  /  V  /  U  /  R", "C changes view. On vehicles use D then C for marks. R cycles them or replays. V shows broken windows. U shows a room."],
		["Space  /  F3  /  F4", "Space freezes or resumes the scene. F3 hides the panel. Press F4 or Escape to return to deployment."],
	],
	[
		["F8   /   Sandbox", "I sets up a drive test. K starts it. Y follows a delivery. Shift+Y goes straight to launch. F8 folds the tools. F3 hides the display."],
		["Place models", "Pick a card, then click open ground. R turns it. Hold Shift to repeat. Use Watch build to see the crew."],
		["Scenery", "Choose Cover for all five landscapes. Right-click a barrier with one section. Tanks crush hedge and fence sections."],
		["V   /   Select", "Click to select. Right-click to move. Space follows. Select a vehicle before firing to see a streak from that model."],
		["F   /   Fire", "Choose Light, Heavy or Ruin. Ctrl-click reaches the ground. C frames the last hit, widens, then restores the view."],
		["K   /   Period", "K freezes or plays. Period steps one frame. Shift-click in Fire freezes at impact. J and L change speed."],
		["Light   /   Reset", "F9 opens daylight. Drag to set the sun or step a minute with [ ]. P pauses to reset or leave. Right-click cancels a tool."],
	],
]
