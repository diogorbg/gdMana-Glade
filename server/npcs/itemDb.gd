@tool
class_name ItemDb extends Node

# Entrega ao gdMana os enums e a tabela de itens do jogo e as traduções dos
# scripts. É um autoload, então roda antes de qualquer mapa ou NPC.
func _init() -> void:
	Registry.setup(Enums.Quest, Enums.Item, ItemTable.ITEMS)
	# As falas dos NPCs (server/locale) e, para o getItemName(), os nomes dos
	# itens (locale, o .po do projeto).
	ScriptLang.setup(['res://server/locale', 'res://locale'])

func listItems(items: Array[Enums.Item] = []) -> void:
	#print(TranslationServer.get_tool_locale())
	#print(tr('Gold'))
	if (not items.is_empty()):
		for id in items:
			var iName = Enums.Item.find_key(id)
			var item = ItemTable.ITEMS.get(id) as ItemRes
			#print_rich("[color=#a1ffe0][%d.%s][/color]: '%s': [color=#ffeda1]'%s'[/color]" % [id, iName, item.name, item.desc])
			print_rich("[color=#a1ffe0][%d.%s][/color]: '%s': [color=#ffeda1]'%s'[/color]" % [id, iName, tr(item.name), tr(item.desc)])
	else:
		for id in ItemTable.ITEMS:
			var iName = Enums.Item.find_key(id)
			var item = ItemTable.ITEMS.get(id) as ItemRes
			#print_rich("[color=#a1ffe0][%d.%s][/color]: '%s': [color=#ffeda1]'%s'[/color]" % [id, iName, item.name, item.desc])
			print_rich("[color=#a1ffe0][%d.%s][/color]: '%s': [color=#ffeda1]'%s'[/color]" % [id, iName, tr(item.name), tr(item.desc)])

func getItem(item: Enums.Item) -> ItemRes:
	return ItemTable.ITEMS.get(item)

func getItemId(item: ItemRes) -> Enums.Item:
	return ItemTable.ITEMS.find_key(item)

func getItemTag(item: Enums.Item) -> String:
	var iName = Enums.Item.find_key(item)
	return '[item=%d.%s]' % [item, iName]
