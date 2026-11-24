@tool
extends EditorPlugin

const nameMenuItem = 'Localization/Listar Itens'

var itemParser: EditorTranslationParserPlugin

func _enter_tree():
	add_tool_menu_item(nameMenuItem, listItems)
	itemParser = preload('itemParser.gd').new()
	add_translation_parser_plugin(itemParser)

func _exit_tree():
	remove_tool_menu_item(nameMenuItem)
	remove_translation_parser_plugin(itemParser)
	itemParser = null

func listItems(): db.listItems()
