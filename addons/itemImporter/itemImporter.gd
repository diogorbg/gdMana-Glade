@tool
extends EditorPlugin

# Importador da tabela de itens (.tsv → ItemTableRes + enum) e extrator das
# chaves de tradução dela para o POT.

var importer: EditorImportPlugin
var itemParser: EditorTranslationParserPlugin

func _enter_tree() -> void:
	importer = preload("importer.gd").new()
	add_import_plugin(importer)
	itemParser = preload("itemParser.gd").new()
	add_translation_parser_plugin(itemParser)

func _exit_tree() -> void:
	remove_import_plugin(importer)
	importer = null
	remove_translation_parser_plugin(itemParser)
	itemParser = null
