class_name TmwWorld
extends Node
## O que aparece no mapa: um ser por NPC, monstro, item no chão e outro jogador
## do WorldView, os golpes, as mortes e os textos que pulam, e o jogador (o que ele veste, a
## morte e os avisos dele). Só mostra o que o servidor mandou: o que o
## clique faz é do TmwControl, e quem carrega o mapa é o TmwClient. Ver
## docs/cliente-tmwBr.md, "O mundo na tela".
##   world.setup(session, view)     # uma vez, antes do session.enter(...)
##   world.clear()                  # na troca de mapa, antes do map.loadTmx(...)
##   world.build()                  # depois: os seres do mapa novo

## O [param being] saiu do jogo ou de perto: o monstro morreu (na tela, ele pode
## cair um pouco depois), o item saiu do chão, o outro jogador saiu do mapa, ou um
## deles ficou longe. Quem o tinha como alvo o esquece.
signal beingGone(being: TmwBeing)
## Um aviso apareceu em cima do jogador (o TmwClient o guarda no chat). O
## [param quiet] é o que se repete muito (a exp): só fica guardado.
signal noticed(text: String, quiet: bool)

## O monstro que morreu com a flecha de um jogador voando cai quando ela chega, ou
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

## De quem a fala não aparece (o TmwClient troca: o GladePlayerMemory.isSilenced).
var isSilenced := func(_playerName: String) -> bool: return false

## O mapa que está na tela. Na troca, o WorldView já é o do mapa novo, e os
## avisos dele são ignorados até o [method build], que o lê inteiro.
var mapId := ''
var instanceId := ''
## Os seres do mapa da tela, pelo id do servidor (só os que têm sprite).
var npcs: Dictionary[String, TmwNpc] = {}
var mobs: Dictionary[int, TmwMob] = {}
var floorItems: Dictionary[int, TmwFloorItem] = {}
## Os outros jogadores, pelo nome.
var players: Dictionary[String, TmwOtherPlayer] = {}
## Os efeitos de partículas do mapa (os objetos PARTICLE_EFFECT do .tmx).
var effects: Array[TmwParticles] = []

var _session: PlayerSession
var _view: WorldView
## Os que o servidor já matou e ainda não caíram.
var _dying: Dictionary[TmwMob, bool] = {}
## Os golpes dos jogadores cujo dano ainda não apareceu (a flecha voando): a morte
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
	view.mobLeft.connect(_onMobLeft)
	view.playerHitMob.connect(_onPlayerHitMob)
	view.mobHitPlayer.connect(_onMobHitPlayer)
	view.mobHitMob.connect(_onMobHitMob)
	view.playerAppeared.connect(_onPlayerAppeared)
	view.playerLeft.connect(_onPlayerLeft)
	view.playerMoved.connect(_onPlayerMoved)
	view.playerMotionChanged.connect(_onPlayerMotionChanged)
	view.playerVarChanged.connect(_onPlayerVarChanged)
	view.playerEquipChanged.connect(_onPlayerEquipChanged)
	view.playerSitChanged.connect(_onPlayerSitChanged)
	view.playerDied.connect(_onPlayerDied)
	view.playerRespawned.connect(_onPlayerRespawned)
	view.playerTransformChanged.connect(_onPlayerTransformChanged)
	session.entered.connect(_onEntered)
	session.statusChanged.connect(_refreshBars.unbind(2))
	session.equipChanged.connect(player.avatar.equip)
	session.lookChanged.connect(player.avatar.setLook)
	session.transformChanged.connect(player.avatar.setForm)
	session.died.connect(player.die)
	session.respawned.connect(player.avatar.revive)
	session.respawned.connect(_endBattle)
	session.sitChanged.connect(player.avatar.setSitting)
	session.expGained.connect(_onExpGained)
	session.leveledUp.connect(_onLeveledUp)
	session.pickedUp.connect(_onPickedUp)
	session.pickupFailed.connect(_onPickupFailed)
	session.messaged.connect(_onMessaged)
	session.chatReceived.connect(_onChatReceived)
	session.spellFailed.connect(_onSpellFailed)


func _process(_delta: float) -> void:
	player.hpBar.visible = isInBattle()


# --- O mapa -----------------------------------------------------------------

## Tira os seres do mapa da tela. Chame antes de carregar outro.
func clear() -> void:
	mapId = ''
	instanceId = ''
	for list: Dictionary in [npcs, mobs, floorItems, players]:
		for being: TmwBeing in list.values():
			being.queue_free()
		list.clear()
	for effect in effects:
		effect.queue_free()
	effects.clear()
	_dying.clear()
	_pendingHits.clear()
	_hitPlayerAt.clear()
	_endBattle()


## Cria os seres do mapa em que o jogador está (o do WorldView), já carregado no
## [member map]. Daí em diante, eles seguem os avisos do servidor.
func build() -> void:
	mapId = _view.mapId
	instanceId = _view.instanceId
	_addMapEffects()
	for info: Dictionary in _view.npcs.values():
		_addNpc(info)
	for info: Dictionary in _view.floorItems.values():
		_onFloorItemAdded(info)
	for info: Dictionary in _view.mobs.values():
		_onMobSpawned(info, false)
	for info: Dictionary in _view.players.values():
		_onPlayerAppeared(info, false)


func _addMapEffects() -> void:
	for object in map.objects:
		if object.type != 'PARTICLE_EFFECT':
			continue
		var effect := TmwParticles.create(TmwData.path(object.name))
		if effect:
			# o ponto do objeto é o do chão, e a origem do efeito fica acima do pé
			effect.position = (object.rect as Rect2).position - Vector2(0, TmwSprite.FOOT_Y)
			map.addBeing(effect)
			effects.append(effect)


## Se a tela mostra o mapa do WorldView: o mesmo mapa, na mesma cópia.
func isCurrent() -> bool:
	return _view.mapId == mapId and _view.instanceId == instanceId


# --- Consultas --------------------------------------------------------------

## Se o [param being] está no jogo: visível e, se é monstro, vivo (o morto
## continua na tela até a flecha que o matou chegar).
func isPresent(being: TmwBeing) -> bool:
	return is_instance_valid(being) and being.is_visible_in_tree() and not being.leaving \
			and not (being is TmwMob and _dying.has(being as TmwMob))


## O ser com o mouse em cima (NPC, senão monstro, senão item, senão outro
## jogador), ou null.
func beingUnderMouse() -> TmwBeing:
	for list: Dictionary in [npcs, mobs, floorItems, players]:
		for being: TmwBeing in list.values():
			if being.model.hovered and isPresent(being):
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


## A distância, em tiles, do monstro [param mobId] ao jogador (-1 = fora da
## tela, ou andando: aí ele ainda não chegou ao tile dele no servidor). É o
## [member GladeMobMemory.mobDistance].
func mobDistance(mobId: int) -> int:
	var mob := _mobOf(mobId)
	if not mob or mob.isWalking():
		return -1
	return MapGrid.distance(cellOf(mob), map.cellAt(player.position))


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
	if not isCurrent() or not npcs.has(npcId):
		return
	if enabled:
		npcs[npcId].appear()
	else:
		npcs[npcId].visible = false


func _onNpcTalked(npcId: String, text: String) -> void:
	if isCurrent() and npcs.has(npcId):
		npcs[npcId].say(text)


func _onFloorItemAdded(info: Dictionary) -> void:
	if not isCurrent():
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
	if not isCurrent() or not floorItems.has(floorId):
		return
	var item := floorItems[floorId]
	floorItems.erase(floorId)
	item.visible = false
	beingGone.emit(item)
	item.queue_free()


# --- Monstros ---------------------------------------------------------------

## O monstro do id no mapa da tela, ou null.
func _mobOf(mobId: int) -> TmwMob:
	return mobs.get(mobId) if isCurrent() else null


## Nasceu ou renasceu. O nó do que renasce antes de cair é reaproveitado. Com
## [param appear], aparece aos poucos (o mapa que acabou de carregar, não).
func _onMobSpawned(info: Dictionary, appear := true) -> void:
	if not isCurrent():
		return
	var mob := _mobOf(info.id)
	appear = appear and (not mob or _dying.has(mob))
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
		if info.get('furious', false):
			mob.furious = true
			mob.displayName = tr('%s in a fury') % TmwMob.infoOf(info.mobClass).name
		map.addBeing(mob)
		if mob.furious:
			mob.emote(TmwEmote.ANGRY)
		mobs[info.id] = mob
	_dying.erase(mob)
	_pendingHits.erase(mob)
	mob.speed = map.tileSize.x * 1000.0 / maxi(info.speed, 1)
	mob.position = map.cellCenter(info.cell)
	_onMobWalked(info.id, info.path)
	if appear:
		mob.fadeIn()


func _onMobWalked(mobId: int, path: Array[Vector2i]) -> void:
	var mob := _mobOf(mobId)
	if not mob:
		return
	var points := PackedVector2Array()
	for cell in path:
		points.append(map.cellCenter(cell))
	mob.walk(points)


## O monstro sai do jogo na hora, mas só cai quando o dano que o matou aparece:
## com a flecha de um jogador voando, quando ela chega.
func _onMobDied(mobId: int) -> void:
	var mob := _mobOf(mobId)
	if not mob:
		return
	_dying[mob] = true
	_hitPlayerAt.erase(mobId)
	beingGone.emit(mob)
	for other: TmwOtherPlayer in players.values():
		other.avatar.stopAttack(mob)
	if _pendingHits.has(mob):
		get_tree().create_timer(DEATH_WAIT).timeout.connect(_showDeath.bind(mob))
	else:
		_showDeath(mob)


## O monstro saiu de perto, ou foi guardado: some aos poucos, sem cair.
func _onMobLeft(mobId: int) -> void:
	var mob := _mobOf(mobId)
	if not mob:
		return
	mobs.erase(mobId)
	_dying.erase(mob)
	_pendingHits.erase(mob)
	_hitPlayerAt.erase(mobId)
	beingGone.emit(mob)
	for other: TmwOtherPlayer in players.values():
		other.avatar.stopAttack(mob)
	mob.fadeOut()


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
	var time := m.corpseTime(roundi(map.tileSize.x * 1000.0 / m.speed))
	get_tree().create_timer(maxf(time - TmwBeing.FADE_TIME, 0.0)).timeout.connect(_fadeCorpse.bind(corpse))
	mobs.erase(m.mobId)
	m.queue_free()


## O corpo some aos poucos, como o ser ("Aparecer e sumir"), no fim do corpseTime.
# Sem tipo: o mapa pode ter trocado, e o corpo, saído com ele.
func _fadeCorpse(corpse) -> void:
	if not is_instance_valid(corpse):
		return
	var node := corpse as Node2D
	var tween := node.create_tween().set_parallel()
	for sprite in node.get_children():
		tween.tween_property(sprite, ^'fade', 0.0, TmwBeing.FADE_TIME)
	tween.chain().tween_callback(node.queue_free)


# --- Golpes -----------------------------------------------------------------

## Um jogador golpeou um monstro: ele mostra a animação, e o número sai quando o
## golpe acerta (com arco, quando a flecha chega). Sem ele na tela, na hora.
func _onPlayerHitMob(playerName: String, mobId: int, damage: int, hit: WorldChannel.Hit, delay: int) -> void:
	var mob := _mobOf(mobId)
	if not mob:
		return
	var avatar: TmwAvatar = null
	if playerName == _session.playerName:
		_startBattle()
		avatar = player.avatar
	elif players.has(playerName):
		avatar = players[playerName].avatar
	if avatar:
		_pendingHits[mob] = _pendingHits.get(mob, 0) + 1
		avatar.attack(mob, delay / 1000.0, _showHit.bind(mob, damage, hit))
	else:
		_splash(TmwSplashText.ofHit(damage, hit), mob.position)


## O golpe de um jogador acertou: mostra o número e, se era o último pendente, a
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
	if not mob:
		return
	var victim: Node2D = player if playerName == _session.playerName else players.get(playerName)
	if not victim:
		return
	if victim == player:
		_hitPlayerAt[mobId] = Time.get_ticks_msec()
		_startBattle()
	mob.attack(victim.position, delay / 1000.0)
	_splash(TmwSplashText.ofHit(damage, hit, true), victim.position)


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


# --- Os outros jogadores -----------------------------------------------------

## O outro jogador no mapa da tela, ou null.
func _otherOf(playerName: String) -> TmwOtherPlayer:
	return players.get(playerName) if isCurrent() else null


## Entrou no mapa, ou o warp o levou a outro tile dele. Com [param appear],
## aparece aos poucos (o mapa que acabou de carregar, não).
func _onPlayerAppeared(info: Dictionary, appear := true) -> void:
	if not isCurrent():
		return
	var other := _otherOf(info.name)
	appear = appear and not other
	if not other:
		other = TmwOtherPlayer.new()
		other.playerName = info.name
		other.grid = map.grid()
		other.name = 'player_%s' % info.name
		map.addBeing(other)
		players[info.name] = other
	other.avatar.wear(info.female, info.vars, info.equipment)
	other.avatar.setForm(info.transformMob)
	other.avatar.setSitting(info.sitting)
	other.place(info.get('point', map.cellCenter(info.cell)))
	if info.has('angle'):
		other.setMotion(info.point, info.velocity, info.angle)
	if info.dead:
		other.die()
	elif other.avatar.dead:
		other.avatar.revive()
	if appear:
		other.fadeIn()


## Saiu do mapa ou de perto: some aos poucos.
func _onPlayerLeft(playerName: String) -> void:
	var other := _otherOf(playerName)
	if not other:
		return
	players.erase(playerName)
	other.avatar.endAttack()  # antes de sumir: o dano do golpe que já saiu ainda aparece
	beingGone.emit(other)
	other.fadeOut()


func _onPlayerMoved(playerName: String, cell: Vector2i) -> void:
	var other := _otherOf(playerName)
	if other:
		other.stepTo(map.cellCenter(cell))


func _onPlayerMotionChanged(playerName: String, point: Vector2, velocity: Vector2, angle: int) -> void:
	var other := _otherOf(playerName)
	if other:
		other.setMotion(point, velocity, angle)


func _onPlayerVarChanged(playerName: String, varName: String, value: Variant) -> void:
	var other := _otherOf(playerName)
	var type: Variant = PlayerSession.LOOK_VARS.find_key(varName)
	if other and type != null:
		other.avatar.setLook(type, value)


func _onPlayerEquipChanged(playerName: String, item: int, pos: int, equipped: bool) -> void:
	var other := _otherOf(playerName)
	if other:
		other.avatar.equip(item, pos, equipped)


func _onPlayerSitChanged(playerName: String, sitting: bool) -> void:
	var other := _otherOf(playerName)
	if other:
		other.avatar.setSitting(sitting)


func _onPlayerDied(playerName: String) -> void:
	var other := _otherOf(playerName)
	if other:
		other.die()


func _onPlayerRespawned(playerName: String) -> void:
	var other := _otherOf(playerName)
	if other:
		other.avatar.revive()


func _onPlayerTransformChanged(playerName: String, mobClass: int) -> void:
	var other := _otherOf(playerName)
	if other:
		other.avatar.setForm(mobClass)


## Quem fala perto fala também sobre a cabeça (os outros canais, só no GladeChat).
func _onChatReceived(channel: String, sender: String, text: String) -> void:
	if channel != '':
		return
	if sender == _session.playerName:
		player.say(text)
		return
	var other := _otherOf(sender)
	if other and not isSilenced.call(sender):
		other.say(text)


# --- O jogador --------------------------------------------------------------

## O estado do jogador chegou: mostra o que ele é e veste (o resto vem pelo
## equipChanged).
func _onEntered() -> void:
	player.avatar.wear(_session.female, _session.vars, _session.equipment)
	player.avatar.setForm(_session.transformMob)
	player.avatar.setSitting(_session.sitting)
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
	_notice(tr('+%s exp') % GladeNumber.text(amount), TmwSplashText.COLOR_EXP, true)


func _onLeveledUp(level: int) -> void:
	_notice(tr('level %d!') % level, TmwSplashText.COLOR_LEVEL)


func _onPickedUp(item: int, amount: int) -> void:
	_notice(GladeContent.items.displayNameOf(item) + (' x' + GladeNumber.text(amount) if amount > 1 else ''), TmwSplashText.COLOR_PICKUP)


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
	var missing := GladeContent.items.listText(spell.missingItems(_session.items)) if spell else ''
	return tr('Missing: %s') % missing if missing else tr('Missing an item for this spell.')
