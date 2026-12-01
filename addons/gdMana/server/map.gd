extends Node
class_name Map
## Um mapa do servidor. O nome do nó é o id do mapa (o do eAthena, ex.: '007-4'),
## e os mapas carregados são os irmãos dele (ver getMap e PlayerServer.warp).
## Os filhos são os NPCs (ScriptNode), os warps (WarpNode) e os jogadores
## (PlayerServer).

## Tamanho do tile, em pixels: a posição dos ScriptNode e WarpNode é o canto
## do tile (x * TILE_SIZE, y * TILE_SIZE).
const TILE_SIZE := 32
## Raio, em tiles, da área que o jogador "vê" em volta dele (o area_size do
## battle_athena.conf do TMW-BR). Conversar pede o NPC a até AREA_SIZE + 1
## (ver isNpcNear).
const AREA_SIZE := 14

## Um NPC do mapa foi ligado ou desligado (disableNpc/enableNpc, ou o visible
## do ScriptNode mudado direto): a deixa do cliente para mostrar ou esconder
## o NPC (no eAthena, o clif_spawnnpc e o clif_clearchar).
signal npcChanged(npcId: String, enabled: bool)

## As paredes do mapa (o .gat do eAthena; no TMW-BR, salvas pelo
## client/tmwBr/bakeTmx.gd em shared/maps/). Sem ela, nada é parede: o warp
## vai aonde o script mandar, e o moveTo aceita qualquer tile.
@export var grid: MapGrid

var npcs: Dictionary[String, ScriptRes]
## NPCs que já rodaram o _onInit, pelo npcId.
var _initialized: Dictionary[String, bool] = {}

func _ready() -> void:
	for node in get_children(true):
		if node is ScriptNode:
			var _npc: ScriptRes = (node as ScriptNode).npc
			_npc.map = self
			npcs.get_or_add(node.name, _npc)
			node.visibility_changed.connect(_npcVisibilityChanged.bind(node))
			if (node.visible): _initNpc(node.name)

func _npcVisibilityChanged(node: ScriptNode) -> void:
	npcChanged.emit(node.name, node.visible)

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

## Os NPCs que o cliente desenha (o que o clif_spawnnpc manda): os que têm
## aparência (ScriptNode.sprite >= 0), ligados ou não, na ordem dos filhos,
## cada um como {id (o npcId), name (o nome mostrado), sprite, cell, enabled}.
## Depois, o npcChanged avisa quem liga e desliga.
func npcList() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for node in get_children():
		if node is ScriptNode and node.sprite >= 0:
			out.append({'id': String(node.name), 'name': node.npc.name, 'sprite': node.sprite,
				'cell': node.cell(), 'enabled': node.visible})
	return out

## O npc_checknear do eAthena: o tile `cell` está perto o bastante do NPC para
## conversar (a até AREA_SIZE + 1 tiles, contados pela distance). O NPC sem
## aparência (ScriptNode.sprite -1, como os de classe negativa de lá) está
## sempre perto. Inexistente = não.
func isNpcNear(npcId: String, cell: Vector2i) -> bool:
	var node := get_node_or_null(npcId) as ScriptNode
	if not node: return false
	return node.sprite < 0 or distance(cell, node.cell()) <= AREA_SIZE + 1

func _npcNode(npcId: String, caller: String) -> ScriptNode:
	var node := get_node_or_null(npcId) as ScriptNode
	if not node:
		var where := ScriptRes.scriptLocation()
		push_error("%s: NPC '%s' não existe no mapa.%s" % [caller, npcId, '\n    em ' + where if where else ''])
	return node

## O tile da posição `pos` de um nó do mapa (o canto do tile, ver TILE_SIZE).
static func cellOf(pos: Vector2) -> Vector2i:
	return Vector2i((pos / TILE_SIZE).floor())

## A distância em tiles entre `a` e `b` como o eAthena conta: o maior dos dois
## eixos (o quadrado em volta; um passo na diagonal vale 1).
static func distance(a: Vector2i, b: Vector2i) -> int:
	var d := (a - b).abs()
	return maxi(d.x, d.y)

## Se o tile `cell` é parede ou fica fora do mapa (sem grid, nada é).
func isWall(cell: Vector2i) -> bool:
	return grid != null and grid.isWall(cell)

## Caminho de `from` até `to` desviando das paredes (MapGrid.findPath). Vazio
## sem grid.
func findPath(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	if grid: return grid.findPath(from, to)
	var none: Array[Vector2i] = []
	return none

## Um tile livre sorteado do mapa (o pc_randomwarp do eAthena). MapGrid.NO_CELL
## sem grid ou sem tile livre.
func randomFreeCell() -> Vector2i:
	return grid.randomFreeCell() if grid else MapGrid.NO_CELL

## O tile onde quem chega ao tile `cell` fica de fato (o pc_setpos do
## eAthena): o próprio `cell` ou, se ele é parede, fora do mapa ou o (0, 0), um
## tile livre sorteado do mapa. Sem grid (ou sem tile livre), o `cell`.
func landingCell(cell: Vector2i) -> Vector2i:
	if not grid or (cell != Vector2i.ZERO and not grid.isWall(cell)): return cell
	var free := grid.randomFreeCell()
	return cell if free == MapGrid.NO_CELL else free

## O mapa carregado `mapId` (um irmão deste com esse nome; ele mesmo, se for o
## nome dele). null = não está carregado.
func getMap(mapId: String) -> Map:
	if mapId == name: return self
	# um id com '/' ou '..' não é nome de nó: não sai procurando pela árvore
	if not mapId or mapId.validate_node_name() != mapId or not get_parent(): return null
	return get_parent().get_node_or_null(mapId) as Map

## Área de `size` tiles em volta do tile `cell`, como no eAthena: 1 = só o
## tile, 5 = dois para cada lado; num tamanho par, sobra um a mais para a
## esquerda (ou para cima). Tamanho 0 = área vazia.
static func areaAround(cell: Vector2i, size: Vector2i) -> Rect2i:
	return Rect2i(cell - size / 2, size)

## O que o jogador toca ao entrar no tile `cell`: o warp (WarpNode) ou o NPC
## com área de toque (ScriptNode.touchSize) ligado que cobre o tile, ou null.
## Se as áreas se sobrepõem, vale o primeiro filho (no eAthena, o primeiro
## carregado), e só ele.
func touchAt(cell: Vector2i) -> Node2D:
	for node in get_children():
		if (node is WarpNode or node is ScriptNode) and node.visible and node.covers(cell): return node
	return null

func createTimer(timeSec: float) -> SceneTreeTimer:
	return get_tree().create_timer(timeSec)

func listNpcs() -> void:
	print('=== Listagem de Npcs ===')
	for key in npcs.keys():
		print("'%s' '%s'%s" % [key, npcs[key].name, '' if isNpcEnabled(key) else ' (desligado)'])
	print('=== Cópias por jogador ===')
	for p in players(): p.listCopies()
