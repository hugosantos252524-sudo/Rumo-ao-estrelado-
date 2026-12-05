@tool
extends EditorPlugin
## Registra o plugin Android "RAENotify" no export (Godot 4.3, plugins v2).
## Só tem efeito com "Use Gradle Build" ligado no preset Android e o AAR em bin/.

var _exp: EditorExportPlugin

func _enter_tree() -> void:
	_exp = RAENotifyExport.new()
	add_export_plugin(_exp)

func _exit_tree() -> void:
	remove_export_plugin(_exp)
	_exp = null

class RAENotifyExport extends EditorExportPlugin:
	const AAR := "rae_notify/bin/rae_notify-release.aar"
	func _get_name() -> String: return "RAENotify"
	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid
	func _get_android_libraries(platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		if not FileAccess.file_exists("res://addons/" + AAR): return PackedStringArray()
		return PackedStringArray([AAR])
