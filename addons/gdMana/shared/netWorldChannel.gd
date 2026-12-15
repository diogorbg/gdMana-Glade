class_name NetWorldChannel extends WorldChannel

## O mapa de um jogador remoto: cada show... vira uma mensagem do NetWorld para o
## cliente dele (docs/rede.md, "O mapa e o movimento").
##   player.world = NetWorldChannel.new(netWorld, peerId)

const _To := NetWorld.ToClient

var net: NetWorld
var peerId: int
## Quantos mapas e correções (showFixPos) o cliente ainda não disse que recebeu
## (o LoadEndAck do eAthena). Até lá, os tiles que ele manda são de antes.
var arriving := 0

@warning_ignore("shadowed_variable")
func _init(net: NetWorld, peerId: int) -> void:
	self.net = net
	self.peerId = peerId

func showMap(mapId: String, cell: Vector2i, npcs: Array[Dictionary], mobs: Array[Dictionary],
		floorItems: Array[Dictionary], players: Array[Dictionary], instanceId := '') -> void:
	if net.isLinked(peerId): arriving += 1
	net.post(peerId, _To.MAP, mapId, cell, _packAll(npcs, NetWorld.NPC), _packAll(mobs, NetWorld.MOB),
		_packAll(floorItems, NetWorld.FLOOR_ITEM), _packAll(players, NetWorld.PLAYER), instanceId)

static func _packAll(list: Array[Dictionary], fields: Dictionary) -> Array:
	return list.map(NetWorld.pack.bind(fields))

func showFixPos(cell: Vector2i) -> void:
	if net.isLinked(peerId): arriving += 1
	net.post(peerId, _To.FIX_POS, cell)

func showNpc(npcId: String, enabled: bool) -> void: net.postState(peerId, _To.NPC, 1, npcId, enabled)
func showNpcTalk(npcId: String, text: String) -> void: net.post(peerId, _To.NPC_TALK, npcId, text)
func showFloorItem(info: Dictionary) -> void: net.post(peerId, _To.FLOOR_ITEM, NetWorld.pack(info, NetWorld.FLOOR_ITEM))
func hideFloorItem(floorId: int) -> void: net.post(peerId, _To.FLOOR_ITEM_GONE, floorId)

func showMob(info: Dictionary) -> void: net.post(peerId, _To.MOB, NetWorld.pack(info, NetWorld.MOB))
func showMobWalk(mobId: int, path: Array[Vector2i]) -> void: net.postState(peerId, _To.MOB_WALK, 1, mobId, path)
func showMobDeath(mobId: int) -> void: net.post(peerId, _To.MOB_DEATH, mobId)
func hideMob(mobId: int) -> void: net.post(peerId, _To.MOB_GONE, mobId)

func showPlayer(info: Dictionary) -> void: net.post(peerId, _To.PLAYER, NetWorld.pack(info, NetWorld.PLAYER))
func hidePlayer(playerName: String) -> void: net.post(peerId, _To.PLAYER_GONE, playerName)
func showPlayerMove(playerName: String, cell: Vector2i) -> void: net.postState(peerId, _To.PLAYER_MOVE, 1, playerName, cell)
func showPlayerMotion(playerName: String, point: Vector2, velocity: Vector2, angle: int) -> void:
	net.postState(peerId, _To.PLAYER_MOTION, 1, playerName, point, velocity, angle)
func showPlayerVar(playerName: String, varName: String, value: Variant) -> void:
	net.postState(peerId, _To.PLAYER_VAR, 2, playerName, varName, value)
func showPlayerEquip(playerName: String, item: int, pos: int, equipped: bool) -> void:
	net.post(peerId, _To.PLAYER_EQUIP, playerName, item, pos, equipped)
func showPlayerSit(playerName: String, sitting: bool) -> void: net.postState(peerId, _To.PLAYER_SIT, 1, playerName, sitting)
func showPlayerDeath(playerName: String) -> void: net.post(peerId, _To.PLAYER_DEATH, playerName)
func showPlayerRespawn(playerName: String) -> void: net.post(peerId, _To.PLAYER_RESPAWN, playerName)
func showPlayerForm(playerName: String, mobClass: int) -> void: net.postState(peerId, _To.PLAYER_FORM, 1, playerName, mobClass)

func showPlayerHit(playerName: String, mobId: int, damage: int, hit: Hit, delay: int) -> void:
	net.post(peerId, _To.PLAYER_HIT, playerName, mobId, damage, hit, delay)
func showMobHit(mobId: int, playerName: String, damage: int, hit: Hit, delay: int) -> void:
	net.post(peerId, _To.MOB_HIT, mobId, playerName, damage, hit, delay)
func showMobHitMob(mobId: int, targetId: int, damage: int, hit: Hit, delay: int) -> void:
	net.post(peerId, _To.MOB_HIT_MOB, mobId, targetId, damage, hit, delay)
