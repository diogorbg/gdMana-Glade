@tool
extends EditorImportPlugin

# Importa um .tsv de itens como ItemTableRes e gera o script com o enum das
# keys (opção enum_script; vazio = não gera). Com erro na tabela, a importação
# falha e os erros aparecem na saída, com arquivo:linha.

const TsvData := preload("res://addons/tsvEditor/tsvData.gd")
const ItemTsv := preload("itemTsv.gd")
const TableImporter := preload("res://addons/tsvEditor/tableImporter.gd")
const IMPORTER_NAME := "gdmana.item_table"

func _get_importer_name() -> String:
	return IMPORTER_NAME

func _get_visible_name() -> String:
	return "Tabela de itens"

func _get_recognized_extensions() -> PackedStringArray:
	return ["tsv"]

func _get_save_extension() -> String:
	return "res"

func _get_resource_type() -> String:
	return "Resource"

func _get_priority() -> float:
	return 1.0

func _get_import_order() -> int:
	return 0

func _get_format_version() -> int:
	return 4 # 4: stack e o tipo COIN

func _can_import_threaded() -> bool:
	return false # grava o script do enum

func _get_preset_count() -> int:
	return 1

func _get_preset_name(_presetIndex: int) -> String:
	return "Padrão"

func _get_import_options(_path: String, _presetIndex: int) -> Array[Dictionary]:
	return [
		{name = "enum_script", default_value = "res://server-data/db/itemIds.gd", property_hint = PROPERTY_HINT_SAVE_FILE, hint_string = "*.gd"},
		{name = "enum_name", default_value = "Item"},
	]

func _get_option_visibility(_path: String, _optionName: StringName, _options: Dictionary) -> bool:
	return true

func _import(sourceFile: String, savePath: String, options: Dictionary, _platformVariants: Array[String], _genFiles: Array[String]) -> Error:
	var data := TsvData.new()
	var err := data.loadFile(sourceFile)
	if err != OK:
		push_error("gdManaTools:não deu para ler '%s' (%s)" % [sourceFile, error_string(err)])
		return err
	var conv := ItemTsv.new()
	var table := conv.convert(data, sourceFile)
	for w in conv.warnings:
		push_warning(w)
	if table == null:
		for e in conv.errors:
			push_error(e)
		push_error("gdManaTools:%s não foi importado (%d erro(s))" % [sourceFile, conv.errors.size()])
		return ERR_PARSE_ERROR
	var enumPath: String = options.get("enum_script", "")
	if not enumPath.is_empty():
		err = TableImporter.writeEnum(enumPath, conv.enumSource(table, options.get("enum_name", "Item"), sourceFile))
		if err != OK:
			return err
	return ResourceSaver.save(table, "%s.%s" % [savePath, _get_save_extension()])
