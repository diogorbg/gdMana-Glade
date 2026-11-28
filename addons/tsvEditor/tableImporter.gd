@tool
extends EditorImportPlugin

# Importa um .tsv qualquer como TsvTable (o cabeçalho, as linhas e os
# comentários). É o importador padrão dos .tsv novos (prioridade maior que a
# do de itens do gdManaTools); o items.tsv continua com o dele, porque o
# .import dele já diz qual usar. Importado, o .tsv abre na aba TSV com o
# duplo clique no FileSystem (o "Manter arquivo" não deixa: a Godot recusa
# antes de perguntar aos plugins).

const TsvData := preload("tsvData.gd")
const IMPORTER_NAME := "tsveditor.table"

func _get_importer_name() -> String:
	return IMPORTER_NAME

func _get_visible_name() -> String:
	return "Tabela TSV"

func _get_recognized_extensions() -> PackedStringArray:
	return ["tsv"]

func _get_save_extension() -> String:
	return "res"

func _get_resource_type() -> String:
	return "Resource"

func _get_priority() -> float:
	return 2.0

func _get_import_order() -> int:
	return 0

func _get_format_version() -> int:
	return 1

func _get_preset_count() -> int:
	return 1

func _get_preset_name(_presetIndex: int) -> String:
	return "Padrão"

func _get_import_options(_path: String, _presetIndex: int) -> Array[Dictionary]:
	return []

func _get_option_visibility(_path: String, _optionName: StringName, _options: Dictionary) -> bool:
	return true

func _import(sourceFile: String, savePath: String, _options: Dictionary, _platformVariants: Array[String], _genFiles: Array[String]) -> Error:
	var data := TsvData.new()
	var err := data.loadFile(sourceFile)
	if err != OK:
		push_error("tsvEditor: não deu para ler '%s' (%s)" % [sourceFile, error_string(err)])
		return err
	var table := TsvTable.new()
	table.header = data.header
	table.rows = data.rows
	table.comments = data.comments
	return ResourceSaver.save(table, "%s.%s" % [savePath, _get_save_extension()])
