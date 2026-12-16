class_name TmwControl
extends Node2D
## O que o jogador manda fazer: clique, mira, ataque, automático, conversa,
## pegar do chão e o alvo das magias, pelo mouse, pelo teclado e pelo controle. Pede tudo à
## PlayerSession e pergunta ao TmwWorld quem está onde. Os comandos, um por um,
## em docs/cliente-tmwBr.md, "O controle".
##   control.setup(session)     # uma vez, antes do session.enter(...)
##
## Usa as ações move_*, interact, attack, pickup e sit do projeto. Na cena, fica antes
## da interface, que assim recebe as teclas e os cliques primeiro (a
## GladeShortcuts fica com os botões do controle quando o LT está apertado).

## Mudou o [member selected] ou o [member auto].
signal selectionChanged
## Não há caminho até o [param being]: o jogador desistiu dele.
signal unreachable(being: TmwBeing)

const Stat = PlayerSession.Stat
## Distância máxima, em tiles (no quadrado em volta, como o tmwa conta), do
## jogador ao NPC para falar com ele.
const TALK_RANGE := 2
## O mesmo para o NPC aonde não dá para chegar perto (ver _canTalkFrom): o que o
## servidor aceita (Map.isNpcNear, o npc_checknear do eAthena; o ManaVerse não
## confere).
const TALK_AREA := MapGrid.AREA_SIZE + 1
## Para pegar um item do chão (o clif_parse_TakeItem).
const TAKE_RANGE := 1
## O ponto que decide o NPC mais perto fica esta distância à frente do jogador,
## para preferir quem está na frente a quem está atrás.
const FRONT := 24.0
## Raio da mira do botão direito, em tiles.
const AIM_RADIUS := 2.0
## Raio da ação attack e do automático, em tiles.
const AUTO_RADIUS := 9.0
## Quanto o automático passa do AUTO_RADIUS, em tiles, atrás do que os monstros
## mortos na beirada largaram.
const LOOT_MARGIN := 2.0
## Depois de matar, o automático espera isto, em ms, o que o monstro larga cair
## (o servidor demora 500, o Mob.DROP_DELAY).
const LOOT_WAIT := 700
## O atalho do automático: a attack apertada de novo em até DOUBLE_TAP ms e
## segurada por AUTO_HOLD ms (ver _holdForAuto).
const DOUBLE_TAP := 400
const AUTO_HOLD := 500
## Quem golpeou o jogador há até isso, em ms, é a preferência da mira: dois
## golpes do monstro mais lento, com folga (ver _priority).
const RECENT_HIT := 5000
## O clique num ser que se arrasta mais que isso (pixels da tela) vira um clique
## no chão segurado (senão, a câmera andando mudaria o tile do mouse).
const DRAG := 8.0
## O aviso do movimento aos outros (ver _reportMotion), em ms: o intervalo mínimo
## entre dois, e de quanto em quanto tempo ele se repete enquanto o jogador anda.
const MOTION_INTERVAL := 100
const MOTION_REFRESH := 250
## A velocidade só conta como outra se muda mais que isso (pixels por segundo).
const MOTION_CHANGE := 16.0
const NO_CELL := MapGrid.NO_CELL
const SELECT_COLOR := Color(1, 1, 1, 0.8)
const ATTACK_COLOR := Color(1, 0.3, 0.2, 0.9)

## O que fazer ao chegar perto do [member target].
enum Action { TALK, ATTACK, TAKE }
## O automático (o comando "preso" pelo Shift, ver _followAuto): sem alvo, vai
## sozinho ao próximo e, quando não há nenhum, espera aparecer. O ATTACK também
## pega os itens do chão; o TAKE, só eles.
enum Auto { NONE, ATTACK, TAKE }

@export var map: TmxMap
## O jogador (tmwPlayer.tscn).
@export var player: TmwPlayer
@export var world: TmwWorld
## Quem a mira pula (null = ninguém).
@export var memory: TmwMobMemory
## Aberta, o jogador não anda nem clica.
@export var dialogBox: DialogBox

## Trocando de mapa (quem troca liga e desliga): o jogador não clica nem avisa o
## servidor, que já o pôs no mapa novo, mas continua andando no antigo.
var changingMap := false
## Digitando (o chat aberto): as teclas não andam nem repetem comandos; o mouse
## continua valendo.
var typing := false:
	set(value):
		typing = value
		player.readKeys = not value
## O ser selecionado (Shift + clique, ou o alvo do ataque).
var selected: TmwBeing
## O NPC destacado, com quem a ação interact fala (null = ninguém perto).
var highlighted: TmwNpc
## O ser até onde o jogador está indo, ou que está golpeando (null = nenhum).
var target: TmwBeing
var action := Action.TALK
var auto := Auto.NONE

var _session: PlayerSession
## O tile do alvo quando o caminho foi feito (se ele andar, o caminho é refeito).
var _targetCell := Vector2i.ZERO
## Já pediu o ataque ao chegar perto (de novo só se o monstro se afastar: aí o
## servidor para o ataque).
var _attacking := false
## Botão esquerdo segurado desde um clique no mapa: o destino segue o mouse (o
## tile do último caminho em _mouseCell). No clique num ser, só depois de
## arrastar (_dragging; _pressedAt é onde o botão desceu, na tela).
var _holding := false
var _dragging := false
var _pressedAt := Vector2.ZERO
var _mouseCell := Vector2i.ZERO
## Botão direito segurado desde um clique no mapa (ver _repeatAim).
var _holdingAim := false
## O centro do raio do automático (o ponto do clique, em coordenadas globais):
## fixo, para o jogador não ir vagando pelo mapa.
var _autoCenter := Vector2.ZERO
## Voltando ao centro do automático (ver _returnToCenter), e o tile onde a última
## volta acabou: se o centro não se alcança, é o mais perto dele.
var _returning := false
var _returnedTo := NO_CELL
## Até quando (Time.get_ticks_msec) esperar o que o último morto larga.
var _lootUntil := 0
## Quando a attack foi apertada por último, e desde quando o segundo aperto está
## segurado (0 = não está).
var _attackTapAt := -DOUBLE_TAP
var _autoHoldAt := 0
## Os seres que o comando segurado e o automático pulam: até onde não deu para
## chegar, e o item já pedido (o servidor pode não dar). Senão, tentariam a cada
## quadro. Esvazia a cada comando novo.
var _skipped: Array[TmwBeing] = []
## O último movimento avisado, e quando (Time.get_ticks_msec).
var _sentVelocity := Vector2.ZERO
var _sentAngle := 90
var _sentMotionAt := -MOTION_INTERVAL
## O centro do círculo da mira, para depurar (INF = escondido).
var _circle := Vector2.INF


func _init() -> void:
	z_index = 100  # os círculos da mira e do automático, por cima do mapa e dos seres
	# antes do jogador: ele anda já com o canWalk e o caminho deste quadro
	process_physics_priority = -1


## Uma vez, antes do [method PlayerSession.enter].
func setup(session: PlayerSession) -> void:
	_session = session
	session.died.connect(cancel)
	world.beingGone.connect(_onBeingGone)
	if memory:
		memory.ignoredChanged.connect(_onIgnoredChanged)


func _physics_process(_delta: float) -> void:
	var free := isFree()
	player.canWalk = free or (changingMap and not _isTalking())
	_highlight(_npcInReach() if free else null)
	if not free:
		_reportMotion()
		return
	var walking := player.isWalkingByInput()
	if walking:
		cancel()
	if _session.sitting and (walking or player.isFollowingPath()):
		_session.stand()
	# o servidor decide se o tile é de um warp (e aí a troca de mapa já começou)
	_session.moveTo(map.cellAt(player.position))
	_reportMotion()
	if isFree():
		_dragDestination()
		_followTarget()
	# depois do _followTarget, que esquece o alvo morto e começa a conversa
	if isFree():
		_repeatAim()
		if not walking:
			_holdForAuto()
			_repeatAttack()
		_repeatPickup()
		_followAuto()


## Avisa como os outros devem ver o jogador (PlayerSession.reportMotion), quando
## ele começa a andar, muda de rumo, para ou se vira. A parada sai na hora: o
## atraso dela o faria passar do ponto e voltar na tela dos outros.
func _reportMotion() -> void:
	if not _session or world.mapId == '' or changingMap:
		return
	var velocity := player.walkingVelocity()
	var way := velocity if velocity else player.avatar.facing()
	var angle := posmod(roundi(rad_to_deg(way.angle())), 360)
	var elapsed := Time.get_ticks_msec() - _sentMotionAt
	var due := false
	if not velocity:
		due = _sentVelocity != Vector2.ZERO or (angle != _sentAngle and elapsed >= MOTION_INTERVAL)
	elif velocity.distance_to(_sentVelocity) > MOTION_CHANGE:
		due = elapsed >= MOTION_INTERVAL
	else:
		due = elapsed >= MOTION_REFRESH
	if not due:
		return
	_sentVelocity = velocity
	_sentAngle = angle
	_sentMotionAt = Time.get_ticks_msec()
	_session.reportMotion(player.position, velocity, angle)


## Se o jogador pode receber um comando agora: está num mapa, vivo e sem conversa.
func isFree() -> bool:
	return _session != null and world.mapId != '' and not changingMap and not _isTalking() and not _session.isDead()


func _isTalking() -> bool:
	return _session.isTalking() or (dialogBox != null and dialogBox.visible)


# --- Comandos ---------------------------------------------------------------

## Anda até o [param cell], desviando das paredes, e esquece o alvo.
func walkTo(cell: Vector2i) -> void:
	_forgetTarget()
	_mouseCell = cell
	_walkPath(cell)


## Vai até o [param being] para a [param newAction]. Se já era isso, não faz nada.
func goTo(being: TmwBeing, newAction: Action) -> void:
	if being == target and newAction == action:
		return
	_forgetTarget()
	_returning = false
	target = being
	action = newAction
	_targetCell = world.cellOf(being)
	if not _isInRange(map.cellAt(player.position)):
		_walkPath(_targetCell)


## Ataca um monstro (menos os servos e os ignorados) com o corpo até [param radius] tiles do [param center]
## (coordenadas globais): o de menor _priority e, entre eles, o mais perto do
## [param from] (sem ele, do centro). Devolve se achou (sem nenhum, nada muda).
func aimAt(center: Vector2, radius: float, from := Vector2.INF) -> bool:
	if from == Vector2.INF:
		from = center
	var best: TmwMob = null
	var bestDist := INF
	var bestPriority := 99
	for mob: TmwMob in world.mobs.values():
		if mob.bodyCenter().distance_to(center) > radius * map.tileSize.x or mob in _skipped or not _canAim(mob):
			continue
		var dist := mob.bodyCenter().distance_to(from)
		var priority := _priority(mob)
		if priority < bestPriority or (priority == bestPriority and dist < bestDist):
			best = mob
			bestDist = dist
			bestPriority = priority
	if not best:
		return false
	_attackMob(best)
	return true


func _attackMob(mob: TmwMob) -> void:
	select(mob, ATTACK_COLOR)
	goTo(mob, Action.ATTACK)


## Se a mira pode escolher o [param mob]: vivo, e nem servo nem ignorado.
func _canAim(mob: TmwMob) -> bool:
	return world.isPresent(mob) and not world.isServant(mob) and not (memory and memory.isIgnored(mob.monster))


## Liga o automático [param mode] em volta do [param center] (coordenadas globais).
func startAuto(mode: Auto, center: Vector2) -> void:
	auto = mode
	_autoCenter = center
	_skipped.clear()
	_returning = false
	_returnedTo = NO_CELL
	queue_redraw()
	selectionChanged.emit()


func stopAuto() -> void:
	if auto != Auto.NONE:
		auto = Auto.NONE
		queue_redraw()
		selectionChanged.emit()


## Marca o [param being] na [param color] (null = tira a seleção).
func select(being: TmwBeing, color := SELECT_COLOR) -> void:
	if is_instance_valid(selected):
		selected.selected = false
	selected = being
	if being:
		being.markColor = color
		being.selected = true
	selectionChanged.emit()


## Lança a magia [param word]: a que aceita monstro, no selecionado; as outras (e
## a que também aceita jogador, sem monstro selecionado), no próprio jogador.
func castSpell(word: String) -> void:
	var spell: SpellInfo = _session.spells.get(word)
	var mobId := 0
	if spell and spell.target in [SpellInfo.Target.MOB, SpellInfo.Target.BEING] \
			and is_instance_valid(selected) and selected is TmwMob:
		mobId = (selected as TmwMob).mobId
	_session.castSpell(word, '', mobId)


## Senta (parando o que ia fazer) ou levanta.
func toggleSit() -> void:
	if _session.sitting:
		_session.stand()
	elif not player.isWalkingByInput():
		cancel()
		player.stop()
		_session.sit()


## Esquece o que o jogador ia fazer: o alvo (e para o ataque), os botões
## segurados e o automático. A seleção e o caminho ficam.
func cancel() -> void:
	_forgetTarget()
	_holding = false
	_autoHoldAt = 0
	_stopAim()
	stopAuto()


## Para a troca de mapa, com os seres antigos ainda na tela: o [method cancel],
## e para o jogador e tira a seleção e o destaque.
func clear() -> void:
	cancel()
	select(null)
	_highlight(null)
	_skipped.clear()
	player.stop()


# --- Ir até o alvo ----------------------------------------------------------

## Vai até o [member target] e, perto dele, faz a [member action].
func _followTarget() -> void:
	if target and not world.isPresent(target):
		_forgetTarget()
	if not target:
		return
	var cell := map.cellAt(player.position)
	if _isInRange(cell) or _canTalkFrom(cell):
		# termina o passo no centro do tile, como no TMW
		if player.isFollowingPath() and player.destination() != map.cellCenter(cell):
			player.walk(PackedVector2Array([map.cellCenter(cell)]))
		if not player.isFollowingPath():
			player.avatar.faceTo(target.position)
			_act()
		return
	_attacking = false
	var targetCell := world.cellOf(target)
	if targetCell != _targetCell:
		_targetCell = targetCell
		_walkPath(targetCell)
	elif not player.isFollowingPath():
		# chegou ao fim do caminho e não ficou perto: não tem como chegar
		var being := target
		if being not in _skipped:
			_skipped.append(being)
		_forgetTarget()
		unreachable.emit(being)
		if auto == Auto.ATTACK and being is TmwMob and world.hasHitPlayer(being as TmwMob, RECENT_HIT):
			_returnToCenter()


func _act() -> void:
	var being := target
	match action:
		Action.TALK:
			_talk(being as TmwNpc)
		Action.TAKE:
			_forgetTarget()
			_take(being as TmwFloorItem)
		Action.ATTACK when not _attacking:
			_attacking = true
			_session.attack((being as TmwMob).mobId)


## Se do [param cell] o jogador já alcança o alvo (para a ação dele).
func _isInRange(cell: Vector2i) -> bool:
	var reach := TALK_RANGE
	if action == Action.TAKE:
		reach = TAKE_RANGE
	elif action == Action.ATTACK:
		reach = _session.getStat(Stat.ATTACK_RANGE)
	return MapGrid.distance(cell, world.cellOf(target)) <= reach


## O NPC aonde não dá para chegar perto (atrás de um balcão, ou noutra parte do
## mapa): parado no fim do caminho, se o [param cell] já é o mais perto a que se
## chega (o fim de um caminho novo dali), fala dali, a até TALK_AREA tiles.
func _canTalkFrom(cell: Vector2i) -> bool:
	if action != Action.TALK or player.isFollowingPath() or MapGrid.distance(cell, world.cellOf(target)) > TALK_AREA:
		return false
	var path := map.findPath(cell, world.cellOf(target))
	return path.is_empty() or path[-1] == cell


func _walkPath(cell: Vector2i) -> void:
	var points := PackedVector2Array()
	for step in map.findPath(map.cellAt(player.position), cell):
		points.append(map.cellCenter(step))
	# o primeiro é o tile em que ele já está: vai direto para o seguinte
	if points.size() > 1:
		points.remove_at(0)
	player.walk(points)


func _forgetTarget() -> void:
	if not target:
		return
	target = null
	_attacking = false
	if action == Action.ATTACK:
		_session.stopAttack()
		player.avatar.stopAttack()


func _talk(npc: TmwNpc) -> void:
	cancel()
	player.stop()
	player.avatar.faceTo(npc.position)
	_session.talk(npc.npcId)


## Pede o item ao servidor, uma vez só: ele entra nos _skipped.
func _take(item: TmwFloorItem) -> void:
	_skipped.append(item)
	_session.takeItem(item.floorId)


## Um monstro morreu ou um item saiu do chão: deixa de ser o alvo na hora (o
## automático já passa ao próximo).
func _onBeingGone(being: TmwBeing) -> void:
	_skipped.erase(being)
	if being == selected:
		select(null)
	if being == target:
		if action == Action.ATTACK:
			_lootUntil = Time.get_ticks_msec() + LOOT_WAIT
		_forgetTarget()


## O jogador passou a ignorar a classe do alvo: para de atacá-lo, e ele continua
## só selecionado (para dar para desfazer).
func _onIgnoredChanged(mobClass: int) -> void:
	if not memory.isIgnored(mobClass):
		return
	if target is TmwMob and (target as TmwMob).monster == mobClass:
		_forgetTarget()
		if player.isFollowingPath():
			player.walk(PackedVector2Array([map.cellCenter(map.cellAt(player.position))]))
	if is_instance_valid(selected) and selected is TmwMob and (selected as TmwMob).monster == mobClass:
		select(selected)


# --- Os comandos segurados e o automático -----------------------------------

## Com o botão esquerdo segurado, o destino vai para o tile do mouse (que muda
## também quando a câmera anda).
func _dragDestination() -> void:
	if not _holding:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_holding = false
		return
	if not _dragging:
		_dragging = get_viewport().get_mouse_position().distance_to(_pressedAt) > DRAG
		if not _dragging:
			return
	var cell := _cellUnderMouse()
	if cell != _mouseCell or target:
		walkTo(cell)


## Com o botão direito segurado e sem alvo (ele morreu, ou o clique não pegou
## ninguém), mira de novo no mouse.
func _repeatAim() -> void:
	if not _holdingAim:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_stopAim()
	elif not target:
		_aimAtMouse()


## Com a ação attack segurada e sem alvo, mira de novo em volta do jogador (no
## automático, quem escolhe é ele).
func _repeatAttack() -> void:
	if _attackHeld() and not target and auto == Auto.NONE:
		_aimAround()


## Um toque na attack e, logo depois, ela segurada: liga o automático em volta do
## jogador.
func _holdForAuto() -> void:
	if not _autoHoldAt:
		return
	if not _attackHeld():
		_autoHoldAt = 0
	elif Time.get_ticks_msec() - _autoHoldAt >= AUTO_HOLD:
		_autoHoldAt = 0
		startAuto(Auto.ATTACK, player.global_position)


## Com o LT (a camada da GladeShortcuts), os botões são atalhos.
func _attackHeld() -> bool:
	return not typing and Input.is_action_pressed('attack') and not GladeShortcuts.layerHeld()


## Com a ação pickup segurada, pega o que fica perto (o jogador andando, ou os
## itens que caem em volta).
func _repeatPickup() -> void:
	if not typing and Input.is_action_pressed('pickup') and not target and not GladeShortcuts.layerHeld():
		_takeNear()


## Sem alvo, vai ao próximo, o mais perto do jogador: quem o está golpeando (até
## de fora da zona), senão um item, senão outro monstro (pela _priority), os dois
## a até AUTO_RADIUS tiles do _autoCenter. Sem nenhum, espera na zona.
func _followAuto() -> void:
	if auto == Auto.NONE or target:
		return
	if auto == Auto.ATTACK:
		var hitter := _nearestHitter()
		if hitter:
			_attackMob(hitter)
			return
		if _returning:
			if player.isFollowingPath():
				return
			_returning = false
			_returnedTo = map.cellAt(player.position)
	var item := _nearestItem()
	if item:
		goTo(item, Action.TAKE)
	elif auto == Auto.ATTACK and Time.get_ticks_msec() >= _lootUntil \
			and not aimAt(_autoCenter, AUTO_RADIUS, player.global_position) \
			and (_isOutsideZone() or _isHitByUnreachable()):
		_returnToCenter()


## Quem golpeou o jogador há pouco, o mais perto dele, ou null. O pulado só vale
## já no alcance da arma: não precisa de caminho.
func _nearestHitter() -> TmwMob:
	var cell := map.cellAt(player.position)
	var best: TmwMob = null
	var bestDist := INF
	for mob: TmwMob in world.mobs.values():
		if not world.hasHitPlayer(mob, RECENT_HIT) or not _canAim(mob) \
				or (mob in _skipped and MapGrid.distance(cell, world.cellOf(mob)) > _session.getStat(Stat.ATTACK_RANGE)):
			continue
		var dist := mob.position.distance_to(player.position)
		if dist < bestDist:
			best = mob
			bestDist = dist
	return best


func _isOutsideZone() -> bool:
	return player.global_position.distance_to(_autoCenter) > AUTO_RADIUS * map.tileSize.x


func _isHitByUnreachable() -> bool:
	return _skipped.any(func(being: TmwBeing) -> bool:
		return being is TmwMob and world.hasHitPlayer(being as TmwMob, RECENT_HIT))


## Anda até o centro do automático, sem parar para os itens nem para quem não o
## está golpeando.
func _returnToCenter() -> void:
	var cell := map.cellAt(player.position)
	var center := map.cellAt(map.to_local(_autoCenter))
	if cell in [center, _returnedTo]:
		return
	_walkPath(center)
	_returning = true


# --- Escolher o alvo --------------------------------------------------------

## A preferência da mira (menor = melhor): 0 é o já marcado, 1 quem golpeou o
## jogador há pouco, 2 o agressivo e 3 os outros.
func _priority(mob: TmwMob) -> int:
	if mob == selected:
		return 0
	if world.hasHitPlayer(mob, RECENT_HIT):
		return 1
	return 2 if world.isAggressive(mob) else 3


## A mira do botão direito. Com Depurar > Formas de Colisão Visíveis, mostra o
## círculo até soltar o botão.
func _aimAtMouse() -> bool:
	var center := get_global_mouse_position()
	if get_tree().debug_collisions_hint:
		_circle = to_local(center)
		queue_redraw()
	return aimAt(center, AIM_RADIUS)


func _aimAround() -> void:
	aimAt(player.global_position, AUTO_RADIUS)


func _stopAim() -> void:
	_holdingAim = false
	if _circle != Vector2.INF:
		_circle = Vector2.INF
		queue_redraw()


func _draw() -> void:
	if auto == Auto.ATTACK:
		draw_arc(to_local(_autoCenter), AUTO_RADIUS * map.tileSize.x, 0.0, TAU, 96, ATTACK_COLOR, 1.0)
	if _circle != Vector2.INF:
		draw_arc(_circle, AIM_RADIUS * map.tileSize.x, 0.0, TAU, 48, ATTACK_COLOR, 1.0)
		draw_circle(_circle, 1.5, ATTACK_COLOR)


## O item no chão mais perto do jogador, dentro do raio do automático.
func _nearestItem() -> TmwFloorItem:
	var cell := map.cellAt(player.position)
	var center := map.cellAt(map.to_local(_autoCenter))
	var radius := AUTO_RADIUS + (LOOT_MARGIN if auto == Auto.ATTACK else 0.0)
	var best: TmwFloorItem = null
	var bestDist := INF
	for item: TmwFloorItem in world.floorItems.values():
		if MapGrid.distance(item.cell, center) > radius or item in _skipped or not world.isPresent(item):
			continue
		var dist := Vector2(item.cell - cell).length_squared()
		if dist < bestDist:
			best = item
			bestDist = dist
	return best


## Pede o item do tile do jogador ou, sem ele, um dos 8 em volta (o pickUpItems
## do ManaVerse).
func _takeNear() -> void:
	var cell := map.cellAt(player.position)
	var cells: Array[Vector2i] = [cell]
	for y in range(-1, 2):
		for x in range(-1, 2):
			if x or y:
				cells.append(cell + Vector2i(x, y))
	for near in cells:
		var item := world.floorItemAt(near)
		if item and item not in _skipped:
			_take(item)
			return


## O NPC visível mais perto do ponto à frente do jogador, até TALK_RANGE tiles dele.
func _npcInReach() -> TmwNpc:
	var point := player.position + player.avatar.facing() * FRONT
	var cell := map.cellAt(player.position)
	var best: TmwNpc = null
	var bestDist := INF
	for npc: TmwNpc in world.npcs.values():
		if not world.isPresent(npc) or MapGrid.distance(cell, world.cellOf(npc)) > TALK_RANGE:
			continue
		var dist := point.distance_squared_to(npc.position)
		if dist < bestDist:
			best = npc
			bestDist = dist
	return best


func _highlight(npc: TmwNpc) -> void:
	if npc == highlighted:
		return
	if highlighted:
		highlighted.highlighted = false
	highlighted = npc
	if highlighted:
		highlighted.highlighted = true


func _cellUnderMouse() -> Vector2i:
	return map.cellAt(map.get_local_mouse_position())


# --- Entrada ----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed('interact') and highlighted and isFree():
		get_viewport().set_input_as_handled()
		_talk(highlighted)
	elif event.is_action_pressed('attack') and isFree():
		get_viewport().set_input_as_handled()
		_skipped.clear()
		var now := Time.get_ticks_msec()
		_autoHoldAt = now if now - _attackTapAt <= DOUBLE_TAP else 0
		_attackTapAt = now
		_aimAround()
	elif event.is_action_pressed('pickup') and isFree():
		# depois da interact: o A do controle perto de um NPC fala com ele
		get_viewport().set_input_as_handled()
		_skipped.clear()
		_takeNear()
	elif event.is_action_pressed('sit') and isFree():
		get_viewport().set_input_as_handled()
		toggleSit()
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		# consumido: o picking de física (que vem depois) não recebe o clique. Os
		# seres só dizem se o mouse está em cima (TmwBeing.hovered).
		get_viewport().set_input_as_handled()
		if event.pressed:
			_click(event)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_holding = false
		else:
			_stopAim()


## Clique no mapa (fora da interface).
func _click(event: InputEventMouseButton) -> void:
	if not isFree():
		return
	var being := world.beingUnderMouse()
	if event.shift_pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		# o monstro do mouse; sem ele, o _followAuto escolhe em volta do clique
		startAuto(Auto.ATTACK, get_global_mouse_position())
		if not _aimAtMouse():
			_forgetTarget()
	elif event.shift_pressed and being is TmwFloorItem:
		startAuto(Auto.TAKE, get_global_mouse_position())
		goTo(being, Action.TAKE)
	elif event.shift_pressed:
		select(being)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		stopAuto()
		_holdingAim = true
		_skipped.clear()
		_aimAtMouse()
	else:
		stopAuto()
		_stopAim()
		_holding = true
		_pressedAt = event.position
		_mouseCell = _cellUnderMouse()
		_dragging = being is not TmwNpc and being is not TmwFloorItem
		if being is TmwNpc:
			goTo(being, Action.TALK)
		elif being is TmwFloorItem:
			goTo(being, Action.TAKE)
		else:
			walkTo(_mouseCell)
