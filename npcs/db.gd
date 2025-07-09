@tool
extends Const
class_name DataBase

var ItemData = {
	Item.gold: preload("res://db/coins/gold.tres"),
	Item.crystallizedNectar: preload("res://db/coins/crystallizedNectar.tres"),

	Item.johanneKey: preload("res://db/johanneKey.tres"),
	Item.slimeSoap: preload("res://db/slimeSoap.tres"),
}

func listItems():
	#print(TranslationServer.get_tool_locale())
	#print(tr('Gold'))
	for id in ItemData:
		var iName = Item.find_key(id)
		var item = ItemData.get(id) as ItemRes
		#print_rich("[color=#a1ffe0][%d.%s][/color]: '%s': [color=#ffeda1]'%s'[/color]" % [id, iName, item.name, item.desc])
		print_rich("[color=#a1ffe0][%d.%s][/color]: '%s': [color=#ffeda1]'%s'[/color]" % [id, iName, tr(item.name), tr(item.desc)])
