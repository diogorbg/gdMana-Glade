class_name PlayerLife extends PlayerItems
## A vida e a mana do jogador, a morte, a invencibilidade, o ponto de retorno
## e o warp. Uma camada do PlayerServer (ver PlayerBase).

## Tile onde o jogador está no mapa (o x, y do eAthena). Quem anda é o
## cliente: ele avisa cada tile novo com moveTo(). O warp muda direto.
@export var cell := Vector2i.ZERO:
	set(value):
		cell = value
		if not velocity: point = MapGrid.centerOf(value)
## Onde os outros o veem (setMotion): o ponto, em pixels do mapa, a velocidade,
## em pixels por segundo (zero = parado), e para onde está virado, em graus (0 =
## direita, 90 = baixo). Só para o desenho: as regras usam o cell. Não se salva.
var point := MapGrid.centerOf(Vector2i.ZERO)
var velocity := Vector2.ZERO
var angle := 90
## O ponto de retorno (o save_point do eAthena): o mapa (o nome do nó Map) e
## o tile para onde o jogador volta no respawn() e no warp('SavePoint'). Muda
## pelo savePoint(). Vazio = o respawn deixa o jogador onde está.
@export var saveMap := ''
@export var saveCell := Vector2i.ZERO
## O mapa (o nome do nó Map) em que o jogador estava quando foi salvo: quem
## o carrega (fromData) o põe nele. Fora de um mapa, é o que o toData salva.
var loadedMap := ''
## Até quando (Time.get_ticks_msec()) os monstros ignoram o jogador: o
## invincible_timer do eAthena, de INVINCIBLE_TIME ao entrar no jogo e ao
## chegar pelo warp (e pelo respawn). Acaba antes se ele anda (moveTo), usa um
## item ou ataca (quem ataca chama o endInvincible()). Ver isInvincible().
var invincibleUntil := 0
## A forma de monstro (monTransform): a classe (0 = nenhuma), até quando dura
## (Time.get_ticks_msec()) e o dano que ainda aguenta (0 = sem limite). Não
## se salva.
var transformMob := 0
var transformEnds := 0
var transformHpLeft := 0
## Sentado (sit): a vida e a mana voltam no dobro da velocidade. Não se salva.
var sitting := false
## O NPC (npcId) em cuja área de toque o jogador está e que já rodou o
## _onTouch: o areanpc_id do eAthena ('' = nenhum).
var _touchedNpc := ''
## Quando (Time.get_ticks_msec()) o jogador entrou no último tile andando (o
## moveTo): é por ele que o servidor sabe se ele está andando (_isWalking()).
var _movedAt := -WALK_STEP * 2
## A vida que volta sozinha: o tempo parado acumulado (o hp_sub), o da mana (o
## sp_sub) e a hora da última conta (ver _process).
var _hpSub := 0
var _spSub := 0
var _healTick := 0

# --- Vida e mana ----------------------------------------------------------
# Funções do personagem ficam só aqui, sem atalho no ScriptRes: o NPC chama
# player.heal(...). Serão muitas, e o ScriptRes não precisa repetir todas.

## heal do eAthena (o pc_heal): soma `hpAmount` à vida e `spAmount` à mana
## (negativo tira), sem passar do máximo nem de 0. A vida que chega a 0 mata
## (como lá). O morto não é curado: quem o traz de volta é o respawn().
func heal(hpAmount: int, spAmount := 0) -> void:
	if isDead():
		debugVar('%s está morto: heal ignorado.' % playerName)
		return
	var hpBefore := hp
	var spBefore := sp
	hp = clampi(hp + hpAmount, 0, maxHp)
	sp = clampi(sp + spAmount, 0, maxSp)
	debugVar('hp %d -> %d/%d, sp %d -> %d/%d' % [hpBefore, hp, maxHp, spBefore, sp, maxSp])
	if hp == 0: _die()

## percentheal do eAthena: como heal(), em porcentagem do máximo
## (100 = enche, -50 = tira metade).
func percentHeal(hpPercent: int, spPercent := 0) -> void:
	heal(int(maxHp * hpPercent / 100.0), int(maxSp * spPercent / 100.0))

## Do battle_athena.conf do TMW-BR: o death_penalty_type 1 tira, de quem morre
## do nível 20 em diante, death_penalty_base / 10000 da exp do próximo nível
## (50%). E o player_invincible_time, em ms.
const DEATH_PENALTY_LEVEL := 20
const DEATH_PENALTY_BASE := 5000
const INVINCIBLE_TIME := 5000

## O que o jogador perde ao morrer (regra do jogo, ver setupDeathPenalty).
static var _deathPenalty := Callable()

## Troca o que o jogador perde ao morrer: [param penalty] recebe (player, mob),
## com o Mob que deu o golpe (null = um script, um efeito), antes do sinal died.
## Sem ele (ou com Callable()), a exp do DEATH_PENALTY_BASE.
##   PlayerServer.setupDeathPenalty(func(p, mob): if mob: p.baseExp = 0)
static func setupDeathPenalty(penalty: Callable) -> void:
	_deathPenalty = penalty

## O pc_damage do eAthena: o golpe de um monstro (ou de outro jogador) tira
## `amount` da vida. Sem vida, o jogador morre (sinal died) e paga a penalidade
## (setupDeathPenalty), que recebe o [param mob] do golpe. O morto não leva dano.
## Diferente de lá, não para o jogador: quem anda é o cliente.
func takeDamage(amount: int, mob: Mob = null) -> void:
	if isDead() or amount <= 0: return
	stand()
	# para no 0: o cliente não vê a vida negativa (statusChanged)
	hp = maxi(hp - amount, 0)
	if transformHpLeft > 0:
		transformHpLeft -= amount
		if transformHpLeft <= 0: monTransformEnd()
	if hp <= 0: _die(mob)

## A parte da morte do pc_damage.
func _die(mob: Mob = null) -> void:
	hp = 0
	stand()
	if _deathPenalty.is_valid(): _deathPenalty.call(self, mob)
	elif baseLevel >= DEATH_PENALTY_LEVEL:
		var before := baseExp
		# como no C, a conta é em double e corta para inteiro
		baseExp = maxi(int(baseExp - nextBaseExp() * DEATH_PENALTY_BASE / 10000.0), 0)
		debugVar('%s: exp %d -> %d (penalidade da morte)' % [playerName, before, baseExp])
	endAllEffects()
	monTransformEnd()
	debugVar('%s morreu.' % playerName)
	died.emit()

## O "reviver" do aviso de morte do cliente (o clif_parse_Restart do eAthena):
## o jogador morto volta com metade da vida (a regra do Novice, com o
## restart_hp_rate 0 do TMW-BR) e a mana que tinha, e vai para o ponto de
## retorno (saveMap, saveCell; sem ele, fica onde está). Devolve false se ele
## não está morto (ou se o mapa do ponto não está carregado: aí ele revive onde está).
func respawn() -> bool:
	if not isDead():
		debugVar('%s não está morto: respawn ignorado.' % playerName)
		return false
	@warning_ignore("integer_division")
	hp = maxi(maxHp / 2, 1)
	debugVar('%s reviveu (hp %d/%d).' % [playerName, hp, maxHp])
	respawned.emit()
	if saveMap and warp(saveMap, saveCell.x, saveCell.y):
		return true
	_setInvincible()
	return not saveMap

## savepoint do eAthena: guarda o ponto de retorno (saveMap, saveCell), o
## tile (x, y) do mapa `mapId` (o nome do nó Map). Como lá, não confere se o
## mapa existe: quem confere é o warp, na hora de voltar.
func savePoint(mapId: String, x: int, y: int) -> void:
	saveMap = mapId
	saveCell = Vector2i(x, y)
	debugVar('%s: ponto de retorno %s (%d, %d)' % [playerName, mapId, x, y])

## O mapa, o tile e o ponto de retorno (ver PlayerBase.toData). Como o
## pc_makesavestatus, o morto é salvo já revivido (a vida do respawn), no
## ponto de retorno: ele volta vivo, sem o aviso de morte.
func toData() -> Dictionary:
	var data := super()
	var map := get_parent() as Map
	data.merge({map = String(map.name) if map else loadedMap, cell = cell,
		saveMap = saveMap, saveCell = saveCell})
	if isDead():
		@warning_ignore("integer_division")
		data.hp = maxi(maxHp / 2, 1)
		if saveMap: data.merge({map = saveMap, cell = saveCell}, true)
	return data

func fromData(data: Dictionary) -> bool:
	if not super(data): return false
	loadedMap = data.get('map', loadedMap)
	cell = data.get('cell', cell)
	saveMap = data.get('saveMap', saveMap)
	saveCell = data.get('saveCell', saveCell)
	return true

## O jogador como os outros do mapa o recebem (Map.playerList; o clif_set0078):
## {name, cell, female, vars (as públicas, com a aparência), equipment, sitting,
## dead, transformMob}, com os nomes da PlayerSession.
func info() -> Dictionary:
	return {'name': playerName, 'cell': cell, 'point': point, 'velocity': velocity, 'angle': angle, 'female': isFemale(), 'vars': publicVars(),
		'equipment': equipment.duplicate(), 'sitting': sitting, 'dead': isDead(), 'transformMob': transformMob}

## Se os monstros ignoram o jogador agora (ver invincibleUntil).
func isInvincible() -> bool:
	return Time.get_ticks_msec() < invincibleUntil

## Acaba a invencibilidade (o pc_delinvincibletimer): o jogador andou, usou
## um item ou atacou.
func endInvincible() -> void:
	if not isInvincible(): return
	invincibleUntil = 0
	invincibleChanged.emit(0)

func _setInvincible() -> void:
	invincibleUntil = Time.get_ticks_msec() + INVINCIBLE_TIME
	invincibleChanged.emit(INVINCIBLE_TIME)

# --- Forma de monstro ---------------------------------------------------------

## montransform do Hercules: o jogador toma a forma do monstro `mobClass` por
## `ms` milissegundos. Com `hpLimit` > 0 (só do gdMana), ela acaba também
## quando os golpes (takeDamage) tiram essa vida. Outra forma troca a atual, e
## a morte acaba com ela. Os monstros da mesma classe não o procuram
## (Mob._search). Devolve se começou.
##   player.monTransform(1002, 60000, player.maxHp / 4)
func monTransform(mobClass: int, ms: int, hpLimit := 0) -> bool:
	if not Registry.getMob(mobClass):
		_error('monTransform: a classe %d não está no Registry.setupMobs.' % mobClass)
		return false
	if ms <= 0 or hpLimit < 0:
		_error('monTransform: duração de %d ms, limite de %d de vida.' % [ms, hpLimit])
		return false
	if isDead():
		debugVar('%s está morto: monTransform ignorado.' % playerName)
		return false
	transformMob = mobClass
	transformEnds = Time.get_ticks_msec() + ms
	transformHpLeft = hpLimit
	debugVar('%s: forma do monstro %d por %d ms (limite de vida %d)' % [playerName, mobClass, ms, hpLimit])
	transformChanged.emit(mobClass)
	return true

## Volta o jogador à forma dele. Devolve se ele estava noutra.
func monTransformEnd() -> bool:
	if not transformMob: return false
	transformMob = 0
	transformEnds = 0
	transformHpLeft = 0
	debugVar('%s voltou à forma dele.' % playerName)
	transformChanged.emit(0)
	return true

## Acaba a forma cujo tempo passou (no _process do PlayerServer).
func _transformTick(now: int) -> void:
	if transformMob and now >= transformEnds: monTransformEnd()

## A vida e a mana que voltam com o tempo (o natural_heal do eAthena), em ms:
## a conta roda a cada NATURAL_HEAL_INTERVAL (o do map.h), e, do
## battle_athena.conf do TMW-BR, a vida volta a cada NATURAL_HEAL_HP_INTERVAL
## parado, e a mana, a cada NATURAL_HEAL_SP_INTERVAL (andando também).
const NATURAL_HEAL_INTERVAL := 500
const NATURAL_HEAL_HP_INTERVAL := 6000
const NATURAL_HEAL_SP_INTERVAL := 8000
## O passo do jogador, em ms por tile (o DEFAULT_WALK_SPEED do eAthena). Quem
## anda é o cliente, então o servidor só sabe do passo pelo moveTo: o jogador
## está andando se entrou num tile há menos de 2 passos (o da diagonal é 1,4).
const WALK_STEP := 150

## O pc_natural_heal_sub do eAthena, a cada NATURAL_HEAL_INTERVAL (o [param diff]
## é o tempo desde a última vez, em ms): o tempo parado se acumula (o hp_sub),
## e cada NATURAL_HEAL_HP_INTERVAL dele devolve nhealHp de vida. Andar zera a
## conta da vida (o walktimer), mas não a da mana, que devolve nhealSp a cada
## NATURAL_HEAL_SP_INTERVAL. Com a vida (ou a mana) cheia, a conta dela zera.
## Sentado, o tempo conta em dobro. Morto, nada volta. Ainda não há o peso (o natural_heal_weight_rate: lá, com
## metade do peso máximo, nada volta) nem os estados.
func _naturalHeal(diff: int) -> void:
	if isDead():
		_hpSub = 0
		_spSub = 0
		return
	if sitting: diff *= 2
	if hp >= maxHp or _isWalking():
		_hpSub = 0
	else:
		_hpSub += diff
		while _hpSub >= NATURAL_HEAL_HP_INTERVAL:
			_hpSub -= NATURAL_HEAL_HP_INTERVAL
			if hp + nhealHp <= maxHp:
				hp += nhealHp
			else:
				hp = maxHp
				_hpSub = 0
	if sp >= maxSp:
		_spSub = 0
	else:
		_spSub += diff
		while _spSub >= NATURAL_HEAL_SP_INTERVAL:
			_spSub -= NATURAL_HEAL_SP_INTERVAL
			if sp + nhealSp <= maxSp:
				sp += nhealSp
			else:
				sp = maxSp
				_spSub = 0

## Se o jogador está andando (o walktimer do eAthena), pelo último moveTo.
func _isWalking() -> bool:
	return Time.get_ticks_msec() - _movedAt < WALK_STEP * 2

# --- Sentar -----------------------------------------------------------------

## O sentar do cliente (o pc_setsit do eAthena). Andar, atacar, levar dano e
## morrer levantam; o warp não. Devolve se está sentado.
func sit() -> bool:
	if not _canAct('sit'): return false
	if not sitting:
		sitting = true
		sitChanged.emit(true)
	return true

## Levanta (o pc_setstand).
func stand() -> void:
	if not sitting: return
	sitting = false
	sitChanged.emit(false)

# --- Warp -----------------------------------------------------------------

## warp do eAthena: leva o jogador ao tile (x, y) do mapa `mapId` (o nome do
## nó Map, ex.: '007-4'), que pode ser o atual. Os mapas carregados são os
## irmãos do mapa do jogador (Map.getMap). Devolve false se o mapa não está
## carregado (o jogador fica onde está).
##
## Como no eAthena, o script continua depois do warp, e a conversa também:
## a próxima fala aparece no mapa novo. Trocando de mapa, as cópias dos outros
## NPCs são esquecidas (a próxima conversa com eles roda _onStart de novo).
## O mapa "SavePoint" (ou "Save") leva ao ponto de retorno (saveMap, saveCell;
## o x e o y são ignorados), e o "Random", a um tile livre sorteado do mapa
## atual (o pc_randomwarp; sem o Map.grid, não sai do lugar e devolve false).
## Como o pc_setpos, o destino em parede, fora do mapa ou o (0, 0) vira um tile
## livre sorteado do mapa de destino (Map.landingCell).
## Quem chega fica invencível por INVINCIBLE_TIME (ver invincibleUntil), e os
## servos vão junto.
func warp(mapId: String, x: int, y: int) -> bool:
	if mapId in ['SavePoint', 'Save']:
		if not saveMap:
			_error('warp: %s não tem ponto de retorno (saveMap).' % playerName)
			return false
		return warp(saveMap, saveCell.x, saveCell.y)
	var from := get_parent() as Map
	if mapId == 'Random':
		var free := from.randomFreeCell() if from else MapGrid.NO_CELL
		if free == MapGrid.NO_CELL:
			debugVar('warp Random: o mapa de %s não tem paredes (grid) ou tile livre.' % playerName)
			return false
		return warp(from.name, free.x, free.y)
	var to := from.getMap(mapId) if from else null
	if not to:
		_error("warp: o mapa '%s' não está carregado." % mapId)
		return false
	var servants: Array[Mob] = []
	if from and to != from: servants = from.servantsOf(self)
	# antes do reparent, que já mostra o jogador aos outros do mapa novo
	velocity = Vector2.ZERO
	cell = to.landingCell(Vector2i(x, y))
	if to != from:
		_forgetOtherCopies()
		_touchedNpc = ''
		reparent(to, false)
	else:
		to.playerEntered.emit(self)
	if cell != Vector2i(x, y):
		debugVar('warp: (%d, %d) de %s é parede, fora do mapa ou o (0, 0): %s foi para %s.' % [x, y, to.name, playerName, cell])
	# o clif_parse_LoadEndAck, quando o cliente termina de carregar o mapa
	_setInvincible()
	# a próxima pausa do script não é repetida: o jogador viu o warp
	if currentNpc and currentNpc in copies: copies[currentNpc]._markShown()
	to.sendMap(self)
	_bringServants(servants, to)
	warped.emit(to, cell)
	return true

## Os servos vão com o dono para o mapa novo, com o tempo que faltava.
func _bringServants(servants: Array[Mob], to: Map) -> void:
	var now := Time.get_ticks_msec()
	for s in servants:
		var ms := s.endsAt - now if s.endsAt else Map.FOREVER
		s.remove()
		if ms > 0 or ms == Map.FOREVER: to.summon(self, s.mobClass, ms)

## Esquece as cópias dos NPCs, menos a da conversa atual (ver warp).
func _forgetOtherCopies() -> void:
	for npc in copies.keys():
		if npc != currentNpc: copies.erase(npc)

# --- Itens no chão ----------------------------------------------------------
# Os pedidos do cliente: como no eAthena, ignorados (sem erro) com o jogador
# morto ou conversando. Os itens no chão são do Map (Map.floorItems).

## O pegar do cliente (o clif_parse_TakeItem e o pc_takeitem do eAthena): pega o
## item [param floorId] do chão do mapa do jogador, a até 1 tile dele, se é a
## vez dele (Map.FloorItem.canBeTakenBy) e se cabe no inventário (fitItems);
## senão, o sinal pickupFailed, com o motivo, e o item fica no chão. O item
## vai para o inventário (pickedUp) e sai do chão (Map.floorItemRemoved, com o
## jogador). O PlayerCombat também para o ataque. Devolve se pegou. Ainda não
## há o peso.
func takeItem(floorId: int) -> bool:
	var map := get_parent() as Map
	if not map or not _canAct('takeItem'): return false
	var fi: Map.FloorItem = map.floorItems.get(floorId)
	if not fi:
		debugVar('takeItem: o item %d não está no chão de %s.' % [floorId, map.name])
		return false
	var d := (fi.cell - cell).abs()
	if d.x >= 2 or d.y >= 2:
		debugVar('takeItem: %s está longe do item %d (%s em %s).' % [playerName, floorId, cell, fi.cell])
		return false
	if not fi.canBeTakenBy(self):
		debugVar('takeItem: o item %d (%s) ainda é de outro.' % [floorId, _itemKey(fi.item)])
		pickupFailed.emit(floorId, PlayerSession.PickupFail.DROP_STEAL)
		return false
	var fail := fitItems({fi.item: fi.amount})
	if fail != PlayerSession.PickupFail.OKAY:
		pickupFailed.emit(floorId, fail)
		return false
	addItem(fi.item, fi.amount)
	pickedUp.emit(fi.item, fi.amount)
	map.clearFloorItem(floorId, self)
	return true

## O largar do cliente (o clif_parse_DropItem e o pc_dropitem do eAthena): tira
## [param amount] do [param item] do inventário e solta no chão, em volta do tile
## do jogador e sem dono (Map.addFloorItem). Como no TMW-BR, o equipamento
## (ItemRes.type acima de ETC, menos a flecha), a moeda (COIN, como o Zeny) e o
## NO_DROP (ItemRes.trade) não se largam, e o item largado sai do corpo (a
## flecha equipada). Devolve se largou. Item inexistente é erro;
## o resto (não ter o bastante, quantidade <= 0) só é ignorado.
func dropItem(item: int, amount := 1) -> bool:
	if not _validItem(item, 'dropItem'): return false
	var map := get_parent() as Map
	if not map or not _canAct('dropItem'): return false
	if amount <= 0 or items.get(item, 0) < amount:
		debugVar('dropItem: %s não tem %d de %s.' % [playerName, amount, _itemKey(item)])
		return false
	var res := Registry.getItem(item)
	var type := res.type
	if res.hasTrade(ItemRes.Trade.NO_DROP):
		debugVar('dropItem: %s não se larga (trade).' % _itemKey(item))
		return false
	if type == ItemRes.Type.COIN:
		debugVar('dropItem: %s é moeda e não se larga (como o Zeny).' % _itemKey(item))
		return false
	if type > ItemRes.Type.ETC and type != ItemRes.Type.ARROW:
		debugVar('dropItem: %s é equipamento e não se larga (regra do TMW-BR).' % _itemKey(item))
		return false
	# o pc_unequipinvyitem: o item largado sai do corpo, mesmo sobrando
	if isEquipped(item): _unequip(item)
	# diferente de lá, sem tile livre o item não some
	if not map.addFloorItem(item, amount, cell): return false
	_changeItem(item, -amount)
	return true

## O item dado pelo script (addItem, changeItems) que não cabe no inventário
## cai em volta do jogador, sem dono (o getitem do eAthena), e o cliente é
## avisado pelo pickupFailed, com o motivo (o clif_additem com o flag).
func _dropGiven(item: int, amount: int, reason: PlayerSession.PickupFail) -> bool:
	var map := get_parent() as Map
	var id := map.addFloorItem(item, amount, cell) if map else 0
	if not id:
		debugVar('%s += %d não cabe nem tem chão: passa do limite.' % [_itemKey(item), amount])
		return false
	debugVar('%s += %d não cabe: caiu no chão (%d).' % [_itemKey(item), amount, id])
	pickupFailed.emit(id, reason)
	return true

## O pedido do cliente pode ser atendido agora (vivo e sem conversar)?
func _canAct(caller: String) -> bool:
	if isDead():
		debugVar('%s está morto: %s ignorado.' % [playerName, caller])
		return false
	if currentNpc:
		debugVar("%s está conversando com '%s': %s ignorado." % [playerName, currentNpc.name, caller])
		return false
	return true
