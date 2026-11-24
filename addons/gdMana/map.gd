extends Node
class_name Map

var npcs: Dictionary[String, ScriptRes]

func _ready() -> void:
	for node in get_children(true):
		if node is ScriptNode:
			var _npc: ScriptRes = (node as ScriptNode).npc
			_npc.map = self
			npcs.get_or_add(node.name, _npc)
			if (node.visible):
				_npc._onInit()

## `npcId` é o nome do nó ScriptNode (não o `name` do ScriptRes, que é o mostrado).
func getNpc(npcId: String) -> ScriptRes:
	return npcs.get(npcId)

func createTimer(timeSec: float) -> SceneTreeTimer:
	return get_tree().create_timer(timeSec)

func listNpcs() -> void:
	print('=== Listagem de Npcs ===')
	for key in npcs.keys():
		print("'%s' '%s'" % [key, npcs[key].name])
	print('=== Cópias por jogador ===')
	for node in get_children():
		if node is PlayerServer: (node as PlayerServer).listCopias()
