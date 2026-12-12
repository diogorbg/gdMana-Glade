class_name TmwWorld
extends Node
## O que aparece no mapa: um ser por NPC, monstro e item no chão do WorldView,
## os golpes, as mortes e os textos que pulam, e o jogador (o que ele veste, a
## morte e os avisos dele). Só mostra o que o servidor mandou: o que o
## clique faz é do TmwControl, e quem carrega o mapa é o TmwClient. Ver
## docs/cliente-tmwBr.md, "O mundo na tela".
##   world.setup(session, view)     # uma vez, antes do session.enter(...)
##   world.clear()                  # na troca de mapa, antes do map.loadTmx(...)
##   world.build()                  # depois: os seres do mapa novo

## O [param being] saiu do jogo: o monstro morreu (na tela, ele pode cair um
## pouco depois) ou o item saiu do chão. Quem o tinha como alvo o esquece.
signal beingGone(being: TmwBeing)
## Um aviso apareceu em cima do jogador (o TmwClient o guarda no chat). O
## [param quiet] é o que se repete muito (a exp): só fica guardado.
signal noticed(text: String, quiet: bool)

## O monstro que morreu com a flecha do jogador voando cai quando ela chega, ou
## depois deste tempo, em segundos, se ela se perder.
const DEATH_WAIT := 2.0
## Da origem do jogador a mais, para os avisos saírem de cima da cabeça.
const OVER_HEAD := Vector2(0, -32)
## Os avisos saem um de cada vez, com este intervalo (ms), para não se
## encavalarem; passando de NOTICE_MAX na fila, o novo é descartado.
const NOTICE_INTERVAL := 300
const NOTICE_MAX := 20
## O jogador está em batalha até este tempo (ms) depois do último golpe que deu
## ou levou (até o que errou): é quando as barras de vida e de mana aparecem no pé dele.
const BATTLE_TIME := 5000

@export var map: TmxMap
## O jogador (tmwPlayer.tscn).
@export var player: TmwPlayer

## O mapa que está na tela. Na troca, o WorldView já é o do mapa novo, e os
## avisos dele são ignorados até o [method build], que o lê inteiro.
var mapId := ''
## Os seres do mapa da tela, pelo id do servidor (só os que têm sprite).
var npcs: Dictionary[String, TmwNpc] = {}
var mobs: Dictionary[int, TmwMob] = {}
var floorItems: Dictionary[int, TmwFloorItem] = {}

var _session: PlayerSession
var _view: WorldView
## Os que o servidor já matou e ainda não caíram.
var _dying: Dictionary[TmwMob, bool] = {}
## Os golpes do jogador cujo dano ainda não apareceu (a flecha voando): a morte
## do monstro, na tela, espera o último.
var _pendingHits: Dictionary[TmwMob, int] = {}
## Quando (Time.get_ticks_msec) cada monstro golpeou o jogador pela última vez.
var _hitPlayerAt: Dictionary[int, int] = {}
## Até quando (Time.get_ticks_msec) o jogador está em batalha.
var _battleUntil := 0
## As classes sem sprite no monsters.xml (avisadas uma vez).
var _noSprite: Dictionary[int, bool] = {}
## Quando (Time.get_ticks_msec) sai o próximo aviso da fila.
var _nextNoticeAt := 0
## O aviso parado que está na tela (o message, ou a magia que não saiu): o novo
## o substitui.
var _message: TmwSplashText


func setup(session: PlayerSession, view: WorldView) -> void:
	_session = session
	_view = view
	view.npcChanged.connect(_onNpcChanged)
	view.npcTalked.connect(_onNpcTalked)
	view.floorItemAdded.connect(_onFloorItemAdded)
	view.floorItemRemoved.connect(_onFloorItemRemoved)
	view.mobSpawned.connect(_onMobSpawned)
	view.mobWalked.connect(_onMobWalked)
	view.mobDied.connect(_onMobDied)
	view.playerHitMob.connect(_onPlayerHitMob)
	view.mobHitPlayer.connect(_onMobHitPlayer)
	view.mobHitMob.connect(_onMobHitMob)
	session.entered.connect(_onEntered)
	session.statusChanged.connect(_refreshBars.unbind(2))
	session.equipChanged.connect(player.equip)
	session.lookChanged.connect(player.setLook)
	session.transformChanged.connect(player.setForm)
	session.died.connect(player.die)
	session.respawned.connect(player.revive)
	session.respawned.connect(_endBattle)
	session.sitChanged.connect(player.setSitting)
	session.expGained.connect(_onExpGained)
	session.leveledUp.connect(_onLeveledUp)
	session.pickedUp.connect(_onPickedUp)
	session.pickupFailed.connect(_onPickupFailed)
	session.messaged.connect(_onMessaged)
	session.spellFailed.connect(_onSpellFailed)


func _process(_delta: float) -> void:
	player.hpBar.visible = isInBattle()


# --- O mapa -----------------------------------------------------------------

## Tira os seres do mapa da tela. Chame antes de carregar outro.
func clear() -> void:
	mapId = ''
	for list: Dictionary in [npcs, mobs, floorItems]:
		for being: TmwBeing in list.values():
			being.queue_free()
		list.clear()
	_dying.clear()
	_pendingHits.clear()
	_hitPlayerAt.clear()
	_endBattle()


## Cria os seres do mapa em que o jogador está (o do WorldView), já carregado no
## [member map]. Daí em diante, eles seguem os avisos do servidor.
func build() -> void:
	mapId = _view.mapId
	for info: Dictionary in _view.npcs.values():
		_addNpc(info)
	for info: Dictionary in _view.floorItems.values():
		_onFloorItemAdded(info)
	for info: Dictionary in _view.mobs.values():
		_onMobSpawned(info)


func _onScreen() -> bool:
	return _view.mapId == mapId


# --- Consultas --------------------------------------------------------------

## Se o [param being] está no jogo: visível e, se é monstro, vivo (o morto
## continua na tela até a flecha que o matou chegar).
func isPresent(being: TmwBeing) -> bool:
	return is_instance_valid(being) and being.is_visible_in_tree() \
			and not (being is TmwMob and _dying.has(being as TmwMob))


## O ser com o mouse em cima (NPC, senão monstro, senão item), ou null.
func beingUnderMouse() -> TmwBeing:
	for list: Dictionary in [npcs, mobs, floorItems]:
		for being: TmwBeing in list.values():
			if being.hovered and isPresent(being):
				return being
	return null


## O item no chão no tile (o de cima, se há mais de um), ou null.
func floorItemAt(cell: Vector2i) -> TmwFloorItem:
	var found: TmwFloorItem = null
	for item: TmwFloorItem in floorItems.values():
		if item.cell == cell:
			found = item
	return found


## O tile do [param being] (o do item é o dele: a origem fica no alto).
func cellOf(being: TmwBeing) -> Vector2i:
	return (being as TmwFloorItem).cell if being is TmwFloorItem else map.cellAt(being.position)


## Se o [param mob] golpeou o jogador há menos de [param ms]. É como o cliente
## sabe quem o ataca: o servidor não conta quem cada monstro persegue.
func hasHitPlayer(mob: TmwMob, ms: int) -> bool:
	return _hitPlayerAt.has(mob.mobId) and Time.get_ticks_msec() - _hitPlayerAt[mob.mobId] < ms


## Se o [param mob] ataca quem chega perto (só o servidor do gdMana diz).
func isAggressive(mob: TmwMob) -> bool:
	return _view.mobs.get(mob.mobId, {}).get('aggressive', false)


## Se o [param mob] é o servo de um jogador (só o servidor do gdMana diz).
func isServant(mob: TmwMob) -> bool:
	return _view.mobs.get(mob.mobId, {}).get('master', '') != ''


## Se o jogador deu ou levou um golpe há pouco (BATTLE_TIME) e está vivo.
func isInBattle() -> bool:
	return Time.get_ticks_msec() < _battleUntil and not _session.isDead()


# --- NPCs e itens no chão ---------------------------------------------------

func _addNpc(info: Dictionary) -> void:
	var npc := TmwNpc.new()
	npc.sprite = info.sprite
	if not npc.hasSprite():
		npc.free()
		return
	npc.name = info.id
	npc.npcId = info.id
	npc.displayName = info.name
	npc.position = map.cellCenter(info.cell)
	npc.visible = info.enabled
	map.addBeing(npc)
	npcs[info.id] = npc


func _onNpcChanged(npcId: String, enabled: bool) -> void:
	if _onScreen() and npcs.has(npcId):
		npcs[npcId].visible = enabled


func _onNpcTalked(npcId: String, text: String) -> void:
	if _onScreen() and npcs.has(npcId):
		npcs[npcId].say(text)


func _onFloorItemAdded(info: Dictionary) -> void:
	if not _onScreen():
		return
	var item := TmwFloorItem.new()
	item.floorId = info.id
	item.item = info.item
	item.amount = info.amount
	item.name = 'item_%d' % info.id
	map.addBeing(item)
	item.place(map, info.cell, info.sub)
	floorItems[info.id] = item


func _onFloorItemRemoved(floorId: int) -> void:
	if not _onScreen() or not floorItems.has(floorId):
		return
	var item := floorItems[floorId]
	floorItems.erase(floorId)
	item.visible = false
	beingGone.emit(item)
	item.queue_free()


# --- Monstros ---------------------------------------------------------------

## O monstro do id no mapa da tela, ou null.
func _mobOf(mobId: int) -> TmwMob:
	return mobs.get(mobId) if _onScreen() else null


## Nasceu ou renasceu. O nó do que renasce antes de cair é reaproveitado.
func _onMobSpawned(info: Dictionary) -> void:
	if not _onScreen():
		return
	var mob := _mobOf(info.id)
	if not mob:
		if _noSprite.has(info.mobClass):
			return
		mob = TmwMob.new()
		mob.monster = info.mobClass
		if not mob.hasSprite():
			push_warning('TmwWorld: monstro %d sem sprite no monsters.xml' % info.mobClass)
			_noSprite[info.mobClass] = true
			mob.free()
			return
		mob.mobId = info.id
		mob.name = 'mob_%d' % info.id
		map.addBeing(mob)
		mobs[info.id] = mob
	_dying.erase(mob)
	_pendingHits.erase(mob)
	mob.speed = map.tileSize.x * 1000.0 / maxi(info.speed, 1)
	mob.position = map.cellCenter(info.cell)
	_onMobWalked(info.id, info.path)


func _onMobWalked(mobId: int, path: Array[Vector2i]) -> void:
	var mob := _mobOf(mobId)
	if not mob:
		return
	var points := PackedVector2Array()
	for cell in path:
		points.append(map.cellCenter(cell))
	mob.walk(points)


## O monstro sai do jogo na hora, mas só cai quando o dano que o matou aparece:
## com a flecha do jogador voando, quando ela chega.
func _onMobDied(mobId: int) -> void:
	var mob := _mobOf(mobId)
	if not mob:
		return
	_dying[mob] = true
	_hitPlayerAt.erase(mobId)
	beingGone.emit(mob)
	if _pendingHits.has(mob):
		get_tree().create_timer(DEATH_WAIT).timeout.connect(_showDeath.bind(mob))
	else:
		_showDeath(mob)


## O monstro morto vira o corpo no chão (ao renascer, é outro nó, como no
## ManaVerse). Não faz nada se ele já caiu ou já renasceu.
# Sem tipo, aqui e no _showHit: o timer e a flecha podem chegar com o mob já
# liberado, e um parâmetro com tipo recusa o objeto antes do is_instance_valid.
func _showDeath(mob) -> void:
	if not is_instance_valid(mob) or not _dying.has(mob as TmwMob):
		return
	var m := mob as TmwMob
	_pendingHits.erase(m)
	_dying.erase(m)
	var corpse := m.corpse()
	map.addBeing(corpse)
	get_tree().create_timer(m.corpseTime(roundi(map.tileSize.x * 1000.0 / m.speed))).timeout.connect(corpse.queue_free)
	mobs.erase(m.mobId)
	m.queue_free()


# --- Golpes -----------------------------------------------------------------

## Um jogador golpeou um monstro: o deste cliente mostra a animação, e o número
## sai quando o golpe acerta (com arco, quando a flecha chega). O dos outros, na
## hora.
func _onPlayerHitMob(playerName: String, mobId: int, damage: int, hit: WorldChannel.Hit, delay: int) -> void:
	var mob := _mobOf(mobId)
	if not mob:
		return
	if playerName == _session.playerName:
		_startBattle()
		_pendingHits[mob] = _pendingHits.get(mob, 0) + 1
		player.attack(mob, delay / 1000.0, _showHit.bind(mob, damage, hit))
	else:
		_splash(TmwSplashText.ofHit(damage, hit), mob.position)


## O golpe do jogador acertou: mostra o número e, se era o último pendente, a
## morte que esperava por ele.
func _showHit(mob, damage: int, hit: WorldChannel.Hit) -> void:
	if not is_instance_valid(mob):
		return
	var m := mob as TmwMob
	_splash(TmwSplashText.ofHit(damage, hit), m.position)
	if not _pendingHits.has(m):
		return
	_pendingHits[m] -= 1
	if _pendingHits[m] <= 0:
		_pendingHits.erase(m)
		_showDeath(m)


func _onMobHitPlayer(mobId: int, playerName: String, damage: int, hit: WorldChannel.Hit, delay: int) -> void:
	var mob := _mobOf(mobId)
	if playerName != _session.playerName or not mob:
		return
	_hitPlayerAt[mobId] = Time.get_ticks_msec()
	_startBattle()
	mob.attack(player.position, delay / 1000.0)
	_splash(TmwSplashText.ofHit(damage, hit, true), player.position)


## O servo golpeou outro monstro.
func _onMobHitMob(mobId: int, targetId: int, damage: int, hit: WorldChannel.Hit, delay: int) -> void:
	var mob := _mobOf(mobId)
	var foe := _mobOf(targetId)
	if not mob or not foe:
		return
	mob.attack(foe.position, delay / 1000.0)
	_splash(TmwSplashText.ofHit(damage, hit), foe.position)


## O texto pula do ser na [param origin]. Fica no mapa, e sai com ele.
func _splash(splash: TmwSplashText, origin: Vector2) -> void:
	splash.position = origin + TmwSplashText.OFFSET
	map.addBeing(splash)


# --- O jogador --------------------------------------------------------------

## O estado do jogador chegou: mostra o que ele é e veste (o resto vem pelo
## equipChanged).
func _onEntered() -> void:
	player.gender = 'female' if _session.female else 'male'
	for type in PlayerSession.LOOK_VARS:
		if PlayerSession.LOOK_VARS[type] in _session.vars:
			player.setLook(type as PlayerSession.Look, _session.getLook(type))
	var positions: Dictionary[int, int] = {}
	for loc in _session.equipment:
		var item := _session.equipment[loc]
		positions[item] = positions.get(item, 0) | loc
	for item in positions:
		player.equip(item, positions[item])
	player.setForm(_session.transformMob)
	player.setSitting(_session.sitting)
	_refreshBars()


func _refreshBars() -> void:
	player.hpBar.setHp(_session.getStat(PlayerSession.Stat.HP), _session.getStat(PlayerSession.Stat.MAX_HP))
	player.hpBar.setMp(_session.getStat(PlayerSession.Stat.SP), _session.getStat(PlayerSession.Stat.MAX_SP))


func _startBattle() -> void:
	_battleUntil = Time.get_ticks_msec() + BATTLE_TIME


func _endBattle() -> void:
	_battleUntil = 0


## Um aviso que sobe de cima da cabeça do jogador, na vez dele na fila.
func _notice(text: String, color: Color, quiet := false) -> void:
	noticed.emit(text, quiet)
	var now := Time.get_ticks_msec()
	var wait := maxi(_nextNoticeAt - now, 0)
	if wait > NOTICE_INTERVAL * NOTICE_MAX:
		return
	_nextNoticeAt = now + wait + NOTICE_INTERVAL
	if wait:
		get_tree().create_timer(wait / 1000.0).timeout.connect(_showNotice.bind(text, color))
	else:
		_showNotice(text, color)


func _showNotice(text: String, color: Color) -> void:
	_splash(TmwSplashText.rising(text, color), player.position + OVER_HEAD)


## O message do servidor (e o _onSpellFailed): parado em cima da cabeça do jogador.
func _onMessaged(text: String) -> void:
	noticed.emit(text, false)
	if is_instance_valid(_message):
		_message.queue_free()
	_message = TmwSplashText.still(text, TmwSplashText.COLOR_MESSAGE)
	_splash(_message, player.position + OVER_HEAD)


func _onExpGained(amount: int) -> void:
	_notice(tr('+%d exp') % amount, TmwSplashText.COLOR_EXP, true)


func _onLeveledUp(level: int) -> void:
	_notice(tr('level %d!') % level, TmwSplashText.COLOR_LEVEL)


func _onPickedUp(item: int, amount: int) -> void:
	_notice(TmwItems.displayNameOf(item) + (' x%d' % amount if amount > 1 else ''), TmwSplashText.COLOR_PICKUP)


func _onPickupFailed(_floorId: int, reason: PlayerSession.PickupFail) -> void:
	var text: String
	match reason:
		PlayerSession.PickupFail.TOO_HEAVY: text = tr('Item is too heavy.')
		PlayerSession.PickupFail.INV_FULL: text = tr('Inventory is full.')
		PlayerSession.PickupFail.STACK_FULL: text = tr('Stack is too big.')
		_: text = tr('Item belongs to someone else.')
	_notice(text, TmwSplashText.COLOR_PICKUP)


## Parado, e não na fila dos que sobem: quem aperta o atalho várias vezes vê um só.
func _onSpellFailed(word: String, reason: SpellInfo.Fail) -> void:
	var spell: SpellInfo = _session.spells.get(word)
	var text: String
	match reason:
		SpellInfo.Fail.SKILL: text = tr("You don't know this spell.")
		SpellInfo.Fail.STATS: text = tr('Your attributes are too low.')
		SpellInfo.Fail.CATALYST, SpellInfo.Fail.COMPONENT: text = _missingText(spell)
		SpellInfo.Fail.MANA: text = tr('Not enough mana.')
		SpellInfo.Fail.TARGET when spell and spell.target == SpellInfo.Target.MOB: text = tr('Select a monster.')
		SpellInfo.Fail.TARGET: text = tr('Invalid target.')
		SpellInfo.Fail.RANGE: text = tr('Too far away.')
		SpellInfo.Fail.DELAY: text = tr('Still recharging.')
		_: text = tr("You can't cast this now.")
	_onMessaged(text)


## O que falta no inventário para a magia (null = o cliente não a conhece).
func _missingText(spell: SpellInfo) -> String:
	var missing := TmwItems.listText(spell.missingItems(_session.items)) if spell else ''
	return tr('Missing: %s') % missing if missing else tr('Missing an item for this spell.')
