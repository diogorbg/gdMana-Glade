class_name NetState extends NetModule

## O módulo Estado da rede: leva uma PlayerSession do servidor ao cliente (o
## estado do jogador e os avisos) e traz os pedidos dele. Um nó só para todos os
## jogadores, o mesmo nos dois lados (docs/rede.md, "O estado do jogador").
##
## Servidor: register() dá a sessão de cada peer (a LocalSession), e tudo o que
## ela avisa vai para ele. Quem confere os pedidos é ela.
##   state.register(peer, LocalSession.new(p), NetWorldChannel.new(netWorld, peer), NetChannel.new(dialog, peer))
## Cliente: `session` é a cópia (a NetSession), que se atualiza com o que chega.

## O canal do ENet.
const CHANNEL := 3

# Os números vão pela rede: não reaproveite nem mude os que existem.
enum ToClient {
	ENTERED = 1, STAT = 2, ITEM = 3, EQUIP = 4, DIED = 5, RESPAWNED = 6, LEVELED_UP = 7, EXP_GAINED = 8,
	SITTING = 9, PICKED_UP = 10, PICKUP_FAILED = 11, MESSAGE = 12, VAR = 13, EFFECT = 14, TRANSFORM = 15,
	SKILL = 16, SPELLS = 17, SPELL_CAST = 18, SPELL_FAILED = 19, SHOP_OPENED = 20, SHOP_CLOSED = 21, SHOP_DONE = 22,
	INVINCIBLE = 23, ITEM_FIELDS = 24,
}
enum ToServer {
	ENTER = 1, MOVE = 2, TALK = 3, ATTACK = 4, STOP_ATTACK = 5, SIT = 6, STAND = 7, TAKE_ITEM = 8, DROP_ITEM = 9,
	EQUIP = 10, UNEQUIP = 11, USE_ITEM = 12, CAST_SPELL = 13, STATUS_UP = 14, RESPAWN = 15, BUY = 16, SELL = 17,
	CLOSE_SHOP = 18, ARRIVED = 19, MOTION = 20,
}

const _TO_CLIENT: Dictionary[int, Array] = {
	# nome, mulher, status, itens, equipamento, skills, magias (SpellInfo.toData), variáveis,
	# efeitos {id: [valor, ms]}, forma de monstro, sentado, recarga das magias (o que falta e a duração),
	# canais do chat, invencibilidade que falta (ms), item que é o dinheiro, números dos itens {item: {nome: valor}}
	ToClient.ENTERED: [TYPE_STRING, TYPE_BOOL, TYPE_DICTIONARY, TYPE_DICTIONARY, TYPE_DICTIONARY, TYPE_DICTIONARY,
		TYPE_ARRAY, TYPE_DICTIONARY, TYPE_DICTIONARY, TYPE_INT, TYPE_BOOL, TYPE_INT, TYPE_INT, TYPE_PACKED_STRING_ARRAY, TYPE_INT, TYPE_INT, TYPE_DICTIONARY],
	ToClient.STAT: [TYPE_INT, TYPE_INT], # Stat, valor
	ToClient.ITEM: [TYPE_INT, TYPE_INT], # item, quantidade
	ToClient.EQUIP: [TYPE_INT, TYPE_INT, TYPE_BOOL], # item, posições, equipado
	ToClient.DIED: [],
	ToClient.RESPAWNED: [],
	ToClient.LEVELED_UP: [TYPE_INT],
	ToClient.EXP_GAINED: [TYPE_INT],
	ToClient.SITTING: [TYPE_BOOL],
	ToClient.PICKED_UP: [TYPE_INT, TYPE_INT], # item, quantidade
	ToClient.PICKUP_FAILED: [TYPE_INT, TYPE_INT], # floorId, PickupFail
	ToClient.MESSAGE: [TYPE_STRING],
	ToClient.VAR: [TYPE_STRING, ANY], # nome, valor
	ToClient.EFFECT: [TYPE_INT, TYPE_INT, TYPE_INT], # efeito, valor, ms (0 = acabou)
	ToClient.TRANSFORM: [TYPE_INT], # classe do monstro
	ToClient.SKILL: [TYPE_INT, TYPE_INT], # skill, nível
	ToClient.SPELLS: [TYPE_ARRAY], # SpellInfo.toData
	ToClient.SPELL_CAST: [TYPE_STRING, TYPE_INT], # palavra, recarga
	ToClient.SPELL_FAILED: [TYPE_STRING, TYPE_INT], # palavra, SpellInfo.Fail
	ToClient.SHOP_OPENED: [TYPE_STRING, TYPE_STRING, TYPE_INT, TYPE_DICTIONARY, TYPE_DICTIONARY], # npcId, nome, moeda, vende, paga
	ToClient.SHOP_CLOSED: [],
	ToClient.SHOP_DONE: [TYPE_BOOL, TYPE_INT], # vendendo, ShopFail
	ToClient.INVINCIBLE: [TYPE_INT], # ms (0 = acabou)
	ToClient.ITEM_FIELDS: [TYPE_INT, TYPE_DICTIONARY], # item, {nome: valor} ({} = nenhum)
}
const _TO_SERVER: Dictionary[int, Array] = {
	ToServer.ENTER: [TYPE_STRING], # locale
	ToServer.MOVE: [TYPE_VECTOR2I],
	ToServer.TALK: [TYPE_STRING], # npcId
	ToServer.ATTACK: [TYPE_INT], # mobId
	ToServer.STOP_ATTACK: [],
	ToServer.SIT: [],
	ToServer.STAND: [],
	ToServer.TAKE_ITEM: [TYPE_INT], # floorId
	ToServer.DROP_ITEM: [TYPE_INT, TYPE_INT], # item, quantidade
	ToServer.EQUIP: [TYPE_INT],
	ToServer.UNEQUIP: [TYPE_INT],
	ToServer.USE_ITEM: [TYPE_INT],
	ToServer.CAST_SPELL: [TYPE_STRING, TYPE_STRING, TYPE_INT], # palavra, nome do alvo, mobId
	ToServer.STATUS_UP: [TYPE_INT], # Stat
	ToServer.RESPAWN: [],
	ToServer.BUY: [TYPE_DICTIONARY], # item → quantidade
	ToServer.SELL: [TYPE_DICTIONARY],
	ToServer.CLOSE_SHOP: [],
	ToServer.ARRIVED: [], # recebeu o mapa ou a correção (NetWorld): os MOVE seguintes são de lá
	ToServer.MOTION: [TYPE_VECTOR2, TYPE_VECTOR2, TYPE_INT], # ponto, velocidade, graus
}
const _INTERVALS: Dictionary[int, int] = {
	ToServer.TALK: 500,
	ToServer.MOTION: 50, # a parada não espera o TmwControl.MOTION_INTERVAL
	ToServer.ARRIVED: 0, # sem ele, o jogador não anda mais
}

## Cliente: a sessão que recebe o estado.
var session: PlayerSession

## Servidor: a sessão, o mundo e a conversa de um jogador.
class _Player:
	var session: PlayerSession
	var world: WorldChannel
	var dialog: DialogChannel
	var entered := false

var _players: Dictionary[int, _Player] = {}

# --- servidor -------------------------------------------------------------

## Liga a sessão do jogador do `peer`. Ela só entra no jogo (PlayerSession.enter,
## com o `world` e o `dialog`) quando o cliente pedir.
func register(peer: int, playerSession: PlayerSession, world: WorldChannel, dialog: DialogChannel) -> void:
	var p := _Player.new()
	p.session = playerSession
	p.world = world
	p.dialog = dialog
	_players[peer] = p
	_forward(peer, playerSession)

## O jogador saiu. Antes do queue_free dele.
func unregister(peer: int) -> void:
	_players.erase(peer)
	dropQueue(peer)

## Manda ao `peer` o que a sessão avisa. Os lambdas não podem usar `s`: a sessão
## seguraria a si mesma.
func _forward(peer: int, s: PlayerSession) -> void:
	s.entered.connect(_sendEntered.bind(peer))
	s.statusChanged.connect(func(type: int, value: int) -> void: postState(peer, ToClient.STAT, 1, type, value))
	s.itemChanged.connect(func(item: int, amount: int) -> void: postState(peer, ToClient.ITEM, 1, item, amount))
	s.itemFieldsChanged.connect(func(item: int, fields: Dictionary) -> void: postState(peer, ToClient.ITEM_FIELDS, 1, item, fields))
	s.equipChanged.connect(func(item: int, pos: int, equipped: bool) -> void: post(peer, ToClient.EQUIP, item, pos, equipped))
	s.died.connect(func() -> void: post(peer, ToClient.DIED))
	s.respawned.connect(func() -> void: post(peer, ToClient.RESPAWNED))
	s.leveledUp.connect(func(level: int) -> void: post(peer, ToClient.LEVELED_UP, level))
	s.expGained.connect(func(amount: int) -> void: post(peer, ToClient.EXP_GAINED, amount))
	s.sitChanged.connect(func(sitting: bool) -> void: postState(peer, ToClient.SITTING, 0, sitting))
	s.pickedUp.connect(func(item: int, amount: int) -> void: post(peer, ToClient.PICKED_UP, item, amount))
	s.pickupFailed.connect(func(floorId: int, reason: int) -> void: post(peer, ToClient.PICKUP_FAILED, floorId, reason))
	s.messaged.connect(func(text: String) -> void: post(peer, ToClient.MESSAGE, text))
	s.varChanged.connect(func(varName: String, value: Variant) -> void: postState(peer, ToClient.VAR, 1, varName, value))
	s.effectStarted.connect(func(effect: int, value: int, msLeft: int) -> void: postState(peer, ToClient.EFFECT, 1, effect, value, msLeft))
	s.effectEnded.connect(func(effect: int) -> void: postState(peer, ToClient.EFFECT, 1, effect, 0, 0))
	s.transformChanged.connect(func(mobClass: int) -> void: postState(peer, ToClient.TRANSFORM, 0, mobClass))
	s.invincibleChanged.connect(func(msLeft: int) -> void: postState(peer, ToClient.INVINCIBLE, 0, msLeft))
	s.skillChanged.connect(func(skill: int, level: int) -> void: postState(peer, ToClient.SKILL, 1, skill, level))
	s.spellsChanged.connect(_sendSpells.bind(peer))
	s.spellCast.connect(func(word: String, msDelay: int) -> void: post(peer, ToClient.SPELL_CAST, word, msDelay))
	s.spellFailed.connect(func(word: String, reason: int) -> void: post(peer, ToClient.SPELL_FAILED, word, reason))
	s.shopOpened.connect(_sendShop.bind(peer))
	s.shopClosed.connect(func() -> void: post(peer, ToClient.SHOP_CLOSED))
	s.shopDone.connect(func(selling: bool, fail: int) -> void: post(peer, ToClient.SHOP_DONE, selling, fail))

func _sendEntered(peer: int) -> void:
	var s := _players[peer].session
	var effects := {}
	for effect in s.effects: effects[effect] = [s.effects[effect], s.effectTimeLeft(effect)]
	post(peer, ToClient.ENTERED, s.playerName, s.female, s.stats.duplicate(), s.items.duplicate(),
		s.equipment.duplicate(), s.skills.duplicate(), _spellsData(s), s.vars.duplicate(), effects,
		s.transformMob, s.sitting, s.castTimeLeft(), s.castDelay,
		PackedStringArray(s.chatChannels), s.invincibleTimeLeft(), s.money, s.itemFields.duplicate(true))

func _sendSpells(peer: int) -> void:
	postState(peer, ToClient.SPELLS, 0, _spellsData(_players[peer].session))

func _sendShop(peer: int) -> void:
	var s := _players[peer].session
	post(peer, ToClient.SHOP_OPENED, s.shopNpc, s.shopName, s.shopMoney, s.shopBuy.duplicate(), s.shopSell.duplicate())

static func _spellsData(s: PlayerSession) -> Array:
	return s.spells.values().map(func(spell: SpellInfo) -> Array: return spell.toData())

func _onRequest(p: _Player, m: Array) -> void:
	var s := p.session
	if m[0] == ToServer.ENTER:
		if p.entered: return
		p.entered = true
		s.enter(p.world, p.dialog, m[1])
		return
	if not p.entered: return
	var world := p.world as NetWorldChannel
	match m[0]:
		ToServer.ARRIVED:
			if world and world.arriving: world.arriving -= 1
		ToServer.MOVE:
			# o tile é de antes do warp ou da correção
			if not world or not world.arriving: s.moveTo(m[1])
		ToServer.MOTION:
			if not world or not world.arriving: s.reportMotion(m[1], m[2], m[3])
		ToServer.TALK: s.talk(m[1])
		ToServer.ATTACK: s.attack(m[1])
		ToServer.STOP_ATTACK: s.stopAttack()
		ToServer.SIT: s.sit()
		ToServer.STAND: s.stand()
		ToServer.TAKE_ITEM: s.takeItem(m[1])
		ToServer.DROP_ITEM: s.dropItem(m[1], m[2])
		ToServer.EQUIP: s.equip(m[1])
		ToServer.UNEQUIP: s.unequip(m[1])
		ToServer.USE_ITEM: s.useItem(m[1])
		ToServer.CAST_SPELL: s.castSpell(m[1], m[2], m[3])
		ToServer.STATUS_UP: s.statusUp(m[1])
		ToServer.RESPAWN: s.respawn()
		ToServer.BUY: s.buyItems(_intDict(m[1]))
		ToServer.SELL: s.sellItems(_intDict(m[1]))
		ToServer.CLOSE_SHOP: s.closeShop()

# --- cliente --------------------------------------------------------------

func _apply(s: PlayerSession, m: Array) -> void:
	match m[0]:
		ToClient.ENTERED: _applyEntered(s, m)
		ToClient.STAT: s.setStat(m[1], m[2])
		ToClient.ITEM: s.setItem(m[1], m[2])
		ToClient.EQUIP: s.setEquip(m[1], m[2], m[3])
		ToClient.DIED: s.died.emit()
		ToClient.RESPAWNED: s.respawned.emit()
		ToClient.LEVELED_UP: s.leveledUp.emit(m[1])
		ToClient.EXP_GAINED: s.expGained.emit(m[1])
		ToClient.SITTING: s.setSitting(m[1])
		ToClient.PICKED_UP: s.pickedUp.emit(m[1], m[2])
		ToClient.PICKUP_FAILED: s.pickupFailed.emit(m[1], m[2])
		ToClient.MESSAGE: s.messaged.emit(m[1])
		ToClient.VAR: s.setVar(m[1], m[2])
		ToClient.EFFECT: s.setEffect(m[1], m[2], m[3])
		ToClient.TRANSFORM: s.setTransform(m[1])
		ToClient.SKILL: s.setSkill(m[1], m[2])
		ToClient.SPELLS: s.setSpells(_spellsFrom(m[1]))
		ToClient.SPELL_CAST: s.setSpellCast(m[1], m[2])
		ToClient.SPELL_FAILED: s.spellFailed.emit(m[1], m[2])
		ToClient.SHOP_OPENED: s.setShop(m[1], m[2], m[3], _intDict(m[4]), _intDict(m[5]))
		ToClient.SHOP_CLOSED: s.clearShop()
		ToClient.SHOP_DONE: s.shopDone.emit(m[1], m[2])
		ToClient.INVINCIBLE: s.setInvincible(m[1])
		ToClient.ITEM_FIELDS: s.setItemFields(m[1], _fieldsDict(m[2]))

## Na ordem dos campos do _sendEntered.
func _applyEntered(s: PlayerSession, m: Array) -> void:
	s.playerName = m[1]
	s.female = m[2]
	s.stats = _intDict(m[3])
	s.items = _intDict(m[4])
	s.equipment = _intDict(m[5])
	s.skills = _intDict(m[6])
	s.spells = _spellsFrom(m[7])
	s.vars.assign(m[8])
	var now := Time.get_ticks_msec()
	for effect: int in m[9]:
		s.effects[effect] = m[9][effect][0]
		s.effectEnds[effect] = now + m[9][effect][1]
	s.transformMob = m[10]
	s.sitting = m[11]
	s.castEnd = now + m[12]
	s.castDelay = m[13]
	s.chatChannels.assign(m[14])
	s.invincibleEnds = now + m[15]
	s.money = m[16]
	for item: Variant in m[17]:
		if item is int and m[17][item] is Dictionary: s.itemFields[item] = _fieldsDict(m[17][item])
	s.entered.emit()

static func _spellsFrom(list: Array) -> Dictionary[String, SpellInfo]:
	var out: Dictionary[String, SpellInfo] = {}
	for data: Array in list:
		var spell := SpellInfo.fromData(data)
		out[spell.word] = spell
	return out

## Só os pares de números (o que vem da rede pode ter qualquer coisa dentro).
static func _intDict(source: Dictionary) -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	for key: Variant in source:
		if key is int and source[key] is int: out[key] = source[key]
	return out

## Só os pares de nome e número.
static func _fieldsDict(source: Dictionary) -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	for key: Variant in source:
		if key is String and source[key] is int: out[key] = source[key]
	return out

# --- RPCs -----------------------------------------------------------------

func _transmit(peer: int, messages: Array) -> void:
	if multiplayer.is_server(): _fromServer.rpc_id(peer, messages)
	else: _fromClient.rpc_id(peer, messages)

@rpc('authority', 'call_remote', 'reliable', CHANNEL)
func _fromServer(messages: Array) -> void:
	for m: Variant in messages:
		if session and isValid(m, _TO_CLIENT): _apply(session, m)

@rpc('any_peer', 'call_remote', 'reliable', CHANNEL)
func _fromClient(messages: Array) -> void:
	var peer := multiplayer.get_remote_sender_id()
	for m in received(messages, _TO_SERVER, _INTERVALS):
		# a cada mensagem: o pedido anterior pode ter tirado o jogador
		var p: _Player = _players.get(peer)
		if not p: return
		_onRequest(p, m)
