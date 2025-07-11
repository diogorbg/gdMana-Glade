extends Node
class_name Map

var npcs: Dictionary[String, NpcRes]

func _ready() -> void:
	for node in get_children(true):
		if node is NpcMap:
			var _npc = node.npc
			_npc.map = self
			npcs.get_or_add(node.name, _npc)
			_npc._onInit()

func getNpc(key: String) -> NpcRes:
	return npcs.get(key)

func createTimer(timeSec: float) -> SceneTreeTimer:
	return get_tree().create_timer(timeSec)

func listNpcs():
	for key in npcs.keys():
		print("'%s' '%s'" % [key, npcs[key].name])
		npcs[key].listNpcs()
