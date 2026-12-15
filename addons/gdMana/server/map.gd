extends Node
class_name Map
## Um mapa do servidor. O nome do nó é o id do mapa (o do eAthena, ex.: '007-4')
## ou, numa instância, o id e o da instância ('007-4#12'; ver mapId e
## instanceId). Os mapas carregados são os irmãos dele (ver getMap e
## PlayerServer.warp).
## Os filhos são os NPCs (ScriptNode), os warps (WarpNode), os spawns
## (MobSpawnNode), os monstros (Mob, criados no _ready) e os jogadores
## (PlayerServer). Os itens no chão são dados do mapa (floorItems), e não nós.

## Separa, no nome do nó, o id do mapa do da instância (o '@' não vale em nome de nó).
const INSTANCE_MARK := '#'
## Tamanho do tile, em pixels: a posição dos ScriptNode e WarpNode é o canto
## do tile (x * TILE_SIZE, y * TILE_SIZE).
const TILE_SIZE := MapGrid.TILE_SIZE
## Raio, em tiles, da área que o jogador "vê" em volta dele (o area_size do
## battle_athena.conf do TMW-BR). Conversar pede o NPC a até AREA_SIZE + 1
## (ver isNpcNear).
const AREA_SIZE := MapGrid.AREA_SIZE
## Quanto tempo o item fica no chão, em ms (o flooritem_lifetime do
## battle_athena.conf do TMW-BR).
const FLOOR_ITEM_LIFETIME := 120000
## A vez de cada dono do item no chão, em ms depois de cair: o
## item_first_get_time e, somados, o item_second_get_time e o
## item_third_get_time (15, 10 e 5 s, do battle_athena.conf do TMW-BR).
const FLOOR_ITEM_PROTECTION: Array[int] = [15000, 25000, 30000]
## O dono a mais disso, em tiles, não segura o item (o drop_pickup_safety_zone,
## o padrão do battle.c; o TMW-BR não muda).
const PICKUP_SAFETY_ZONE := 20
## O summon: os servos nascem a até SUMMON_RADIUS tiles do dono (o rbox do
## summon_spell do magic.conf) e duram SUMMON_TIME ms sem tempo dito (o do Hercules).
const SUMMON_RADIUS := 2
const SUMMON_TIME := 60000
## O ms do summon para o servo que não some com o tempo (o companheiro).
const FOREVER := -1
## O furious: nasce a até FURIOUS_RADIUS tiles do alvo (e a no mínimo 2 a menos)
## e dura FURIOUS_TIME ms.
const FURIOUS_RADIUS := 7
const FURIOUS_TIME := 120000

# Os sinais são para o servidor. Cada um também vai aos jogadores que estão perto
# pelo WorldChannel deles (ver _init), que é por onde o cliente fica sabendo.

## Um NPC do mapa foi ligado ou desligado (disableNpc/enableNpc, ou o visible
## do ScriptNode mudado direto; no eAthena, o clif_spawnnpc e o clif_clearchar).
signal npcChanged(npcId: String, enabled: bool)
## Um NPC do mapa falou sobre a cabeça (npcTalk; o clif_message do eAthena).
signal npcTalked(npcId: String, text: String)
## Um item caiu no chão (o clif_dropflooritem do eAthena). [param info] é o do
## floorItemList.
signal floorItemAdded(info: Dictionary)
## Um item saiu do chão: [param taker] pegou (o clif_takeitem) ou, com null, ele
## sumiu (o fim do FLOOR_ITEM_LIFETIME ou o clearFloorItem; o clif_clearflooritem).
signal floorItemRemoved(floorId: int, taker: PlayerServer)
## Os monstros (docs/combate.md, "O que o cliente sabe"). [param info] é o do
## mobList.
signal mobSpawned(info: Dictionary)
signal mobWalked(mobId: int, path: Array[Vector2i])
signal mobDied(mobId: int)
## Os golpes (o clif_damage). [param delay] é o adelay de quem golpeou, em ms.
signal playerHitMob(player: PlayerServer, mobId: int, damage: int, hit: Battle.Hit, delay: int)
signal mobHitPlayer(mobId: int, player: PlayerServer, damage: int, hit: Battle.Hit, delay: int)
## O golpe do servo (Mob.master) em outro monstro.
signal mobHitMob(mobId: int, targetId: int, damage: int, hit: Battle.Hit, delay: int)
## Um jogador entrou no mapa (no jogo ou pelo warp), ou o warp o levou a outro
## tile deste mesmo mapa (o clif_spawnpc). O resto do que ele faz (andar,
## equipar, sentar...) são os sinais dele mesmo (ver _watchPlayer).
signal playerEntered(player: PlayerServer)
## Um jogador saiu do mapa ou do jogo (o clif_clearchar).
signal playerLeft(player: PlayerServer)

## As paredes do mapa (o .gat do eAthena; no TMW-BR, salvas pelo
## addons/manaGlade/bakeTmx.gd). Sem ela, nada é parede: o warp vai aonde o
## script mandar, e o moveTo aceita qualquer tile vizinho.
@export var grid: MapGrid

## O id do mapa: o que o cliente recebe para achar os arquivos, o mesmo em todas
## as cópias. O nome do nó é o id desta cópia.
var mapId: String:
	get: return String(name).get_slice(INSTANCE_MARK, 0)
## A instância desta cópia ('' = o mapa público).
var instanceId: String:
	get: return String(name).substr(mapId.length() + 1)
## A instância desta cópia, se foi o createInstance que a fez (null = o mapa público).
var instance: MapInstance

var npcs: Dictionary[String, ScriptRes]
## NPCs que já rodaram o _onInit, pelo npcId.
var _initialized: Dictionary[String, bool] = {}

## Um item no chão (o flooritem_data do eAthena).
class FloorItem extends RefCounted:
	## O id no servidor (único entre os mapas, como o bl.id de lá).
	var id := 0
	var item := 0
	var amount := 1
	var cell := Vector2i.ZERO
	## O deslocamento dentro do tile, em pixels (o subx e o suby de lá: 3, 6, 9
	## ou 12): só para o cliente desenhar.
	var sub := Vector2i.ZERO
	## Os donos (o first_get_id, o second e o third; null = ninguém) e até
	## quando (Time.get_ticks_msec) é a vez de cada um.
	var owners: Array[PlayerServer] = [null, null, null]
	var ownerUntil: Array[int] = [0, 0, 0]
	## Os jogadores que o veem (só a MapArea muda).
	var viewers: Array[PlayerServer] = []

	## O que o cliente recebe (ver Map.floorItemList).
	func info() -> Dictionary:
		return {'id': id, 'item': item, 'amount': amount, 'cell': cell, 'sub': sub}

	## O pc_takeitem: se é a vez de [param p] pegar (pela ordem dos donos e o
	## can_pick_item_up_from de cada um).
	func canBeTakenBy(p: PlayerServer) -> bool:
		# os donos repetidos (lá: "Sometimes the owners reported to us are buggy")
		if owners[0] == owners[2] or owners[1] == owners[2]:
			owners[2] = null
		if owners[0] == owners[1]:
			owners[1] = owners[2]
			owners[2] = null
		var now := Time.get_ticks_msec()
		if _ownerAllows(p, owners[0]): return true
		for i in 2:
			if ownerUntil[i] <= now and _ownerAllows(p, owners[i + 1]): return true
		return ownerUntil[2] <= now

	## O can_pick_item_up_from: o [param owner] não segura o item de [param p]
	## se é ele mesmo, se não há dono, se o dono saiu do jogo ou do mapa, ou se
	## está a mais de PICKUP_SAFETY_ZONE tiles. Ainda não há grupo nem casamento.
	static func _ownerAllows(p: PlayerServer, owner: PlayerServer) -> bool:
		if owner == null or owner == p or not is_instance_valid(owner): return true
		if owner.get_parent() != p.get_parent(): return true
		return Map.distance(owner.cell, p.cell) > PICKUP_SAFETY_ZONE

## Os itens no chão do mapa, pelo id.
var floorItems: Dictionary[int, FloorItem] = {}
## O próximo id de item no chão (o mesmo contador para todos os mapas).
static var _nextFloorId := 1
## Os monstros do mapa, pelo id (Mob.id).
var mobs: Dictionary[int, Mob] = {}
## Quem vê quem.
var area := MapArea.new()
## Os filhos PlayerServer (ver players).
var _players: Array[PlayerServer] = []

func _init() -> void:
	npcChanged.connect(_sendNpc)
	npcTalked.connect(_sendNpcTalk)
	mobSpawned.connect(_sendMob)
	mobWalked.connect(_sendMobWalk)
	mobDied.connect(_sendMobDeath)
	playerHitMob.connect(_sendPlayerHit)
	mobHitPlayer.connect(_sendMobHit)
	mobHitMob.connect(_sendMobHitMob)
	playerEntered.connect(_sendPlayer)
	child_entered_tree.connect(_onChildEntered)
	child_exiting_tree.connect(_onChildExiting)

func _ready() -> void:
	var spawns: Array[MobSpawnNode] = []
	for node in get_children(true):
		if node is ScriptNode:
			var _npc := _ownNpc(node as ScriptNode)
			if node.displayName: _npc.name = node.displayName
			elif not _npc.name: _npc.name = String(node.name)
			npcs.get_or_add(node.name, _npc)
			node.visibility_changed.connect(_npcVisibilityChanged.bind(node))
			if (node.visible): _initNpc(node.name)
		elif node is MobSpawnNode:
			spawns.append(node)
	for spawn in spawns: _spawnMobs(spawn)

## Troca o NPC do nó por um só deste mapa: a Godot divide o recurso embutido
## entre as cópias da mesma cena.
func _ownNpc(node: ScriptNode) -> ScriptRes:
	var npc := node.npc.duplicate(true) as ScriptRes
	npc.name = node.npc.name # o duplicate() só copia os @export
	npc.map = self
	node.npc = npc
	return npc

## O npc_parse_mob do eAthena: os monstros do spawn, cada um um Mob filho.
func _spawnMobs(spawn: MobSpawnNode) -> void:
	if not Registry.getMob(spawn.mobClass):
		ManaLog.warning("%s: o spawn '%s' é da classe %d, que não está no Registry.setupMobs." % [name, spawn.name, spawn.mobClass])
		return
	var event := _spawnEvent(spawn)
	for i in spawn.amount:
		var mob := Mob.new()
		mob.spawn = spawn
		mob.event = event
		mob.name = '%s_%d' % [spawn.name, i]
		add_child(mob)

## O evento de morte do spawn (MobSpawnNode.npc e event), como o Mob.eventOf.
func _spawnEvent(spawn: MobSpawnNode) -> Array:
	if not spawn.npc: return []
	var npc := spawn.npc.npc
	if not npc or not npc.has_method(spawn.event):
		ManaLog.error("%s: o spawn '%s' chama '%s', que o NPC '%s' não tem." % [name, spawn.name, spawn.event, spawn.npc.name])
		return []
	return [npc, spawn.event, []]

# --- Monstros dos scripts ------------------------------------------------------

## O monster do eAthena: [param amount] monstros da classe [param mobClass] no
## tile (x, y) deste mapa ((0, 0) = sorteado no mapa todo). Não renascem.
## [param event] é o evento de morte: uma função do script (com ou sem .bind),
## que recebe o Mob e roda na cópia de quem matou. Para outro mapa:
## map.getMap('007').monster(...). Devolve os monstros.
##   map.monster(58, 78, 1322, 1, _onKill)
func monster(x: int, y: int, mobClass: int, amount := 1, event := Callable()) -> Array[Mob]:
	var cells: Array[Vector2i] = []
	for i in amount: cells.append(Vector2i(x, y))
	return _spawnTemporary(cells, mobClass, event, 'monster')

## O areamonster: como o monster, mas cada um num tile livre sorteado de
## (x0, y0) a (x1, y1), com as pontas. Sem achar, nasce no tile do anterior
## (e, se é o primeiro, nenhum nasce).
func areaMonster(x0: int, y0: int, x1: int, y1: int, mobClass: int, amount := 1, event := Callable()) -> Array[Mob]:
	return _spawnTemporary(_freeCellsIn(x0, y0, x1, y1, amount), mobClass, event, 'areaMonster')

## O summon do Hercules (e o spawn das magias do tmwAthena, com o servo):
## [param amount] monstros da classe [param mobClass], a até SUMMON_RADIUS
## tiles de [param master], que lutam por ele por [param ms] ms (0 =
## SUMMON_TIME; FOREVER, sem tempo). Não renascem, não dão exp nem drops,
## acompanham o warp do dono e somem com a morte ou a saída dele do jogo
## (docs/combate.md, "Servos"). Devolve os monstros.
##   map.summon(player, 1302, 30000)
func summon(master: PlayerServer, mobClass: int, ms := 0, amount := 1) -> Array[Mob]:
	if not master or master.get_parent() != self:
		_scriptError('summon: o dono precisa estar neste mapa')
		return []
	return _spawnTemporary(freeCells(master.cell, SUMMON_RADIUS, amount), mobClass, Callable(), 'summon',
		master, SUMMON_TIME if ms == 0 else ms)

## Um monstro da classe [param mobClass] em fúria, que só persegue [param prey]
## por [param ms] ms (docs/combate.md, "O monstro em fúria"). Nasce perto dele,
## num tile de onde o alcança, e não renasce. Devolve null sem um tile assim, ou
## se o jogador já tem um atrás dele.
##   map.furious(player, 1020)
func furious(prey: PlayerServer, mobClass: int, ms := FURIOUS_TIME) -> Mob:
	if not prey or prey.get_parent() != self:
		_scriptError('furious: o alvo precisa estar neste mapa')
		return null
	if not Mob.canBeFurious(mobClass):
		_scriptError('furious: a classe %d não existe, não anda ou não ataca' % mobClass)
		return null
	for mob: Mob in mobs.values():
		if mob.furious and mob.prey == prey and not mob.isDead(): return null
	var cell := _furiousCell(prey.cell)
	if cell == MapGrid.NO_CELL: return null
	return _spawnTemporary([cell], mobClass, Callable(), 'furious', null, ms, prey)[0]

func _furiousCell(center: Vector2i) -> Vector2i:
	for i in 30:
		for cell in freeCells(center, FURIOUS_RADIUS, 1):
			if distance(cell, center) < FURIOUS_RADIUS - 2: continue
			if not grid: return cell
			# perto em linha reta, mas sem uma volta grande
			var path := findPath(cell, center)
			if path and path[-1] == center and path.size() <= FURIOUS_RADIUS * 2: return cell
	return MapGrid.NO_CELL

## Os servos vivos de [param master] neste mapa, do mais antigo ao mais novo.
func servantsOf(master: PlayerServer) -> Array[Mob]:
	var out: Array[Mob] = []
	for mob: Mob in mobs.values():
		if mob.master == master and not mob.isDead(): out.append(mob)
	return out

## [param amount] tiles livres sorteados a até [param radius] tiles de [param center].
func freeCells(center: Vector2i, radius: int, amount: int) -> Array[Vector2i]:
	return _freeCellsIn(center.x - radius, center.y - radius, center.x + radius, center.y + radius, amount)

## Os tiles do areaMonster: até 3 × a área de sorteios (no máximo 1000) para
## cada um; sem achar, o tile do anterior (e, se é o primeiro, nenhum).
func _freeCellsIn(x0: int, y0: int, x1: int, y1: int, amount: int) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var tries := mini((x1 - x0 + 1) * (y1 - y0 + 1) * 3, 1000)
	for i in amount:
		var found := false
		for j in tries:
			var c := Vector2i(randi_range(x0, x1), randi_range(y0, y1))
			if not isWall(c):
				cells.append(c)
				found = true
				break
		if not found:
			if cells.is_empty(): break
			cells.append(cells[-1])
	return cells

## O mob_once_spawn: um monstro temporário em cada tile de [param cells] (com
## [param master], servos por [param ms] ms; com [param prey], em fúria).
func _spawnTemporary(cells: Array[Vector2i], mobClass: int, event: Callable, caller: String,
		master: PlayerServer = null, ms := 0, prey: PlayerServer = null) -> Array[Mob]:
	var out: Array[Mob] = []
	if not Registry.getMob(mobClass):
		_scriptError("%s: a classe %d não está no Registry.setupMobs" % [caller, mobClass])
		return out
	var e := _eventArg(event, caller) if not event.is_null() else []
	if not event.is_null() and not e: return out
	for c in cells:
		var spawn := MobSpawnNode.new()
		spawn.name = 'spawn'
		spawn.mobClass = mobClass
		spawn.temporary = true
		spawn.position = Vector2(c * TILE_SIZE)
		var mob := Mob.new()
		mob.spawn = spawn
		mob.event = e
		mob.master = master
		mob.furious = prey != null
		mob.prey = prey
		mob.endsAt = Time.get_ticks_msec() + ms if ms > 0 else 0
		mob.add_child(spawn)
		mob.name = '%s_%d' % [caller, mobClass]
		add_child(mob, true)
		out.append(mob)
	return out

## O killmonster: os monstros deste mapa com o evento [param event] somem, sem
## exp, drops nem evento (os de spawn renascem depois). Sem [param event] (o
## "All" do eAthena), todos os temporários, menos os servos.
func killMonster(event := Callable()) -> void:
	var e := []
	if not event.is_null():
		e = _eventArg(event, 'killMonster')
		if not e: return
	for mob: Mob in mobs.values():
		if (mob.event == e) if e else mob.spawn.temporary and not mob.master: mob.remove()

## O mobcount: quantos monstros vivos deste mapa têm o evento [param event]
## (os de spawn também). Diferente do eAthena, sem o -1: o morto não conta,
## nem no evento dele.
func mobCount(event: Callable) -> int:
	var e := _eventArg(event, 'mobCount')
	var count := 0
	if not e: return count
	for mob: Mob in mobs.values():
		if not mob.isDead() and mob.event == e: count += 1
	return count

func _eventArg(event: Callable, caller: String) -> Array:
	var e := Mob.eventOf(event)
	if not e:
		_scriptError('%s: o evento deve ser uma função de um script (com ou sem .bind), e não um lambda' % caller)
	return e

## Os que atacam [param mob], além de [param except] (os jogadores e os
## servos): [para a esquiva, para a defesa] (Battle.COUNTS_FOR_*).
func attackersOf(mob: Mob, except: Node) -> Array[int]:
	var count: Array[int] = [0, 0]
	var hits: Array[int] = []
	for p in players():
		if p != except and p.attackTarget() == mob: hits.append(p.lastHit)
	for other: Mob in mobs.values():
		if other != except and other.master and other.target == mob and other.attacking: hits.append(other.lastHit)
	for hit in hits:
		if hit in Battle.COUNTS_FOR_FLEE: count[0] += 1
		if hit in Battle.COUNTS_FOR_DEF: count[1] += 1
	return count

## O monstro `mobId` do mapa, ou null.
func getMob(mobId: int) -> Mob:
	return mobs.get(mobId)

## Os monstros vivos, como o cliente os recebe ao entrar no mapa:
## {id, mobClass, cell, speed (ms por tile), path (os tiles que faltam),
## aggressive, master (o nome do dono do servo; '' = selvagem), furious}.
## Com [param viewer], só os que ele vê. Depois, os sinais mob*.
func mobList(viewer: PlayerServer = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for mob: Mob in mobs.values():
		if not mob.isDead() and (not viewer or mob in viewer.seen): out.append(mob.info())
	return out

## O battle_check_range do eAthena: `to` a até `maxRange` tiles de `from` e, a
## 2 ou mais, sem parede no meio (isPathClear).
func checkRange(from: Vector2i, to: Vector2i, maxRange: int) -> bool:
	var d := distance(from, to)
	return d <= maxRange and (d < 2 or isPathClear(from, to))

## A parede no meio do battle_check_range: o caminho fácil ou, sem ele, o de um
## tile ao lado de cada um. Assim no eAthena do TMW-BR: o passo sai da distância
## sem o sinal e só ajuda quem golpeia para baixo e para a direita.
func isPathClear(from: Vector2i, to: Vector2i) -> bool:
	if not grid or not grid.easyPath(from, to).is_empty(): return true
	var step := (to - from).abs().sign()
	return not grid.easyPath(from + step, to - step).is_empty()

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
	return _players.duplicate()

## Os jogadores do mapa, como o cliente os recebe ao entrar (PlayerServer.info).
## Com [param viewer], só os que ele vê (ele mesmo, não). Depois, os
## showPlayer... do WorldChannel.
func playerList(viewer: PlayerServer = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in _players:
		if not viewer or p in viewer.seen: out.append(p.info())
	return out

func _onChildEntered(node: Node) -> void:
	var p := node as PlayerServer
	if not p: return
	_players.append(p)
	_watchPlayer(p, true)
	if instance: instance._checkIdle()
	# quem acaba de entrar no jogo ainda não tem o tile certo (o _ready dele)
	if p.is_node_ready(): playerEntered.emit(p)
	else: p.ready.connect(_onPlayerReady.bind(p), CONNECT_ONE_SHOT)

func _onPlayerReady(p: PlayerServer) -> void:
	if p.get_parent() != self: return
	playerEntered.emit(p)
	sendMap(p) # no warp, quem manda é ele

func _onChildExiting(node: Node) -> void:
	var p := node as PlayerServer
	if not p: return
	_players.erase(p)
	_watchPlayer(p, false)
	area.remove(p)
	playerLeft.emit(p)
	if instance: instance._checkIdle()

## Liga (ou desliga) o que os outros do mapa veem do jogador aos sinais dele.
func _watchPlayer(p: PlayerServer, on: bool) -> void:
	for link: Array in [
		[p.moved, _sendPlayerMove], [p.motionChanged, _sendPlayerMotion], [p.varChanged, _sendPlayerVar], [p.equipChanged, _sendPlayerEquip],
		[p.sitChanged, _sendPlayerSit], [p.died, _sendPlayerDeath], [p.respawned, _sendPlayerRespawn],
		[p.transformChanged, _sendPlayerForm],
	]:
		var change: Signal = link[0]
		var send := (link[1] as Callable).bind(p)
		if on: change.connect(send)
		else: change.disconnect(send)

## Os jogadores de todos os mapas carregados (este e os irmãos).
func allPlayers() -> Array[PlayerServer]:
	if not get_parent(): return players()
	var out: Array[PlayerServer] = []
	for node in get_parent().get_children():
		if node is Map: out.append_array((node as Map).players())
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

## O npctalk do eAthena: o NPC [param npcId] fala [param text] sobre a cabeça,
## para quem está perto. O texto vai como está: com as {vars}, o ScriptRes.npcTalk.
func npcTalk(npcId: String, text: String) -> void:
	if _npcNode(npcId, 'npcTalk'): npcTalked.emit(npcId, text)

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
		ManaLog.error("%s: NPC '%s' não existe no mapa.%s" % [caller, npcId, '\n    em ' + where if where else ''])
	return node

## O tile da posição `pos` de um nó do mapa (o canto do tile, ver TILE_SIZE).
static func cellOf(pos: Vector2) -> Vector2i:
	return Vector2i((pos / TILE_SIZE).floor())

## A distância em tiles entre `a` e `b` como o eAthena conta: o maior dos dois
## eixos (o quadrado em volta; um passo na diagonal vale 1).
static func distance(a: Vector2i, b: Vector2i) -> int:
	return MapGrid.distance(a, b)

## Se o tile `cell` é parede ou fica fora do mapa (sem grid, nada é).
func isWall(cell: Vector2i) -> bool:
	return grid != null and grid.isWall(cell)

## Se dá para ir de `from` a `to` num passo: o tile vizinho, sem entrar em parede
## nem cortar o canto dela (MapGrid.canMove). Sem grid, só o vizinho.
func canStep(from: Vector2i, to: Vector2i) -> bool:
	return distance(from, to) <= 1 and (grid == null or grid.canMove(from, to))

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

## O mapa carregado [param id] (um irmão deste com esse nome), ou null. Numa
## instância, o id sem '#' é o da cópia dela, se houver (o pc_setpos do Hercules);
## senão, o público. Com '#', a cópia dita, e só com o '#' no fim, o público.
func getMap(id: String) -> Map:
	var public := id.ends_with(INSTANCE_MARK)
	if public: id = id.trim_suffix(INSTANCE_MARK)
	if id == name or (id == mapId and not public): return self
	# um id com '/' ou '..' não é nome de nó: não sai procurando pela árvore
	if not id or id.validate_node_name() != id or not get_parent(): return null
	if instanceId and not public and not id.contains(INSTANCE_MARK):
		var own := get_parent().get_node_or_null(id + INSTANCE_MARK + instanceId) as Map
		if own: return own
	return get_parent().get_node_or_null(id) as Map

## instance_create, instance_attachmap e instance_init do Hercules: cria a
## instância [param instanceName], com uma cópia de cada mapa público de
## [param mapIds], irmã deste e feita da mesma cena. Nas cópias, os NPCs rodam o
## _onInit e os spawns criam os monstros, como num mapa novo. Com [param owner],
## ela é dele: se ele já tem uma com esse nome, devolve null (ver findInstance).
##   var inst := map.createInstance('Pousada', ['003-9'], player)
func createInstance(instanceName: String, mapIds: Array[String], owner: PlayerServer = null) -> MapInstance:
	if owner and findInstance(instanceName, owner): return null
	var scenes: Array[PackedScene] = []
	for id in mapIds:
		var public := getMap(id + INSTANCE_MARK)
		if not public or public.instanceId or not public.scene_file_path:
			_scriptError("createInstance: '%s' não é um mapa público carregado de uma cena" % id)
			return null
		scenes.append(load(public.scene_file_path))
	if scenes.is_empty():
		_scriptError('createInstance: a instância precisa de um mapa')
		return null
	var inst := MapInstance.new(instanceName, owner.playerName if owner else '', get_parent())
	for i in scenes.size():
		var copy := scenes[i].instantiate() as Map
		copy.name = inst.mapName(mapIds[i])
		copy.instance = inst
		get_parent().add_child(copy)
	return inst

## A instância [param instanceName] de [param owner] (sem ele, a sem dono), ou null.
func findInstance(instanceName: String, owner: PlayerServer = null) -> MapInstance:
	var ownerName := owner.playerName if owner else ''
	for node in get_parent().get_children() if get_parent() else [self]:
		var inst := (node as Map).instance if node is Map else null
		if inst and not inst.isDestroyed and inst.name == instanceName and inst.ownerName == ownerName: return inst
	return null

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

# --- Itens no chão -----------------------------------------------------------

## O makeitem do eAthena (para os scripts): solta [param amount] do [param item]
## no chão, em volta do tile (x, y) deste mapa (até 1 tile), sem dono. Para
## outro mapa: map.getMap('007').makeItem(...). Devolve o id do item no chão
## (0 = sem tile livre). Item inexistente ou quantidade <= 0 é erro.
func makeItem(item: int, amount: int, x: int, y: int) -> int:
	return addFloorItem(item, amount, Vector2i(x, y))

## O map_addflooritem do eAthena: solta [param amount] do [param item] num tile
## livre sorteado em volta do [param cell] (no 3x3, o map_searchrandfreecell),
## com a vez dos [param owners] (até 3, na ordem; null = ninguém; ver
## FLOOR_ITEM_PROTECTION), e o tira do chão em FLOOR_ITEM_LIFETIME. Avisa o
## cliente (floorItemAdded). Devolve o id (0 = sem tile livre).
func addFloorItem(item: int, amount: int, cell: Vector2i, owners: Array[PlayerServer] = []) -> int:
	if not Registry.getItem(item):
		_scriptError('addFloorItem: o item %d não existe%s' % [item, Registry.setupHint()])
		return 0
	if amount <= 0:
		_scriptError('addFloorItem: a quantidade deve ser positiva (%s: %d)' % [Registry.itemName(item), amount])
		return 0
	var free: Array[Vector2i] = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			# fora do mapa também é parede (sem grid, nada é)
			if not isWall(cell + Vector2i(dx, dy)):
				free.append(cell + Vector2i(dx, dy))
	if free.is_empty():
		_debug('addFloorItem: nenhum tile livre em volta de %s em %s.' % [cell, name])
		return 0
	var fi := FloorItem.new()
	fi.id = _nextFloorId
	_nextFloorId += 1
	fi.item = item
	fi.amount = amount
	fi.cell = free[randi() % free.size()]
	var r := randi()
	fi.sub = Vector2i((r & 3) * 3 + 3, ((r >> 2) & 3) * 3 + 3)
	var now := Time.get_ticks_msec()
	for i in 3:
		fi.owners[i] = owners[i] if i < owners.size() and is_instance_valid(owners[i]) else null
		fi.ownerUntil[i] = now + FLOOR_ITEM_PROTECTION[i]
	floorItems[fi.id] = fi
	if is_inside_tree():
		createTimer(FLOOR_ITEM_LIFETIME / 1000.0).timeout.connect(clearFloorItem.bind(fi.id))
	area.place(fi)
	floorItemAdded.emit(fi.info())
	return fi.id

## O map_clearflooritem do eAthena: o item [param floorId] sai do chão, pego
## por [param taker] (o PlayerServer.takeItem passa) ou, com null, sumido.
## Avisa o cliente (floorItemRemoved). O que já saiu é ignorado.
func clearFloorItem(floorId: int, taker: PlayerServer = null) -> void:
	if floorId not in floorItems: return
	area.remove(floorItems[floorId])
	floorItems.erase(floorId)
	floorItemRemoved.emit(floorId, taker)

## Os itens no chão, como o cliente os recebe ao entrar no mapa (o que o
## clif_getareachar_item manda): {id, item, amount, cell, sub} (chaves String).
## Com [param viewer], só os que ele vê. Depois, o floorItemAdded e o
## floorItemRemoved avisam o que muda.
func floorItemList(viewer: PlayerServer = null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for fi: FloorItem in floorItems.values():
		if not viewer or fi in viewer.seen: out.append(fi.info())
	return out

# --- O que os jogadores veem (WorldChannel) ----------------------------------
# Só a quem vê o ser (a MapArea, que também manda quem aparece e quem some). Os
# NPCs, que não andam, vão todos na chegada.

## Manda ao jogador [param p] tudo o que ele vê do mapa (WorldChannel.showMap): o
## warp chama, e entrar no jogo e trocar o PlayerServer.world também.
func sendMap(p: PlayerServer) -> void:
	p.world.showMap(mapId, p.cell, npcList(), mobList(p), floorItemList(p), playerList(p), instanceId)

## Os que veem o monstro. Uma cópia, aqui e abaixo: o cliente no mesmo processo
## responde na hora, e a lista pode mudar no meio.
func _mobViewers(mobId: int) -> Array[PlayerServer]:
	var out: Array[PlayerServer] = []
	if mobId in mobs: out.assign(mobs[mobId].viewers)
	return out

func _sendNpc(npcId: String, enabled: bool) -> void:
	for p in players(): p.world.showNpc(npcId, enabled)

func _sendNpcTalk(npcId: String, text: String) -> void:
	for p in area.playersNear(_npcNode(npcId, 'npcTalk').cell()): p.world.showNpcTalk(npcId, text)

func _sendMob(info: Dictionary) -> void:
	area.place(mobs[info.id])

func _sendMobWalk(mobId: int, path: Array[Vector2i]) -> void:
	for p in _mobViewers(mobId): p.world.showMobWalk(mobId, path)

func _sendMobDeath(mobId: int) -> void:
	for p in _mobViewers(mobId): p.world.showMobDeath(mobId)
	area.remove(mobs[mobId], false)

func _sendPlayerHit(player: PlayerServer, mobId: int, damage: int, hit: Battle.Hit, delay: int) -> void:
	for p in _mobViewers(mobId): p.world.showPlayerHit(player.playerName, mobId, damage, hit, delay)

func _sendMobHit(mobId: int, player: PlayerServer, damage: int, hit: Battle.Hit, delay: int) -> void:
	for p in _mobViewers(mobId): p.world.showMobHit(mobId, player.playerName, damage, hit, delay)

func _sendMobHitMob(mobId: int, targetId: int, damage: int, hit: Battle.Hit, delay: int) -> void:
	for p in _mobViewers(mobId): p.world.showMobHitMob(mobId, targetId, damage, hit, delay)

# Ninguém está na lista dele mesmo: o jogador sabe de si pela PlayerSession.

func _sendPlayer(player: PlayerServer) -> void:
	area.place(player)

# Quem anda pelo setMotion já é visto em pixels: o tile seria um aviso a mais.
func _sendPlayerMove(cell: Vector2i, player: PlayerServer) -> void:
	area.moved(player)
	if player.velocity: return
	for p: PlayerServer in player.viewers.duplicate(): p.world.showPlayerMove(player.playerName, cell)

func _sendPlayerMotion(point: Vector2, velocity: Vector2, angle: int, player: PlayerServer) -> void:
	for p: PlayerServer in player.viewers.duplicate(): p.world.showPlayerMotion(player.playerName, point, velocity, angle)

func _sendPlayerVar(varName: String, value: Variant, player: PlayerServer) -> void:
	if Registry.varDef(varName).scope != Registry.VarScope.PUBLIC: return
	for p: PlayerServer in player.viewers.duplicate(): p.world.showPlayerVar(player.playerName, varName, value)

func _sendPlayerEquip(item: int, pos: int, equipped: bool, player: PlayerServer) -> void:
	for p: PlayerServer in player.viewers.duplicate(): p.world.showPlayerEquip(player.playerName, item, pos, equipped)

func _sendPlayerSit(sitting: bool, player: PlayerServer) -> void:
	for p: PlayerServer in player.viewers.duplicate(): p.world.showPlayerSit(player.playerName, sitting)

func _sendPlayerDeath(player: PlayerServer) -> void:
	for p: PlayerServer in player.viewers.duplicate(): p.world.showPlayerDeath(player.playerName)

func _sendPlayerRespawn(player: PlayerServer) -> void:
	for p: PlayerServer in player.viewers.duplicate(): p.world.showPlayerRespawn(player.playerName)

func _sendPlayerForm(mobClass: int, player: PlayerServer) -> void:
	for p: PlayerServer in player.viewers.duplicate(): p.world.showPlayerForm(player.playerName, mobClass)

func _debug(s: String) -> void: print_rich('[color=#a1ffe0]%s[/color]' % s)

func _scriptError(msg: String) -> void:
	var where := ScriptRes.scriptLocation()
	ManaLog.error('%s: %s.%s' % [name, msg, '\n    em ' + where if where else ''])

func createTimer(timeSec: float) -> SceneTreeTimer:
	return get_tree().create_timer(timeSec)

func listNpcs() -> void:
	print('=== Listagem de Npcs ===')
	for key in npcs.keys():
		print("'%s' '%s'%s" % [key, npcs[key].name, '' if isNpcEnabled(key) else ' (desligado)'])
	print('=== Cópias por jogador ===')
	for p in players(): p.listCopies()
