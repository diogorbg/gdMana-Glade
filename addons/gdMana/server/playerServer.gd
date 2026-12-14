class_name PlayerServer extends PlayerCombat
## O jogador do servidor. Este arquivo tem a conversa com os NPCs (e o uso de
## item, que roda o script dele), o chat e o andar (moveTo, o toque e os warps de
## tile). O resto vem das camadas de baixo (ver PlayerBase).

## A magia [param word] saiu; a próxima só daqui a [param msDelay] ms (castUntil).
signal spellCast(word: String, msDelay: int)
## A magia [param word] não saiu (castSpell).
signal spellFailed(word: String, reason: Spell.Fail)
## As magias que o jogador pode lançar, ou os números delas, mudaram (ver spellList).
signal spellsChanged(spells: Dictionary[String, SpellInfo])
## O jogador leu uma mensagem do chat, a dele também (PlayerSession.chatReceived).
signal chatted(channel: String, sender: String, text: String)
## A mensagem dele não saiu (chat).
signal chatFailed(channel: String, reason: PlayerSession.ChatFail)

## O anti-flood, com os números do TMW (chat_spam_* e chat_lame_penalty): a cada
## FLOOD_TIME ms, no máximo FLOOD_LINES mensagens, e a repetida conta
## REPEAT_COST a mais.
const FLOOD_TIME := 10000
const FLOOD_LINES := 10
const REPEAT_COST := 2

## O último tile que o moveTo recusou (para avisar uma vez só).
var _refusedCell := MapGrid.NO_CELL
## O tile antes deste, e o último passo reto que ainda pode ser a metade de uma
## diagonal (ver _payStep).
var _cellBefore := MapGrid.NO_CELL
var _straightStep := Vector2i.ZERO
## O saldo do andar, em ms, na hora do _movedAt (ver _payStep).
var _walkCredit := float(WALK_CREDIT)
## Até quando (Time.get_ticks_msec()) o jogador não lança magia: o cast_tick do
## eAthena, uma recarga só para todas (Spell.castTime). Não é salva.
var castUntil := 0
## A loja aberta (null = nenhuma). Ver openShop.
var shop: Shop
## As magias do último spellsChanged, e se algo que muda as fórmulas mudou depois.
var _spells: Dictionary[String, SpellInfo] = {}
var _spellsDirty := true
## O anti-flood: quantas mensagens desde que a contagem zerou, quando ela zera
## de novo e a última mensagem.
var _chatLines := 0
var _chatResetAt := 0
var _lastChat := ''

func _ready() -> void:
	if not playerName: playerName = name
	died.connect(closeShop)
	warped.connect(closeShop.unbind(2))
	skillChanged.connect(_markSpells.unbind(3))
	equipChanged.connect(_markSpells.unbind(3))
	statusChanged.connect(_onStatusForSpells)
	# como o pc_setpos da entrada no jogo: em parede, vai para um tile livre
	var map := get_parent() as Map
	if map: cell = map.landingCell(cell)
	calcStatus()
	# como o clif_parse_LoadEndAck: o jogador que acabou de entrar não é atacado
	_setInvincible()
	_healTick = Time.get_ticks_msec()

## O pc_natural_heal do eAthena: a cada NATURAL_HEAL_INTERVAL, a vida e a mana
## que voltam sozinhas, pelo tempo que passou desde a última vez. E o fim dos
## efeitos e o ataque contínuo.
func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _healTick >= NATURAL_HEAL_INTERVAL:
		_naturalHeal(now - _healTick)
		_healTick = now
	_effectTick(now)
	_transformTick(now)
	_attackTick(now)
	if _spellsDirty: _updateSpells()

# --- Conversa -------------------------------------------------------------

## Conversa com um NPC do mapa e espera ela terminar. `npcId` é o nome do nó
## ScriptNode (não o `name` do ScriptRes, que é o mostrado).
## Devolve false se a conversa nem começou (já conversando, NPC inexistente,
## desligado ou longe: o npc_checknear do eAthena, ver Map.isNpcNear).
## Onde parar para falar é do cliente: aqui só se recusa quem está longe.
func talkNpc(npcId: String) -> bool:
	var npc := _mapNpc(npcId)
	if not npc: return false
	# não é erro: o cliente pode ter pedido antes de chegar
	if not (get_parent() as Map).isNpcNear(npcId, cell):
		debugVar("'%s' está longe de %s %s: conversa ignorada." % [npcId, playerName, cell])
		return false
	if not currentNpc: closeShop()
	return await _talk(npc, 0)

## Usa um item do inventário e espera terminar (o pc_useitem do eAthena).
## Se o jogo deu um script ao item (ItemUse.setup), roda o _onUse dele, e
## gastar o item é papel do script. Senão, roda os comandos do ItemRes.useScript
## e gasta um. Devolve false se não usou: o jogador não tem o item, o item não
## se usa, o jogador está conversando ou morto, ou o useScript tem erro. Usar
## acaba a invencibilidade (como o clif_parse_UseItem).
func useItem(item: int) -> bool:
	if not _canUseItem(item): return false
	endInvincible()
	var npc := ItemUse.scriptOf(item)
	if npc: return await _talk(npc, item)
	return ItemUse.run(self, item)

## Roda uma conversa com um jogador simulado, que responde sozinho a partir
## de `choices` (índices das opções mostradas, em ordem), e espera ela
## terminar. Devolve o canal, com `transcript`, `ok` e `error`.
##   var sim := await p1.simulate('npcNarrator', [0, 2, 1])
func simulate(npcId: String, choices: Array = [], delay := 0.0) -> SimulatedChannel:
	return await _simulate(npcId, 0, choices, delay)

## Como simulate(), mas usando um item (useItem). Num item de useScript, não
## há conversa: o transcript tem só as mudanças de itens e quests.
##   var sim := await p1.simulateItem(Item.croconut, [0, 1])
func simulateItem(item: int, choices: Array = [], delay := 0.0) -> SimulatedChannel:
	return await _simulate('', item, choices, delay)

## Como simulate(), mas pelo toque na área do NPC (touchNpc: roda o _onTouch).
##   var sim := await p1.simulateTouch('regras')
func simulateTouch(npcId: String, choices: Array = [], delay := 0.0) -> SimulatedChannel:
	return await _simulate(npcId, 0, choices, delay, true)

func _simulate(npcId: String, item: int, choices: Array, delay: float, touched := false) -> SimulatedChannel:
	var sim := SimulatedChannel.new(choices)
	sim.delay = delay
	# trocar o canal no meio de uma conversa a quebraria
	if currentNpc:
		sim.finish(false)
		return sim
	var previous := channel
	channel = sim
	questChanged.connect(sim.noteQuest)
	skillChanged.connect(sim.noteSkill)
	itemChanged.connect(sim.noteItem)
	equipChanged.connect(sim.noteEquip)
	warped.connect(sim.noteWarp)
	sim.failed.connect(cancelTalk)
	var started: bool
	if item: started = await useItem(item)
	elif touched: started = await touchNpc(npcId)
	else: started = await talkNpc(npcId)
	questChanged.disconnect(sim.noteQuest)
	skillChanged.disconnect(sim.noteSkill)
	itemChanged.disconnect(sim.noteItem)
	equipChanged.disconnect(sim.noteEquip)
	warped.disconnect(sim.noteWarp)
	channel = previous
	sim.finish(started)
	return sim

## Encerra a conversa atual sem rodar o resto do script do NPC
## (desconexão, saída do mapa, AFK...).
## Descarta a cópia do NPC deste jogador: ao liberar um objeto, a Godot
## cancela os awaits pendentes dele sem retomá-los. As variáveis dessa cópia
## se perdem, e a próxima conversa começa com uma cópia nova (_onStart de novo).
func cancelTalk() -> void:
	if not currentNpc: return
	var _npc := currentNpc
	var copyId := _copyId(_npc)
	copies.erase(_npc) # libera a cópia: a Godot cancela os awaits dela
	channel.cancel() # depois de liberar: o resto do script do NPC não roda
	if is_instance_id_valid(copyId):
		# algo (ex.: um lambda guardado) segura a cópia: o script dela acorda,
		# mas fica preso em _stopIfCancelled() sem rodar mais nada
		ManaLog.warning("%s: a cópia de '%s' ainda está referenciada e não foi liberada." % [name, _npc.name])
	endTalk(_npc, true)

## O NPC `npcId` do mapa do jogador (null se não existe ou está desligado).
func _mapNpc(npcId: String) -> ScriptRes:
	var map := get_parent() as Map
	var _npc := map.getNpc(npcId) if map else null
	if not _npc:
		_error("NPC '%s' não existe no mapa." % npcId)
		return null
	# não é erro: o cliente pode clicar no NPC no instante em que ele some
	if not map.isNpcEnabled(npcId):
		debugVar("'%s' está desligado: conversa de %s ignorada." % [npcId, playerName])
		return null
	return _npc

## Conversa com `_npc` (o recurso original). `item` = o item usado (roda o
## _onUse), ou 0 (roda o _onTalk, ou o _onTouch se `touched`).
func _talk(_npc: ScriptRes, item: int, touched := false) -> bool:
	if currentNpc:
		debugVar("%s já está conversando com '%s': '%s' ignorado." % [playerName, currentNpc.name, _npc.name])
		return false
	currentNpc = _npc
	channel.reset()
	channel.begin()
	_start(_npc, item, touched)
	if currentNpc == _npc:
		await talkEnded
	return true

## Funções separadas e sem await: assim nenhuma corrotina do jogador segura a
## cópia do NPC, e cancelTalk consegue liberá-la.
func _start(npc: ScriptRes, item: int, touched: bool) -> void:
	var copy := copyOf(npc)
	# o script de item não é de um mapa: a cópia fica no mapa do jogador
	if item: copy.map = get_parent() as Map
	@warning_ignore("missing_await") # termina chamando endTalk()
	copy.converse(self, item, touched)

## Roda a função [param method] do NPC original [param npc] na cópia deste
## jogador, sem conversa e sem esperar (o npc_event do eAthena; quem chama é o
## Mob que ele matou). Roda mesmo no meio de outra conversa.
func runEvent(npc: ScriptRes, method: StringName, args: Array) -> void:
	var copy := copyOf(npc)
	# o script de item não é de um mapa
	if not copy.map: copy.map = get_parent() as Map
	@warning_ignore("missing_await")
	copy.runEvent(self, method, args)

## A magia dita no chat (o magic_message do eAthena): `word` é a palavra
## ('#lum') e `targetName`, o nome do alvo. Como lá, o nome vazio ou de quem não
## está (aqui, no mapa) faz do próprio jogador o alvo. Na magia que aceita
## monstro, o nome que não é de jogador acha o monstro vivo mais perto com esse
## nome (o da tabela, sem diferenciar maiúsculas). Com `mobId`, o alvo é esse
## monstro, e o nome não conta (o que não está mais no mapa não vira o próprio
## jogador: a magia não sai). Devolve se a magia saiu; o motivo de não sair vai
## no spellFailed e para o console. Ver Spell.cast.
func castSpell(word: String, targetName := '', mobId := 0) -> bool:
	var spell := Spell.byWord(word)
	if not spell or not _canAct('castSpell'): return false
	var subject: Node = self
	var map := get_parent() as Map
	if mobId:
		subject = map.getMob(mobId) if map else null
	elif targetName:
		for p in map.players():
			if p.playerName == targetName: subject = p
		if subject == self and spell.target in [Spell.Target.MOB, Spell.Target.BEING]:
			var best := -1
			for mob: Mob in map.mobs.values():
				var d := Map.distance(cell, mob.cell)
				if not mob.isDead() and (best < 0 or d < best) \
						and Registry.getMob(mob.mobClass).name.nocasecmp_to(targetName) == 0:
					subject = mob
					best = d
	var fail := spell.cast(self, subject)
	if fail:
		debugVar('%s: %s não saiu (%s).' % [playerName, word, Spell.Fail.find_key(fail)])
		spellFailed.emit(word, fail)
		return false
	spellCast.emit(word, maxi(castUntil - Time.get_ticks_msec(), 0))
	return true

## As magias que o jogador pode lançar, pela palavra: as que o nível das skills
## dele alcança e que já têm efeito, com os números dele (SpellInfo). O que se
## gasta ou falta na hora (mana, itens, recarga) não conta.
func spellList() -> Dictionary[String, SpellInfo]:
	var out: Dictionary[String, SpellInfo] = {}
	for spell in Spell.all():
		if spell.levelOf(self) >= spell.level and spell.isImplemented():
			out[spell.word] = spell.infoFor(self)
	return out

func _markSpells() -> void: _spellsDirty = true

## A vida e a mana mudam o tempo todo, e não entram nas fórmulas.
func _onStatusForSpells(type: Stat, _value: int) -> void:
	if type != Stat.HP and type != Stat.SP: _spellsDirty = true

## Uma vez por quadro, porque uma mudança só (equipar, subir de nível) dá vários avisos.
func _updateSpells() -> void:
	_spellsDirty = false
	var spells := spellList()
	if spells.keys() == _spells.keys() \
			and spells.keys().all(func(word: String) -> bool: return spells[word].equals(_spells[word])):
		return
	_spells = spells
	spellsChanged.emit(spells)

## O message do eAthena: um aviso só para este jogador (sinal messaged).
func message(text: String) -> void:
	messaged.emit(text)

## O l() do ScriptRes, para o código do servidor fora de um script de NPC:
##   p.message(p.l("You lost %s GP.") % ScriptLang.formatNumber(gold, p.lang))
func l(text: String) -> String:
	return ScriptLang.translate(text, lang)

# --- Chat -------------------------------------------------------------------

## O jogador fala no [param channel] (PlayerSession.chatReceived): '' é quem está
## a até Map.AREA_SIZE tiles, '#world' (Registry.chatChannels) todos os mapas, e
## '@Nome' só esse jogador. A fala volta também para ele. Se ela começa com a
## palavra de uma magia, lança a magia, com o resto como alvo (o magic_message do
## eAthena). O motivo de não sair vai no chatFailed. Ver docs/gdmana.md, "Chat".
func chat(channel: String, text: String) -> PlayerSession.ChatFail:
	text = _cleanChat(text.left(PlayerSession.CHAT_MAX + 1))
	if not text: return PlayerSession.ChatFail.OKAY
	var word := text.get_slice(' ', 0)
	if Spell.byWord(word):
		castSpell(word, text.substr(word.length()).strip_edges())
		return PlayerSession.ChatFail.OKAY
	var fail := _sendChat(channel, text)
	if fail:
		debugVar('%s: a mensagem não saiu (%s).' % [playerName, PlayerSession.ChatFail.find_key(fail)])
		chatFailed.emit(channel, fail)
	return fail

func _sendChat(channel: String, text: String) -> PlayerSession.ChatFail:
	if text.length() > PlayerSession.CHAT_MAX: return PlayerSession.ChatFail.TOO_LONG
	if _isFlood(text): return PlayerSession.ChatFail.FLOOD
	var map := get_parent() as Map
	var everyone: Array[PlayerServer] = map.allPlayers() if map else ([self] as Array[PlayerServer])
	if channel.begins_with(PlayerSession.WHISPER):
		var target := channel.trim_prefix(PlayerSession.WHISPER)
		if target == playerName: return PlayerSession.ChatFail.SELF
		for p in everyone:
			if p.playerName != target: continue
			p.chatted.emit(PlayerSession.WHISPER + playerName, playerName, text)
			chatted.emit(channel, playerName, text)
			return PlayerSession.ChatFail.OKAY
		return PlayerSession.ChatFail.OFFLINE
	if channel and channel not in Registry.chatChannels: return PlayerSession.ChatFail.CHANNEL
	for p in everyone:
		if channel or (p.get_parent() == map and Map.distance(cell, p.cell) <= Map.AREA_SIZE):
			p.chatted.emit(channel, playerName, text)
	return PlayerSession.ChatFail.OKAY

## Uma linha só, sem caracteres de controle (o texto vem do cliente).
static func _cleanChat(text: String) -> String:
	var out := ''
	for c in text: out += c if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127 else ' '
	return out.strip_edges()

## O tmw_CheckChatSpam do tmwa, que bane: aqui, a mensagem só não sai.
func _isFlood(text: String) -> bool:
	var now := Time.get_ticks_msec()
	if now >= _chatResetAt:
		_chatResetAt = now + FLOOD_TIME
		_chatLines = 0
	_chatLines += 1 + (REPEAT_COST if text == _lastChat else 0)
	_lastChat = text
	return _chatLines > FLOOD_LINES

# --- Loja -------------------------------------------------------------------
# A loja fica aberta até o jogador fechar, se afastar do NPC (moveTo), trocar
# de mapa, morrer ou falar com outro NPC. Ver docs/gdmana.md, "Lojas".

## Abre a loja [param s] (quem chama é o ScriptRes.shop), no lugar da aberta.
func openShop(s: Shop) -> void:
	shop = s
	shopOpened.emit(s)

## O npc_buylist do eAthena: compra da loja aberta [param amounts] (item →
## quantidade), tudo ou nada. A resposta também vai no shopDone.
func buyItems(amounts: Dictionary[int, int]) -> PlayerSession.ShopFail:
	var fail := _checkShop('buyItems')
	if fail == PlayerSession.ShopFail.OKAY: fail = shop.buy(self, amounts)
	_shopDone(false, fail)
	return fail

## O npc_selllist do eAthena: vende à loja aberta, tudo ou nada.
func sellItems(amounts: Dictionary[int, int]) -> PlayerSession.ShopFail:
	var fail := _checkShop('sellItems')
	if fail == PlayerSession.ShopFail.OKAY: fail = shop.sell(self, amounts)
	_shopDone(true, fail)
	return fail

func closeShop() -> void:
	if not shop: return
	shop = null
	shopClosed.emit()

func _shopDone(selling: bool, fail: PlayerSession.ShopFail) -> void:
	if fail: debugVar('%s: %s recusado (%s).' % [playerName, 'sellItems' if selling else 'buyItems',
		PlayerSession.ShopFail.find_key(fail)])
	shopDone.emit(selling, fail)

## O npc_checknear de cada pedido: a loja aberta, o jogador vivo e o NPC dela
## ligado e perto (Map.isNpcNear). Sem o NPC, a loja fecha. A loja cujas
## condições mudaram (Shop.refresh) recusa e vai de novo ao cliente.
func _checkShop(caller: String) -> PlayerSession.ShopFail:
	if not shop or isDead():
		debugVar('%s: %s sem loja aberta, ou morto.' % [playerName, caller])
		return PlayerSession.ShopFail.REFUSED
	var map := get_parent() as Map
	if not map or not map.isNpcEnabled(shop.npcId) or not map.isNpcNear(shop.npcId, cell):
		closeShop()
		return PlayerSession.ShopFail.REFUSED
	if shop.refresh():
		debugVar('%s: %s com a loja mudada.' % [playerName, caller])
		shopOpened.emit(shop)
		return PlayerSession.ShopFail.REFUSED
	return PlayerSession.ShopFail.OKAY

## A cópia deste jogador para o NPC original `npc` (criada na primeira vez).
func copyOf(npc: ScriptRes) -> ScriptRes:
	if npc not in copies: copies[npc] = npc.createCopy()
	return copies[npc]

## Esquece as cópias de todos os NPCs (ex.: ao trocar de mapa). Encerra antes
## a conversa atual, se houver. A próxima conversa roda _onStart de novo.
func forgetCopies() -> void:
	cancelTalk()
	copies.clear()

func _copyId(npc: ScriptRes) -> int:
	return copies[npc].get_instance_id() if npc in copies else 0

## Chamado pela cópia do NPC quando a conversa acaba (ou por cancelTalk).
func endTalk(npc: ScriptRes, cancelled := false) -> void:
	if currentNpc != npc: return
	currentNpc = null
	channel.end()
	talkEnded.emit(npc, cancelled)

## Listagem de depuração (como db.listItems e map.listNpcs).
func listCopies() -> void:
	for _npc in copies:
		print("| %s: '%s'" % [name, _npc.name])

# --- Andar ----------------------------------------------------------------

## O jogador entrou andando no tile `to` (no eAthena, cada passo do pc_walk),
## e o servidor vê o que ele toca ali (Map.touchAt), como o npc_touch_areanpc:
## - um warp (WarpNode): vai para o destino dele, a cada entrada no tile;
## - um NPC com área de toque (ScriptNode.touchSize): roda o _onTouch() dele,
##   uma vez por entrada na área (andar dentro dela não repete; sair dela, ou
##   entrar na de outro NPC, rearma).
## Conversando, não toca em nada. Chegar num tile pelo warp não conta: quem
## cai em cima de um warp ou de uma área só a toca depois de andar.
## Andar acaba a invencibilidade (como o clif_parse_WalkToXY) e levanta.
## O servidor não confia no cliente: o morto, o tile a que não se chega num passo
## (Map.canStep) e quem anda mais rápido que o WALK_STEP são recusados, e o
## cliente volta ao tile daqui (_refuseStep).
func moveTo(to: Vector2i) -> void:
	if to == cell: return
	var map := get_parent() as Map
	if isDead(): return _refuseStep(to, 'está morto')
	if map and not map.canStep(cell, to): return _refuseStep(to, 'não é um passo')
	if not _payStep(to): return _refuseStep(to, 'rápido demais')
	# o cliente parou de avisar o movimento, ou mente: os outros o veem no tile
	if velocity and MapGrid.distance(MapGrid.cellOf(point), to) > MOTION_SLACK: velocity = Vector2.ZERO
	_cellBefore = cell
	cell = to
	endInvincible()
	stand()
	moved.emit(cell)
	if shop and map and not map.isNpcNear(shop.npcId, cell): closeShop()
	var node := map.touchAt(to) if map else null
	if not node:
		_touchedNpc = ''
		return
	if currentNpc: return
	if node is WarpNode:
		var warpNode := node as WarpNode
		# não é erro do script: o mapa de destino só não está neste servidor
		if not map.getMap(warpNode.destMap):
			debugVar("warp '%s': o mapa '%s' não está carregado." % [warpNode.name, warpNode.destMap])
			return
		warp(warpNode.destMap, warpNode.destCell.x, warpNode.destCell.y)
	elif node.name != _touchedNpc:
		_touchedNpc = node.name
		@warning_ignore("missing_await") # quem anda não espera o script
		touchNpc(node.name)

## Quanto tempo de andar o jogador junta, em ms: o atraso da rede que o moveTo
## aceita, com os passos chegando juntos depois (uns 6 tiles).
const WALK_CREDIT := 1000
## A folga da velocidade. Quem anda livre em pixels, num ângulo qualquer, entra em
## tiles que somam até 8% a mais que a linha reta.
const WALK_SLACK := 1.1

## Cobra o passo até [param to] do saldo, que o tempo enche. Devolve false se ele
## acabou: o jogador anda mais rápido que 1 tile a cada WALK_STEP. O passo em
## diagonal custa 1,4, e os dois retos que fazem uma (fora do centro dos tiles, as
## duas bordas são cruzadas uma de cada vez) também, juntos. Voltar ao tile
## anterior não custa: quem anda em cima da borda troca de tile à toa.
func _payStep(to: Vector2i) -> bool:
	var now := Time.get_ticks_msec()
	var credit := minf(_walkCredit + (now - _movedAt) * WALK_SLACK, WALK_CREDIT)
	if credit <= 0.0: return false
	var step := to - cell
	var straight := step.x == 0 or step.y == 0
	var cost := 1.0 if straight else 1.4
	if to == _cellBefore:
		cost = 0.0
		straight = false
	elif straight and _straightStep and step.x * _straightStep.x + step.y * _straightStep.y == 0:
		cost = 0.4
		straight = false
	_straightStep = step if straight else Vector2i.ZERO
	_walkCredit = credit - cost * WALK_STEP
	_movedAt = now
	return true

## O passo até [param to] não vale (avisa uma vez por tile): o cliente volta ao
## tile daqui, e os outros veem o jogador parado nele.
func _refuseStep(to: Vector2i, reason: String) -> void:
	if to != _refusedCell:
		_refusedCell = to
		debugVar('moveTo %s recusado (%s): %s continua em %s.' % [to, reason, playerName, cell])
	var center := MapGrid.centerOf(cell)
	if velocity or point != center: setMotion(center, Vector2.ZERO, angle)
	world.showFixPos(cell)

## O mais rápido que os outros veem o jogador andar, em pixels por segundo (1
## tile a cada WALK_STEP, com folga).
const MAX_SPEED := Map.TILE_SIZE * 1000.0 / WALK_STEP + 1.0
## Quantos tiles o jogador que anda pode se afastar do último ponto avisado: o
## que ele anda entre dois avisos (no máximo uns 250 ms).
const MOTION_SLACK := 2

## Como os outros devem ver o jogador: no ponto `at` (pixels do mapa), com a
## velocidade `speed` e virado para `facing` (graus). Só o desenho: o warp, o
## toque e o alcance são do moveTo. O ponto a mais de 1 tile do cell, ou em
## parede, é recusado, e quem andava aparece parado no centro do tile: senão,
## alguém apareceria num lugar e lutaria em outro.
func setMotion(at: Vector2, speed: Vector2, facing: int) -> void:
	if not _isPointValid(at) or not speed.is_finite():
		if not velocity: return
		at = MapGrid.centerOf(cell)
		speed = Vector2.ZERO
		facing = angle
	point = at
	velocity = Vector2.ZERO if isDead() else speed.limit_length(MAX_SPEED)
	angle = posmod(facing, 360)
	motionChanged.emit(point, velocity, angle)

func _isPointValid(at: Vector2) -> bool:
	if not at.is_finite(): return false
	var to := MapGrid.cellOf(at)
	var map := get_parent() as Map
	return MapGrid.distance(to, cell) <= 1 and not (map and map.isWall(to))

## Roda o _onTouch() do NPC `npcId` do mapa e espera terminar, como se o
## jogador tivesse entrado na área dele (o moveTo chama sozinho; útil em teste).
## Devolve false se não rodou (já conversando, NPC inexistente ou desligado).
func touchNpc(npcId: String) -> bool:
	var npc := _mapNpc(npcId)
	if not npc: return false
	return await _talk(npc, 0, true)
