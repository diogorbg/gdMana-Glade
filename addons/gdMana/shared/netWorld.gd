class_name NetWorld extends NetModule

## O módulo Movimento da rede: leva o WorldChannel do servidor ao cliente (o
## mapa, os seres, por onde andam e os golpes). Um nó só para todos os
## jogadores, o mesmo nos dois lados (docs/rede.md, "O mapa e o movimento").
##
## Servidor: cada jogador vê pelo NetWorldChannel dele.
##   state.register(peer, LocalSession.new(p), NetWorldChannel.new(netWorld, peer), NetChannel.new(dialog, peer))
## Cliente: o `world` recebe os mesmos show... (a NetSession o põe).

## Cliente: o servidor pôs o jogador num tile (o mapa inteiro ou o showFixPos),
## e o `world` já o recebeu.
signal placed

## O canal do ENet.
const CHANNEL := 6

# Os números vão pela rede: não reaproveite nem mude os que existem.
enum ToClient {
	MAP = 1, NPC = 2, NPC_TALK = 3, FLOOR_ITEM = 4, FLOOR_ITEM_GONE = 5, MOB = 6, MOB_WALK = 7, MOB_DEATH = 8,
	PLAYER = 9, PLAYER_GONE = 10, PLAYER_MOVE = 11, PLAYER_VAR = 12, PLAYER_EQUIP = 13, PLAYER_SIT = 14,
	PLAYER_DEATH = 15, PLAYER_RESPAWN = 16, PLAYER_FORM = 17, PLAYER_HIT = 18, MOB_HIT = 19, MOB_HIT_MOB = 20,
	PLAYER_MOTION = 21, FIX_POS = 22, MOB_GONE = 23,
}

const _TO_CLIENT: Dictionary[int, Array] = {
	# mapa, tile de chegada, NPCs, monstros, itens no chão, jogadores (cada um, um
	# pack), instância
	ToClient.MAP: [TYPE_STRING, TYPE_VECTOR2I, TYPE_ARRAY, TYPE_ARRAY, TYPE_ARRAY, TYPE_ARRAY, TYPE_STRING],
	ToClient.NPC: [TYPE_STRING, TYPE_BOOL], # npcId, ligado
	ToClient.NPC_TALK: [TYPE_STRING, TYPE_STRING], # npcId, texto
	ToClient.FLOOR_ITEM: [TYPE_ARRAY], # pack
	ToClient.FLOOR_ITEM_GONE: [TYPE_INT], # floorId
	ToClient.MOB: [TYPE_ARRAY], # pack
	ToClient.MOB_WALK: [TYPE_INT, TYPE_ARRAY], # mobId, tiles
	ToClient.MOB_DEATH: [TYPE_INT], # mobId
	ToClient.MOB_GONE: [TYPE_INT], # mobId
	ToClient.PLAYER: [TYPE_ARRAY], # pack
	ToClient.PLAYER_GONE: [TYPE_STRING], # daqui em diante, o jogador vai pelo nome
	ToClient.PLAYER_MOVE: [TYPE_STRING, TYPE_VECTOR2I],
	ToClient.PLAYER_VAR: [TYPE_STRING, TYPE_STRING, ANY], # nome, variável, valor
	ToClient.PLAYER_EQUIP: [TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_BOOL], # nome, item, posições, equipado
	ToClient.PLAYER_SIT: [TYPE_STRING, TYPE_BOOL],
	ToClient.PLAYER_DEATH: [TYPE_STRING],
	ToClient.PLAYER_RESPAWN: [TYPE_STRING],
	ToClient.PLAYER_FORM: [TYPE_STRING, TYPE_INT], # nome, classe do monstro
	ToClient.PLAYER_HIT: [TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT], # nome, mobId, dano, Hit, ms
	ToClient.MOB_HIT: [TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_INT], # mobId, nome, dano, Hit, ms
	ToClient.MOB_HIT_MOB: [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT], # mobId, alvo, dano, Hit, ms
	ToClient.PLAYER_MOTION: [TYPE_STRING, TYPE_VECTOR2, TYPE_VECTOR2, TYPE_INT], # nome, ponto, velocidade, graus
	ToClient.FIX_POS: [TYPE_VECTOR2I],
}
## Os que podem se perder: a vida e a morte de verdade vêm à parte.
const _HITS: Array[int] = [ToClient.PLAYER_HIT, ToClient.MOB_HIT, ToClient.MOB_HIT_MOB]

# Os dicionários do Map vão só com os valores, na ordem daqui (o valor é um
# exemplo do tipo). Campo novo entra no fim.
const _CELLS: Array[Vector2i] = []
const _VARS: Dictionary[String, Variant] = {}
const _EQUIPMENT: Dictionary[int, int] = {}
const NPC := {'id': '', 'name': '', 'sprite': 0, 'cell': Vector2i.ZERO, 'enabled': true}
const MOB := {'id': 0, 'mobClass': 0, 'cell': Vector2i.ZERO, 'speed': 0, 'path': _CELLS, 'aggressive': false, 'master': '',
	'furious': false}
const FLOOR_ITEM := {'id': 0, 'item': 0, 'amount': 0, 'cell': Vector2i.ZERO, 'sub': Vector2i.ZERO}
const PLAYER := {'name': '', 'cell': Vector2i.ZERO, 'female': false, 'vars': _VARS, 'equipment': _EQUIPMENT,
	'sitting': false, 'dead': false, 'transformMob': 0, 'point': Vector2.ZERO, 'velocity': Vector2.ZERO, 'angle': 0}

## Cliente: quem recebe o mapa. Com null, o que chega fica guardado para ele: o
## canal é outro, e o mapa pode chegar antes do estado do jogador.
var world: WorldChannel:
	set(value):
		world = value
		if not world: return
		var early := _early
		_early = []
		for m: Array in early: _apply(m)
var _early: Array[Array] = []

## Os valores do [param info], na ordem dos [param fields] (NPC, MOB...).
static func pack(info: Dictionary, fields: Dictionary) -> Array:
	return fields.keys().map(func(key: String) -> Variant: return info[key])

## O contrário do pack. Vazio se falta algum ou o tipo é outro.
static func unpack(values: Variant, fields: Dictionary) -> Dictionary:
	var out := {}
	if values is not Array or values.size() < fields.size(): return out
	for key: String in fields:
		var value: Variant = values[out.size()]
		if not _sameType(value, fields[key]): return {}
		out[key] = value
	return out

static func unpackAll(list: Array, fields: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for values: Variant in list:
		var info := unpack(values, fields)
		if info: out.append(info)
	return out

static func _sameType(value: Variant, sample: Variant) -> bool:
	if typeof(value) != typeof(sample): return false
	return value.is_same_typed(sample) if sample is Array or sample is Dictionary else true

func _apply(m: Array) -> void:
	match m[0]:
		ToClient.MAP:
			world.showMap(m[1], m[2], unpackAll(m[3], NPC), unpackAll(m[4], MOB), unpackAll(m[5], FLOOR_ITEM), unpackAll(m[6], PLAYER), m[7])
			placed.emit()
		ToClient.FIX_POS:
			world.showFixPos(m[1])
			placed.emit()
		ToClient.NPC: world.showNpc(m[1], m[2])
		ToClient.NPC_TALK: world.showNpcTalk(m[1], m[2])
		ToClient.FLOOR_ITEM:
			var info := unpack(m[1], FLOOR_ITEM)
			if info: world.showFloorItem(info)
		ToClient.FLOOR_ITEM_GONE: world.hideFloorItem(m[1])
		ToClient.MOB:
			var info := unpack(m[1], MOB)
			if info: world.showMob(info)
		ToClient.MOB_WALK:
			if _sameType(m[2], _CELLS): world.showMobWalk(m[1], m[2])
		ToClient.MOB_DEATH: world.showMobDeath(m[1])
		ToClient.MOB_GONE: world.hideMob(m[1])
		ToClient.PLAYER:
			var info := unpack(m[1], PLAYER)
			if info: world.showPlayer(info)
		ToClient.PLAYER_GONE: world.hidePlayer(m[1])
		ToClient.PLAYER_MOVE: world.showPlayerMove(m[1], m[2])
		ToClient.PLAYER_MOTION: world.showPlayerMotion(m[1], m[2], m[3], m[4])
		ToClient.PLAYER_VAR: world.showPlayerVar(m[1], m[2], m[3])
		ToClient.PLAYER_EQUIP: world.showPlayerEquip(m[1], m[2], m[3], m[4])
		ToClient.PLAYER_SIT: world.showPlayerSit(m[1], m[2])
		ToClient.PLAYER_DEATH: world.showPlayerDeath(m[1])
		ToClient.PLAYER_RESPAWN: world.showPlayerRespawn(m[1])
		ToClient.PLAYER_FORM: world.showPlayerForm(m[1], m[2])
		ToClient.PLAYER_HIT: world.showPlayerHit(m[1], m[2], m[3], m[4], m[5])
		ToClient.MOB_HIT: world.showMobHit(m[1], m[2], m[3], m[4], m[5])
		ToClient.MOB_HIT_MOB: world.showMobHitMob(m[1], m[2], m[3], m[4], m[5])

# --- RPCs -----------------------------------------------------------------
# As duas no mesmo canal: o ENet não entrega um golpe depois do que saiu depois
# dele (a morte, o mapa novo), e sim o descarta.

## Só com golpes, a fila pode se perder. Com mais alguma coisa, vai toda junta,
## na ordem.
func _transmit(peer: int, messages: Array) -> void:
	if messages.all(func(m: Array) -> bool: return m[0] in _HITS): _hitsFromServer.rpc_id(peer, messages)
	else: _fromServer.rpc_id(peer, messages)

@rpc('authority', 'call_remote', 'reliable', CHANNEL)
func _fromServer(messages: Array) -> void:
	for m: Variant in messages:
		if not isValid(m, _TO_CLIENT): continue
		if world: _apply(m)
		else: _early.append(m)

@rpc('authority', 'call_remote', 'unreliable_ordered', CHANNEL)
func _hitsFromServer(messages: Array) -> void:
	_fromServer(messages)
