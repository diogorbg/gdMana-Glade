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
## dentro dele). Os dados (npcs, mobs, floorItems) já são os de lá.
signal mapEntered(mapId: String, cell: Vector2i)
signal npcChanged(npcId: String, enabled: bool)
signal npcTalked(npcId: String, text: String)
signal floorItemAdded(info: Dictionary)
signal floorItemRemoved(floorId: int)
## Nasceu ou renasceu.
signal mobSpawned(info: Dictionary)
signal mobWalked(mobId: int, path: Array[Vector2i])
signal mobDied(mobId: int)
signal playerHitMob(playerName: String, mobId: int, damage: int, hit: Hit, delay: int)
signal mobHitPlayer(mobId: int, playerName: String, damage: int, hit: Hit, delay: int)
signal mobHitMob(mobId: int, targetId: int, damage: int, hit: Hit, delay: int)

var mapId := ''
## Os NPCs com aparência, pelo id: {id, name, sprite, cell, enabled}.
var npcs: Dictionary[String, Dictionary] = {}
## Os monstros vivos, pelo id: {id, mobClass, cell, speed, path, aggressive,
## master}. O cell é o do último aviso de nascer; o path, o do último caminho.
## O aggressive e o master (o dono do servo; '' = selvagem) são do gdMana: o
## servidor do TMW não manda. Já o hp, o maxHp e o attackRange, que ele manda,
## são opcionais: o gdMana não os põe.
var mobs: Dictionary[int, Dictionary] = {}
## Os itens no chão, pelo id: {id, item, amount, cell, sub}.
var floorItems: Dictionary[int, Dictionary] = {}

func showMap(newMapId: String, cell: Vector2i, npcList: Array[Dictionary], mobList: Array[Dictionary],
		floorItemList: Array[Dictionary]) -> void:
	mapId = newMapId
	npcs.clear()
	for info in npcList: npcs[info.id] = info.duplicate()
	mobs.clear()
	for info in mobList: mobs[info.id] = info.duplicate()
	floorItems.clear()
	for info in floorItemList: floorItems[info.id] = info.duplicate()
	mapEntered.emit(mapId, cell)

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

func showPlayerHit(playerName: String, mobId: int, damage: int, hit: Hit, delay: int) -> void:
	playerHitMob.emit(playerName, mobId, damage, hit, delay)

func showMobHit(mobId: int, playerName: String, damage: int, hit: Hit, delay: int) -> void:
	mobHitPlayer.emit(mobId, playerName, damage, hit, delay)

func showMobHitMob(mobId: int, targetId: int, damage: int, hit: Hit, delay: int) -> void:
	mobHitMob.emit(mobId, targetId, damage, hit, delay)
