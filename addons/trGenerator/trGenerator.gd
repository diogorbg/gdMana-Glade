@tool
extends EditorPlugin

var itemParser: EditorTranslationParserPlugin

func _enter_tree():
	itemParser = preload('itemParser.gd').new()
	add_translation_parser_plugin(itemParser)

func _exit_tree():
	remove_translation_parser_plugin(itemParser)
	itemParser = null
