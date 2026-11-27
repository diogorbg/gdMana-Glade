@tool
extends EditorTranslationParserPlugin

# Extrai name e desc dos itens da tabela de itens (.tsv importado como
# ItemTableRes) listada em translations_pot_files. Outros .tsv não geram chaves.

const IMPORTER_NAME := preload("importer.gd").IMPORTER_NAME

func _get_recognized_extensions() -> PackedStringArray:
	return ['tsv']

func _parse_file(path: String) -> Array[PackedStringArray]:
	var ret: Array[PackedStringArray] = []
	var table := ResourceLoader.load(path) as ItemTableRes
	if table == null:
		return ret
	var linhas := FileAccess.get_file_as_string(path).split('\n')
	for id in table.items:
		var item := table.items[id]
		var linha := linhaDe(linhas, id)
		ret.append(PackedStringArray([item.name, '', '', 'nome do item (%s)' % item.key, linha]))
		if not item.desc.is_empty():
			ret.append(PackedStringArray([item.desc, '', '', 'descrição do item (%s)' % item.key, linha]))
	return ret

# confere se alguma tabela de itens (.tsv importado por este plugin) ficou
# fora de translations_pot_files
func _customize_strings(strings: Array[PackedStringArray]) -> Array[PackedStringArray]:
	var arquivos: PackedStringArray = ProjectSettings.get_setting('internationalization/locale/translations_pot_files', [])
	for caminho in tabelas(EditorInterface.get_resource_filesystem().get_filesystem()):
		if caminho not in arquivos:
			push_warning("tabela de itens fora de translations_pot_files (sem chaves no POT): '%s'" % caminho)
	return strings

# os .tsv da pasta (e subpastas) importados como tabela de itens
func tabelas(dir: EditorFileSystemDirectory) -> PackedStringArray:
	var ret := PackedStringArray()
	if dir == null:
		return ret
	for i in dir.get_file_count():
		var caminho := dir.get_file_path(i)
		if caminho.get_extension() == 'tsv' and importador(caminho) == IMPORTER_NAME:
			ret.append(caminho)
	for i in dir.get_subdir_count():
		ret.append_array(tabelas(dir.get_subdir(i)))
	return ret

# nome do importador gravado no .import do arquivo ('' se não tem)
func importador(caminho: String) -> String:
	var cfg := ConfigFile.new()
	if cfg.load(caminho + '.import') != OK:
		return ''
	return cfg.get_value('remap', 'importer', '')

# linha (a partir de 1) do item na tabela, ou '' se não achar
func linhaDe(linhas: PackedStringArray, id: int) -> String:
	var prefixo := '%d\t' % id
	for i in linhas.size():
		if linhas[i].begins_with(prefixo):
			return str(i + 1)
	return ''
