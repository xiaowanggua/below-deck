class_name CjkFont
extends RefCounted
## A simplified-Chinese fallback for the UI's system fonts. On macOS "PingFang SC" resolves to the
## PingFang family's first face (PingFang HK), which lacks simplified-only characters such as 杀;
## this fallback (a GB font) fills those in.

static var _gb: SystemFont


static func simplified() -> SystemFont:
	if _gb == null:
		_gb = SystemFont.new()
		_gb.font_names = PackedStringArray(["Hiragino Sans GB", "STHeiti", "Heiti SC", "Noto Sans CJK SC", "Source Han Sans SC", "Microsoft YaHei", "SimHei"])
		_gb.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return _gb
