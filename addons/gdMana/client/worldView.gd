class_name WorldView extends WorldChannel

## O mapa como o cliente o vê: guarda o que o servidor mandou (WorldChannel) e
## avisa pelos sinais, que a cena usa para desenhar. Local, é o próprio canal
## do jogador; pela rede, quem recebe chama os mesmos show....
##   view = WorldView.new()
##   view.mobSpawned.connect(_mobNasceu)
##   player.world = view   # manda o mapa atual (mapEntered)
##
## Os dados são do mapa atual: no mapEntered, já são os do mapa novo. Guarda
## cópias dos dicionários: local, o mesmo vai a todos os jogadores do mapa.

## Chegou ao tile [param cell] do mapa [param mapId] (o mesmo de antes, no warp
## dentro dele). Os dados (npcs, mobs, floorItems, players) já são os de lá.
signal mapEntered(mapId: String, cell: Vector2i)
## O servidor recusou o passo do jogador: ele volta ao tile [param cell].
signal positionFixed(cell: Vector2i)
signal npcChanged(npcId: String, enabled: bool)
signal npcTalked(npcId: String, text: String)
signal floorItemAdded(info: Dictionary)
signal floorItemRemoved(floorId: int)
## Nasceu, renasceu ou chegou perto.
signal mobSpawned(info: Dictionary)
signal mobWalked(mobId: int, path: Array[Vector2i])
signal mobDied(mobId: int)
## O monstro saiu de perto, vivo. Se voltar, vem outro mobSpawned.
signal mobLeft(mobId: int)
signal playerHitMob(playerName: String, mobId: int, damage: int, hit: Hit, delay: int)
signal mobHitPlayer(mobId: int, playerName: String, damage: int, hit: Hit, delay: int)
signal mobHitMob(mobId: int, targetId: int, damage: int, hit: Hit, delay: int)
## Outro jogador entrou no mapa, chegou perto ou foi levado a outro tile.
signal playerAppeared(info: Dictionary)
## Saiu de perto, do mapa ou do jogo.
signal playerLeft(playerName: String)
signal playerMoved(playerName: String, cell: Vector2i)
## O movimento em pixels (WorldChannel.showPlayerMotion), só para o desenho.
signal playerMotionChanged(playerName: String, point: Vector2, velocity: Vector2, angle: int)
signal playerVarChanged(playerName: String, varName: String, value: Variant)
signal playerEquipChanged(playerName: String, item: int, pos: int, equipped: bool)
signal playerSitChanged(playerName: String, sitting: bool)
signal playerDied(playerName: String)
signal playerRespawned(playerName: String)
signal playerTransformChanged(playerName: String, mobClass: int)

var mapId := ''
## A cópia do mapa ('' = a pública; WorldChannel.showMap).
var instanceId := ''
## Os NPCs com aparência, pelo id: {id, name, sprite, cell, enabled}.
var npcs: Dictionary[String, Dictionary] = {}
# Dos monstros, dos itens e dos jogadores, só os que estão perto.
## Os monstros vivos, pelo id: {id, mobClass, cell, speed, path, aggressive,
## master, furious}. O cell é o do último aviso de nascer; o path, o do último caminho.
## O aggressive, o master (o dono do servo; '' = selvagem) e o furious são do gdMana: o
## servidor do TMW não manda. Já o hp, o maxHp e o attackRange, que ele manda,
## são opcionais: o gdMana não os põe.
var mobs: Dictionary[int, Dictionary] = {}
## Os itens no chão, pelo id: {id, item, amount, cell, sub}.
var floorItems: Dictionary[int, Dictionary] = {}
## Os outros jogadores, pelo nome: {name, cell, female, vars, equipment, sitting,
## dead, transformMob, point, velocity, angle}, sempre como estão agora. O cell é
## o último tile; o point, a velocity e o angle, os do último aviso do movimento
## (opcionais: o servidor que só conhece tiles não os põe).
var players: Dictionary[String, Dictionary] = {}

func showMap(newMapId: String, cell: Vector2i, npcList: Array[Dictionary], mobList: Array[Dictionary],
		floorItemList: Array[Dictionary], playerList: Array[Dictionary], newInstanceId := '') -> void:
	mapId = newMapId
	instanceId = newInstanceId
	npcs.clear()
	for info in npcList: npcs[info.id] = info.duplicate()
	mobs.clear()
	for info in mobList: mobs[info.id] = info.duplicate()
	floorItems.clear()
	for info in floorItemList: floorItems[info.id] = info.duplicate()
	players.clear()
	for info in playerList: players[info.name] = info.duplicate(true)
	mapEntered.emit(mapId, cell)

func showFixPos(cell: Vector2i) -> void: positionFixed.emit(cell)

func showNpc(npcId: String, enabled: bool) -> void:
	if npcId in npcs: npcs[npcId].enabled = enabled
	npcChanged.emit(npcId, enabled)

func showNpcTalk(npcId: String, text: String) -> void:
	npcTalked.emit(npcId, text)

func showFloorItem(info: Dictionary) -> void:
	floorItems[info.id] = info.duplicate()
	floorItemAdded.emit(info)

func hideFloorItem(floorId: int) -> void:
	floorItems.erase(floorId)
	floorItemRemoved.emit(floorId)

func showMob(info: Dictionary) -> void:
	mobs[info.id] = info.duplicate()
	mobSpawned.emit(info)

func showMobWalk(mobId: int, path: Array[Vector2i]) -> void:
	if mobId in mobs: mobs[mobId].path = path
	mobWalked.emit(mobId, path)

func showMobDeath(mobId: int) -> void:
	mobs.erase(mobId)
	mobDied.emit(mobId)

func hideMob(mobId: int) -> void:
	if mobs.erase(mobId): mobLeft.emit(mobId)

func showPlayer(info: Dictionary) -> void:
	players[info.name] = info.duplicate(true)
	playerAppeared.emit(info)

func hidePlayer(playerName: String) -> void:
	if players.erase(playerName): playerLeft.emit(playerName)

func showPlayerMove(playerName: String, cell: Vector2i) -> void:
	if playerName not in players: return
	players[playerName].merge({'cell': cell, 'point': MapGrid.centerOf(cell), 'velocity': Vector2.ZERO}, true)
	playerMoved.emit(playerName, cell)

func showPlayerMotion(playerName: String, point: Vector2, velocity: Vector2, angle: int) -> void:
	if playerName not in players: return
	players[playerName].merge({'cell': MapGrid.cellOf(point), 'point': point, 'velocity': velocity, 'angle': angle}, true)
	playerMotionChanged.emit(playerName, point, velocity, angle)

func showPlayerVar(playerName: String, varName: String, value: Variant) -> void:
	if playerName not in players: return
	players[playerName].vars[varName] = value
	playerVarChanged.emit(playerName, varName, value)

func showPlayerEquip(playerName: String, item: int, pos: int, equipped: bool) -> void:
	if playerName not in players: return
	PlayerSession.changeEquipment(players[playerName].equipment, item, pos, equipped)
	playerEquipChanged.emit(playerName, item, pos, equipped)

func showPlayerSit(playerName: String, sitting: bool) -> void:
	if _setPlayer(playerName, 'sitting', sitting): playerSitChanged.emit(playerName, sitting)

func showPlayerDeath(playerName: String) -> void:
	if _setPlayer(playerName, 'dead', true): playerDied.emit(playerName)

func showPlayerRespawn(playerName: String) -> void:
	if _setPlayer(playerName, 'dead', false): playerRespawned.emit(playerName)

func showPlayerForm(playerName: String, mobClass: int) -> void:
	if _setPlayer(playerName, 'transformMob', mobClass): playerTransformChanged.emit(playerName, mobClass)

## Devolve false (e o aviso se perde) se o jogador não está no mapa.
func _setPlayer(playerName: String, key: String, value: Variant) -> bool:
	if playerName not in players: return false
	players[playerName][key] = value
	return true

func showPlayerHit(playerName: String, mobId: int, damage: int, hit: Hit, delay: int) -> void:
	playerHitMob.emit(playerName, mobId, damage, hit, delay)

func showMobHit(mobId: int, playerName: String, damage: int, hit: Hit, delay: int) -> void:
	mobHitPlayer.emit(mobId, playerName, damage, hit, delay)

func showMobHitMob(mobId: int, targetId: int, damage: int, hit: Hit, delay: int) -> void:
	mobHitMob.emit(mobId, targetId, damage, hit, delay)
