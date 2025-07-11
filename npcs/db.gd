@tool
extends Node
class_name DataBase

var ItemData = {
	Const.TItem.gold: preload("res://db/coins/gold.tres"),
	Const.TItem.crystallizedNectar: preload("res://db/coins/crystallizedNectar.tres"),

	Const.TItem.johanneKey: preload("res://db/johanneKey.tres"),
	Const.TItem.slimeSoap: preload("res://db/slimeSoap.tres"),
}

var NpcData = {
	Const.TNpc.npcTestes: preload("res://db/npcs/godette.tres"),
}

func listItems():
	#print(TranslationServer.get_tool_locale())
	#print(tr('Gold'))
	for id in ItemData:
		var iName = Const.TItem.find_key(id)
		var item = ItemData.get(id) as ItemRes
		#print_rich("[color=#a1ffe0][%d.%s][/color]: '%s': [color=#ffeda1]'%s'[/color]" % [id, iName, item.name, item.desc])
		print_rich("[color=#a1ffe0][%d.%s][/color]: '%s': [color=#ffeda1]'%s'[/color]" % [id, iName, tr(item.name), tr(item.desc)])
