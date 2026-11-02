extends AgentCommand
## Where the editor is: open zone, deck, view and camera, selection, unsaved zones, issue counts,
## the last history steps.


func _init() -> void:
	id = "status"
	description = "编辑器当前状态：打开的区域、楼层、视图与相机、选中、未保存、问题数、最近的历史。先调用它了解现场。"


func run(api: AgentApi, _p: Dictionary) -> Variant:
	return api.status()
