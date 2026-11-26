extends Node
class_name Map

var npcs: Dictionary[String, ScriptRes]
## NPCs que já rodaram o _onInit, pelo npcId.
var _initialized: Dictionary[String, bool] = {}

func _ready() -> void:
	for node in get_children(true):
		if node is ScriptNode:
			var _npc: ScriptRes = (node as ScriptNode).npc
			_npc.map = self
			npcs.get_or_add(node.name, _npc)
			if (node.visible): _initNpc(node.name)

func _initNpc(npcId: String) -> void:
	_initialized[npcId] = true
	npcs[npcId]._onInit()

## `npcId` é o nome do nó ScriptNode (não o `name` do ScriptRes, que é o mostrado).
func getNpc(npcId: String) -> ScriptRes:
	return npcs.get(npcId)

## Jogadores no mapa (os filhos PlayerServer). Quantos são: players().size()
## (o getmapusers do eAthena).
func players() -> Array[PlayerServer]:
	var out: Array[PlayerServer] = []
	for node in get_children():
		if node is PlayerServer: out.append(node)
	return out

## disablenpc do eAthena: o NPC some e não começa mais conversa (nem uso de
## item, se for um script de item). Uma conversa em andamento vai até o fim.
## Usa o visible do ScriptNode, o mesmo que desliga o NPC no editor.
func disableNpc(npcId: String) -> void:
	var node := _npcNode(npcId, 'disableNpc')
	if node: node.visible = false

## enablenpc do eAthena: desfaz o disableNpc. Um NPC desligado desde o editor
## roda o _onInit agora, na primeira vez que é ligado.
func enableNpc(npcId: String) -> void:
	var node := _npcNode(npcId, 'enableNpc')
	if not node: return
	node.visible = true
	if npcId not in _initialized: _initNpc(npcId)

## O NPC está ligado (visível)? Inexistente = não.
func isNpcEnabled(npcId: String) -> bool:
	var node := get_node_or_null(npcId) as ScriptNode
	return node != null and node.visible

func _npcNode(npcId: String, caller: String) -> ScriptNode:
	var node := get_node_or_null(npcId) as ScriptNode
	if not node:
		var where := ScriptRes.scriptLocation()
		push_error("%s: NPC '%s' não existe no mapa.%s" % [caller, npcId, '\n    em ' + where if where else ''])
	return node

func createTimer(timeSec: float) -> SceneTreeTimer:
	return get_tree().create_timer(timeSec)

func listNpcs() -> void:
	print('=== Listagem de Npcs ===')
	for key in npcs.keys():
		print("'%s' '%s'%s" % [key, npcs[key].name, '' if isNpcEnabled(key) else ' (desligado)'])
	print('=== Cópias por jogador ===')
	for p in players(): p.listCopies()
