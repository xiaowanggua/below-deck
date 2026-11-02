extends AgentCommand
## Runs GDScript inside the running editor. The code is the body of
##   func run(api: AgentApi, ed: MapEditor) -> Variant
## (or a whole script with its own `func run(api, ed)`). Everything it changes is one undo step;
## if it logs an error the step is rolled back unless keep_on_error is set.


func _init() -> void:
	id = "exec"
	description = "在运行中的编辑器里执行 GDScript。code 是函数体：func run(api: AgentApi, ed: MapEditor) -> Variant（也可以给完整脚本，自带 func run(api, ed)）。可用 api.add_item/set_fields/delete/paint/find/get_full/camera/screenshot/issues/log/refresh，或直接用 ed、api.doc。整段修改算一步撤销；出错默认回滚。返回值、api.log() 的输出和错误一起返回。"
	params = {
		code = {type = "string", description = "GDScript 代码（函数体，用 return 返回结果）"},
		label = {type = "string", description = "这一步在历史里的名字"},
		undo = {type = "boolean", description = "包成一步撤销（默认 true）"},
		keep_on_error = {type = "boolean", description = "出错也保留已做的修改"},
	}
	required = ["code"]


func run(api: AgentApi, p: Dictionary) -> Variant:
	var code := String(p.code)
	var src := ""
	if code.contains("func run("):
		src = code if code.strip_edges().begins_with("extends") else "extends RefCounted\n" + code
	else:
		src = "extends RefCounted\n\nfunc run(api: AgentApi, ed: MapEditor) -> Variant:\n"
		for line in code.split("\n"):
			src += "\t" + line + "\n"
		src += "\treturn null\n"
	var mark := api.logger.mark()
	var s := GDScript.new()
	s.source_code = src
	if s.reload() != OK:
		return {error = "compile failed: " + " | ".join(api.logger.errors_since(mark).map(func(l: Dictionary) -> String: return l.text))}
	var obj = s.new()
	api.out = []
	var doc := api.doc
	var started := false
	if bool(p.get("undo", true)) and not doc.is_editing():
		doc.begin(String(p.get("label", "Agent 脚本")))
		started = true
	var result: Variant = await obj.run(api, api.ed)
	var errs := api.logger.errors_since(mark).map(func(l: Dictionary) -> String: return l.text)
	var rolled := false
	if started:
		if not errs.is_empty() and not bool(p.get("keep_on_error", false)):
			doc.cancel()
			rolled = true
		elif doc.has_changes():
			doc.commit({all = true})
		else:
			doc.drop()
	elif api._dirty:
		api.refresh()
	api._dirty = false
	return {result = result, output = api.out, errors = errs, rolled_back = rolled}
