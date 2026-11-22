@tool
class_name DB_Global extends Node

func listItems(items: Array[Const.Item] = []) -> void:
	#print(TranslationServer.get_tool_locale())
	#print(tr('Gold'))
	if (not items.is_empty()):
		for id in items:
			var iName = Const.Item.find_key(id)
			var item = DataBase.ItemData.get(id) as ItemRes
			#print_rich("[color=#a1ffe0][%d.%s][/color]: '%s': [color=#ffeda1]'%s'[/color]" % [id, iName, item.name, item.desc])
			print_rich("[color=#a1ffe0][%d.%s][/color]: '%s': [color=#ffeda1]'%s'[/color]" % [id, iName, tr(item.name), tr(item.desc)])
	else:
		for id in DataBase.ItemData:
			var iName = Const.Item.find_key(id)
			var item = DataBase.ItemData.get(id) as ItemRes
			#print_rich("[color=#a1ffe0][%d.%s][/color]: '%s': [color=#ffeda1]'%s'[/color]" % [id, iName, item.name, item.desc])
			print_rich("[color=#a1ffe0][%d.%s][/color]: '%s': [color=#ffeda1]'%s'[/color]" % [id, iName, tr(item.name), tr(item.desc)])

func getItem(item: Const.Item) -> ItemRes:
	return DataBase.ItemData.get(item)

func getItemId(item: ItemRes) -> Const.Item:
	return DataBase.ItemData.find_key(item)

func getItemTag(item: Const.Item) -> String:
	var iName = Const.Item.find_key(item)
	return '[item=%d.%s]' % [item, iName]
