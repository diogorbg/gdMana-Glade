@tool
extends EditorPlugin

# Aba "TSV" na tela principal do editor (ao lado de 2D/3D/Script).

const TsvPanel := preload("tsvPanel.gd")
const TableImporter := preload("tableImporter.gd")

var panel: TsvPanel
var importer: TableImporter

func _enter_tree() -> void:
	importer = TableImporter.new()
	add_import_plugin(importer)
	panel = TsvPanel.new()
	EditorInterface.get_editor_main_screen().add_child(panel)
	_make_visible(false)

func _exit_tree() -> void:
	if importer:
		remove_import_plugin(importer)
		importer = null
	if panel:
		panel.queue_free()

func _has_main_screen() -> bool:
	return true

func _get_plugin_name() -> String:
	return "TSV"

func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("FileList", "EditorIcons")

# um .tsv importado (Tabela TSV, Tabela de itens...) abre aqui com o duplo
# clique no FileSystem
func _handles(object: Object) -> bool:
	return object is Resource and (object as Resource).resource_path.get_extension() == "tsv"

func _edit(object: Object) -> void:
	if panel and object is Resource:
		panel.openFromEditor((object as Resource).resource_path)

func _make_visible(visible: bool) -> void:
	if panel:
		panel.visible = visible
		if visible:
			panel.checkDisk()

# o Ctrl+S do editor e o fechar do editor passam por aqui
func _save_external_data() -> void:
	if panel:
		panel.saveFile()

func _get_unsaved_status(forScene: String) -> String:
	if panel == null or not panel.dirty or not forScene.is_empty():
		return ""
	return "Salvar as mudanças em '%s'?" % panel.path
