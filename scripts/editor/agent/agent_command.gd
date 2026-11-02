class_name AgentCommand
extends RefCounted
## One command of the agent bridge. Every script in scripts/editor/agent/commands/ extends this and
## is found by scanning the folder, so a new command is one new file. The bridge lists them over
## HTTP (GET /commands) and the MCP server turns each into a tool named editor_<id>.

var id := ""
var description := ""
## JSON-schema properties of the parameters: name -> {type, description, ...}.
var params := {}
var required: Array = []


## Does the work; may await (screenshots wait for frames). Return anything JSON-friendly or
## Godot values (vectors, colours...) — the bridge converts them.
func run(_api: AgentApi, _p: Dictionary) -> Variant:
	return null


func schema() -> Dictionary:
	return {name = id, description = description, params = params, required = required}
