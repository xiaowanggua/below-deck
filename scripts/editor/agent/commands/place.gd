extends AgentCommand
## Places one fixture (door, window, stairs, console, entry, exit) or a crew member.


func _init() -> void:
	id = "place"
	description = "放一扇门 / 窗 / 楼梯 / 控制台 / 区域入口 / 终点 / 船员（一步撤销）。cell 是 [列, 行]（行是层内行号），dir 是 [x, y] 方向；门会自动把 cell 放到房间那一侧。门可带 style（plain/watertight/frame/planks=可打破木板墙）、state、needs_hands、lamp、w/h/sill/leaf/frame/window/open_angle/hinge/auto_close；窗带 kind（rect/porthole）、w/h/sill/r；楼梯带 len/w/step/rails；终点带 to/form/reset/after_unlock；船员带 model/anim/yaw/off/patrol/role/seat/stats。放好后用 ctrl 系命令或 exec 设控制台联动。"
	params = {
		"kind": {"type": "string", "enum": ["door", "window", "stairs", "console", "entry", "exit", "crew"]},
		"layer": {"type": "integer"},
		"cell": {"type": "array", "items": {"type": "integer"}, "description": "[列, 行]"},
		"dir": {"type": "array", "items": {"type": "integer"}, "description": "[x, y]：门/窗/控制台/入口/终点/楼梯 的朝向"},
		"style": {"type": "string", "enum": ["plain", "watertight", "frame", "planks"]},
		"state": {"type": "string", "enum": ["open", "closed", "ajar", "locked"]},
		"needs_hands": {"type": "boolean"},
		"lamp": {"type": "string", "enum": ["", "on", "dying"]},
		"w": {"type": "number"}, "h": {"type": "number"}, "sill": {"type": "number"},
		"leaf": {"type": "string"}, "frame": {"type": "string"}, "window": {"type": "boolean"},
		"open_angle": {"type": "number"}, "hinge": {"type": "string", "enum": ["left", "right"]}, "auto_close": {"type": "boolean"},
		"r": {"type": "number", "description": "舷窗半径"},
		"len": {"type": "integer", "description": "楼梯格数"}, "step": {"type": "number"}, "rails": {"type": "string", "enum": ["both", "left", "right", "none"]},
		"to": {"type": "string", "description": "终点通往的区域 id"}, "form": {"type": "string", "enum": ["keep", "monster"]},
		"reset": {"type": "boolean"}, "after_unlock": {"type": "boolean"},
		"model": {"type": "string"}, "anim": {"type": "string"}, "yaw": {"type": "number"},
		"off": {"type": "array", "items": {"type": "number"}, "description": "船员在格子内的偏移 [x, z]"},
		"patrol": {"type": "array", "description": "巡逻点 [[列, 行], ...] 或 [[列, 行, 层], ...]"},
		"role": {"type": "string"}, "seat": {"type": "boolean"}, "stats": {"type": "object"},
		"opens": {"type": "array", "description": "控制台操作完成后打开的门 id"},
	}
	required = ["kind", "cell"]


func run(api: AgentApi, p: Dictionary) -> Variant:
	return api.place_fixture(String(p.kind), p)
