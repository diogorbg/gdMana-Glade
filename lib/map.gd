extends Node
class_name Map

var npcs: Dictionary[String, NpcRes]

func listNpcs():
	for key in npcs.keys():
		print("'%s' '%s'" % [key, npcs[key].name])
		npcs[key].listNpcs()
