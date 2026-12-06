@tool
extends EditorImportPlugin

# Importa um .tsv qualquer como TsvTable (o cabeçalho, as linhas e os
# comentários). É o importador padrão dos .tsv novos (prioridade maior que a
# do de itens do gdManaTools); o items.tsv continua com o dele, porque o
# .import dele já diz qual usar. Importado, o .tsv abre na aba TSV com o
# duplo clique no FileSystem (o "Manter arquivo" não deixa: a Godot recusa
# antes de perguntar aos plugins).
# Com a opção enum_script, gera também um script com um enum: o nome de cada
# linha (coluna enum_key) = o número dela (coluna enum_value).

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

func _can_import_threaded() -> bool:
	return false # pode gravar o script do enum

func _get_preset_count() -> int:
	return 1

func _get_preset_name(_presetIndex: int) -> String:
	return "Padrão"

func _get_import_options(_path: String, _presetIndex: int) -> Array[Dictionary]:
	return [
		{name = "enum_script", default_value = "", property_hint = PROPERTY_HINT_SAVE_FILE, hint_string = "*.gd"},
		{name = "enum_name", default_value = ""},
		{name = "enum_key", default_value = "key"},
		{name = "enum_value", default_value = "id"},
	]

func _get_option_visibility(_path: String, _optionName: StringName, _options: Dictionary) -> bool:
	return true

func _import(sourceFile: String, savePath: String, options: Dictionary, _platformVariants: Array[String], _genFiles: Array[String]) -> Error:
	var data := TsvData.new()
	var err := data.loadFile(sourceFile)
	if err != OK:
		push_error("tsvEditor: não deu para ler '%s' (%s)" % [sourceFile, error_string(err)])
		return err
	var enumPath: String = options.get("enum_script", "")
	if not enumPath.is_empty():
		var errors := PackedStringArray()
		var text := enumSource(data, sourceFile, options, errors)
		if not errors.is_empty():
			for e in errors:
				push_error(e)
			push_error("tsvEditor: %s não foi importado (%d erro(s))" % [sourceFile, errors.size()])
			return ERR_PARSE_ERROR
		err = writeEnum(enumPath, text)
		if err != OK:
			return err
	var table := TsvTable.new()
	table.header = data.header
	table.rows = data.rows
	table.comments = data.comments
	return ResourceSaver.save(table, "%s.%s" % [savePath, _get_save_extension()])

## texto do script com o enum (na ordem do arquivo). Os problemas vão para
## [param errors], com arquivo:linha.
static func enumSource(data: TsvData, sourcePath: String, options: Dictionary, errors: PackedStringArray) -> String:
	var enumName: String = options.get("enum_name", "")
	var keyCol := data.header.find(options.get("enum_key", "key"))
	var valueCol := data.header.find(options.get("enum_value", "id"))
	var file := sourcePath.get_file()
	if not enumName.is_valid_ascii_identifier():
		errors.append("%s: enum_name '%s' não serve de nome de enum" % [file, enumName])
	for opt in ["enum_key", "enum_value"]:
		if data.header.find(options.get(opt, "")) < 0:
			errors.append("%s: falta a coluna '%s' do enum (%s)" % [file, options.get(opt, ""), opt])
	if not errors.is_empty():
		return ""
	var out := "# Gerado pelo importador a partir de %s. Não edite: mude a tabela.\n\nenum %s {\n" % [sourcePath, enumName]
	var keyLine := {}
	var valueLine := {}
	for i in data.rows.size():
		var row := data.rows[i]
		var line := data.lineOf(i)
		var key := row[keyCol].strip_edges() if keyCol < row.size() else ""
		var value := row[valueCol].strip_edges() if valueCol < row.size() else ""
		if not key.is_valid_ascii_identifier():
			errors.append("%s:%d: '%s' não serve de nome no enum (letras, números e _, sem começar por número)" % [file, line, key])
		elif keyLine.has(key):
			errors.append("%s:%d: '%s' repetido (já está na linha %d)" % [file, line, key, keyLine[key]])
		if not value.is_valid_int():
			errors.append("%s:%d: '%s' não é um número inteiro" % [file, line, value])
		elif valueLine.has(int(value)):
			errors.append("%s:%d: %s repetido (já está na linha %d)" % [file, line, value, valueLine[int(value)]])
		keyLine[key] = line
		valueLine[int(value)] = line
		out += "\t%s = %d,\n" % [key, int(value)]
	return out + "}\n"

## grava o script do enum, só se mudou (não mexe no git nem recarrega à toa)
static func writeEnum(path: String, text: String) -> Error:
	if FileAccess.file_exists(path) and FileAccess.get_file_as_string(path) == text:
		return OK
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		var err := FileAccess.get_open_error()
		push_error("tsvEditor: não deu para gravar '%s' (%s)" % [path, error_string(err)])
		return err
	f.store_string(text)
	f.close()
	print("tsvEditor: %s atualizado" % path)
	refreshScript.call_deferred(path)
	return OK

# o editor relê o script gerado (os scripts passam a ver os nomes novos)
static func refreshScript(path: String) -> void:
	EditorInterface.get_resource_filesystem().update_file(path)
	var s := ResourceLoader.get_cached_ref(path) as GDScript
	if s:
		s.source_code = FileAccess.get_file_as_string(path)
		s.reload(true)
