@tool
extends EditorTranslationParserPlugin

# Extrai name e desc dos .tres de ItemRes listados em translations_pot_files.
# Outros .tres da lista não geram chaves.

func _get_recognized_extensions() -> PackedStringArray:
	return ['tres']

func _parse_file(path: String) -> Array[PackedStringArray]:
	var ret: Array[PackedStringArray] = []
	var item := ResourceLoader.load(path) as ItemRes
	if item == null:
		return ret
	var linhas := FileAccess.get_file_as_string(path).split('\n')
	ret.append(PackedStringArray([item.name, '', '', 'nome do item', linhaDe(linhas, 'name')]))
	ret.append(PackedStringArray([item.desc, '', '', 'descrição do item', linhaDe(linhas, 'desc')]))
	return ret

# confere se algum item do ItemTable ficou fora de translations_pot_files
func _customize_strings(strings: Array[PackedStringArray]) -> Array[PackedStringArray]:
	var arquivos: PackedStringArray = ProjectSettings.get_setting('internationalization/locale/translations_pot_files', [])
	for id in ItemTable.ITEMS:
		var caminho := (ItemTable.ITEMS[id] as ItemRes).resource_path
		if caminho not in arquivos:
			push_warning("item fora de translations_pot_files (sem chaves no POT): '%s'" % caminho)
	return strings

# linha (a partir de 1) da propriedade no .tres, ou '' se não achar
func linhaDe(linhas: PackedStringArray, prop: String) -> String:
	for i in linhas.size():
		if linhas[i].begins_with(prop + ' = '):
			return str(i + 1)
	return ''
