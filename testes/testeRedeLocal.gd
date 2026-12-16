extends Node
## A rede num processo só: a testeRede como servidor e como cliente, cada uma
## com a própria conexão (um SceneMultiplayer por ramo da árvore). Confere a
## fila e as mensagens do NetModule/NetDialog, uma conversa e uma página pela
## DialogBox, a entrada, os avisos e o ping do NetSystem, o estado e os pedidos
## do NetState, o mapa do NetWorld, o NetChat e a saída do jogador. Termina com "N verificação(ões) ok"
## ou as falhas, e sai sozinha. Ver docs/cenas-de-teste.md.
##   godot --headless --path . res://testes/testeRedeLocal.tscn

const CENA := preload('res://testes/testeRede.tscn')
const PORTA := 6931
const ToClient := NetDialog.ToClient
const ToServer := NetDialog.ToServer

## O NetDialog que anota cada RPC que manda.
class NetAnotado extends NetDialog:
	var envios: Array[Array] = []
	func _transmit(peer: int, messages: Array) -> void:
		envios.append(messages)
		super(peer, messages)

	## Os tipos das mensagens de cada RPC desde a última vez.
	func tipos() -> Array:
		var lista := envios.map(func(e: Array) -> Array: return e.map(func(m: Array) -> int: return m[0]))
		envios.clear()
		return lista

## O NetState que anota cada RPC que manda.
class EstadoAnotado extends NetState:
	var envios: Array[Array] = []
	func _transmit(peer: int, messages: Array) -> void:
		envios.append(messages)
		super(peer, messages)

## O NetWorld que anota cada RPC que manda, e em qual delas.
class MundoAnotado extends NetWorld:
	var envios: Array[Array] = []
	func _transmit(peer: int, messages: Array) -> void:
		envios.append(messages.map(func(m: Array) -> int: return m[0]))
		super(peer, messages)

## O NetChat que anota cada RPC que manda.
class ChatAnotado extends NetChat:
	var envios: Array[Array] = []
	func _transmit(peer: int, messages: Array) -> void:
		envios.append(messages)
		super(peer, messages)

## A sessão do servidor que anota os ataques (o mapa do teste não tem monstros).
class SessaoAnotada extends LocalSession:
	var ataques := []
	func attack(mobId: int) -> void: ataques.append(mobId)
	func stopAttack() -> void: ataques.append(0)

var falhas := PackedStringArray()
var verificacoes := 0


func _ready() -> void:
	var servidor := _lado('servidor', '--servidor')
	var cliente := _lado('cliente', '--cliente')
	var ns := servidor.net as NetAnotado
	var nc := cliente.net as NetAnotado
	checa(await ate(func() -> bool: return cliente.botoes.get_child_count() > 0), 'o cliente entra')
	var id := cliente.multiplayer.get_unique_id()
	var jogador: PlayerServer = servidor._jogador(id)
	if not jogador: # sem conexão, o resto não diz nada
		await _fim()
		return

	await _sistema(servidor, cliente, id)
	await _fila(ns, nc, jogador.channel as NetChannel)
	await _invalidas(nc, jogador.channel as NetChannel)
	await _conversas(servidor, cliente, jogador)
	await _estado(servidor, cliente, jogador)
	await _pedidos(servidor, cliente, jogador)
	await _mundo(servidor, cliente, jogador)
	await _chat(servidor, cliente, jogador)
	await _outraSessao(servidor, cliente, jogador)
	await _limites(servidor, cliente, jogador)

	await _recusas(servidor)

	# o cliente cai no meio da conversa
	cliente._pedirFala('npcIdioma')
	checa(await ate(func() -> bool: return jogador.currentNpc != null), 'começa outra conversa')
	cliente.multiplayer.multiplayer_peer.close()
	checa(await ate(func() -> bool: return servidor.multiplayer.get_peers().is_empty()), 'o servidor vê a queda')
	checa(servidor.sistema._senders.is_empty() and servidor.estado._senders.is_empty(), 'e esquece os limites de quem saiu')
	checa(servidor.sistema._entries.is_empty() and not servidor.sistema.accept(id, 'x'), 'e quem caiu não entra mais')
	ns.envios.clear()
	ns.sendNext(id)
	jogador.setVar('hairStyle', 1)
	await quadros(2)
	checa(ns.envios.is_empty() and ns._queues.is_empty() and ns._channels.is_empty() and servidor.estado._players.is_empty()
			and servidor.chat._players.is_empty(), 'e não manda nem guarda nada para quem saiu')
	await _fim()


## A entrada que deu certo, o ping e os avisos.
func _sistema(servidor: Node, cliente: Node, id: int) -> void:
	print('o sistema')
	var ss: NetSystem = servidor.sistema
	var sc: NetSystem = cliente.sistema
	checa(await ate(func() -> bool: return 'conectado como Jogador %d' % id in cliente.status.text), 'o cliente recebe o nome')
	checa(ss.isEntered(id), 'e o servidor sabe que ele entrou')
	checa(await ate(func() -> bool: return cliente.latencia.text.ends_with(' ms')), 'o ping volta: %s' % cliente.latencia.text)
	ss.notice('Olá a todos')
	checa(await ate(func() -> bool: return cliente.status.text == 'Aviso: Olá a todos'), 'o aviso chega')
	var pedidos := [0]
	ss.entryRequested.connect(func(_peer: int, _locale: String) -> void: pedidos[0] += 1)
	sc.enter('en')
	sc._fromClient.rpc_id(1, [[NetSystem.ToServer.ENTER, 'x'], [NetSystem.ToServer.PING, null]])
	await quadros(10)
	checa(pedidos[0] == 0 and servidor.mapa.players().size() == 1, 'entrar de novo é ignorado')


## Quem não entra: outra versão, recusado pelo jogo e quem só conecta.
func _recusas(servidor: Node) -> void:
	print('as recusas')
	var ss: NetSystem = servidor.sistema
	var soUm := func() -> bool: return servidor.multiplayer.get_peers().size() == 1
	var velho := _lado('velho', '--cliente', NetModule.PROTOCOL_VERSION + 1)
	checa(await ate(func() -> bool: return 'Atualize o cliente' in velho.status.text), 'outra versão é recusada')
	checa(servidor.mapa.players().size() == 1, 'e não vira jogador')
	checa(await ate(soUm), 'e o cliente recusado sai')
	checa('Atualize o cliente' in velho.status.text, 'com o motivo ainda na tela')

	ss.entryRequested.disconnect(servidor._onEntrar)
	var recusar := func(peer: int, _locale: String) -> void: ss.refuse(peer, 'Conta bloqueada')
	ss.entryRequested.connect(recusar)
	var barrado := _lado('barrado', '--cliente')
	checa(await ate(func() -> bool: return 'Conta bloqueada' in barrado.status.text), 'o jogo recusa com o motivo dele')
	checa(await ate(soUm), 'e o cliente sai')
	ss.entryRequested.disconnect(recusar)

	# ninguém responde ao pedido: vence o prazo
	ss.entryTimeout = 0.5
	var mudo := _lado('mudo', '--cliente')
	checa(await ate(func() -> bool: return servidor.multiplayer.get_peers().size() == 2), 'outro conecta e não entra')
	checa(await ate(soUm), 'e é desconectado no fim do prazo')
	checa(await ate(func() -> bool: return 'desconectou' in mudo.status.text), 'e fica sabendo')
	checa(ss._entries.size() == 1, 'só quem entrou continua')


## Uma RPC por quadro, na ordem, e os campos intactos do outro lado.
func _fila(ns: NetAnotado, nc: NetAnotado, canal: NetChannel) -> void:
	print('a fila')
	var chegou := []
	nc.linesReceived.connect(func(l: Array[Dictionary]) -> void: chegou.append(l))
	nc.optionsReceived.connect(func(o: PackedStringArray) -> void: chegou.append(o))
	canal.reset()
	canal.begin()
	canal.showLines([{'name': 'Ana', 'text': 'Olá!'}, {'text': 'Anoitece.', 'style': DialogChannel.Style.NARRATION}])
	canal.showLines([{'name': 'Ana', 'text': 'Tchau?'}])
	var opcoes := PackedStringArray(['Sim', 'Não'])
	var escolha := [-2]
	@warning_ignore('missing_await')
	_escolher(canal, opcoes, escolha)
	opcoes[0] = 'mudou' # depois do pedido e antes do envio
	checa(ns.envios.is_empty(), 'nada sai antes do fim do quadro')
	checa(await ate(func() -> bool: return chegou.size() == 3), 'tudo chega')
	checa(ns.tipos() == [[ToClient.BEGIN, ToClient.LINES, ToClient.LINES, ToClient.OPTIONS]], 'numa RPC só, na ordem')
	checa(chegou == [
		[{'name': 'Ana', 'text': 'Olá!', 'style': 0}, {'name': '', 'text': 'Anoitece.', 'style': 1}],
		[{'name': 'Ana', 'text': 'Tchau?', 'style': 0}],
		PackedStringArray(['Sim', 'Não']),
	], 'com os campos como foram pedidos: %s' % [chegou])
	# fora de hora, e a certa no mesmo lote
	nc.advance()
	nc.choose(1)
	checa(await ate(func() -> bool: return escolha[0] != -2) and escolha[0] == 1, 'a resposta volta')
	checa(nc.tipos() == [[ToServer.ADVANCE, ToServer.CHOOSE]], 'também numa RPC só')
	canal.cancel()
	canal.end() # fecha a caixa
	await quadros(5)
	ns.envios.clear()


## O que um cliente alterado (ou de outra versão) pode mandar.
func _invalidas(nc: NetAnotado, canal: NetChannel) -> void:
	print('as mensagens inválidas')
	canal.reset()
	var escolha := [-2]
	@warning_ignore('missing_await')
	_escolher(canal, PackedStringArray(['a', 'b']), escolha)
	nc._fromClient.rpc_id(1, [null, 7, [], ['x'], [999, 1], [ToServer.CHOOSE], [ToServer.CHOOSE, 'b'],
			[ToServer.CHOOSE, 1.0], [float(ToServer.CHOOSE), 1], [ToServer.LANG, {}]])
	await quadros(10)
	checa(escolha[0] == -2, 'são ignoradas')
	ErrosEsperados.inicio()
	nc.choose(9)
	await quadros(10)
	checa(escolha[0] == -2 and ErrosEsperados.fim(['escolha 9 fora']), 'o índice fora das opções é recusado')
	nc._fromClient.rpc_id(1, [[999], [ToServer.CHOOSE, 0, 'campo novo']])
	checa(await ate(func() -> bool: return escolha[0] == 0), 'o tipo e o campo desconhecidos não atrapalham os outros')
	canal.cancel()
	canal.end() # fecha a caixa
	await quadros(5)


## Com NPCs de verdade, pela caixa e pela página do cliente.
func _conversas(servidor: Node, cliente: Node, jogador: PlayerServer) -> void:
	print('as conversas')
	var caixa: DialogBox = cliente.box
	caixa.warnOverflow = false # a janela do headless é minúscula
	jogador.lang = 'en' if TranslationServer.get_locale().begins_with('pt') else 'pt_BR'
	var ns := servidor.net as NetAnotado
	ns.envios.clear()
	cliente._pedirFala('npcIdioma')
	checa(await ate(func() -> bool:
		caixa._onAdvanceInput()
		return caixa.options.get_child_count() == 2), 'o NPC pede o idioma e pergunta')
	await quadros(2) # o botão da opção pega o foco no fim do quadro
	caixa._onOptionPressed(0)
	checa(await ate(func() -> bool:
		caixa._onAdvanceInput()
		return not caixa.visible and not jogador.currentNpc), 'a conversa termina')
	checa(jogador.lang == ScriptLang.findLang(TranslationServer.get_locale()), "e o idioma muda ('%s')" % jogador.lang)
	checa(ns.envios.size() == 3, 'em 3 RPCs do servidor: %s' % [ns.tipos()])

	var pagina: PageBox = cliente.pagina
	cliente._pedirFala('npcBibliotecario')
	checa(await ate(func() -> bool:
		caixa._onAdvanceInput()
		return caixa.options.get_child_count() == 7), 'o Bibliotecário mostra o menu')
	checa(cliente.sessao.isTalking(), 'a sessão do cliente sabe da conversa')
	await quadros(2) # o botão da opção pega o foco no fim do quadro
	caixa._onOptionPressed(1)
	checa(await ate(func() -> bool: return pagina.visible), 'a página abre')
	pagina.close()
	checa(await ate(func() -> bool:
		caixa._onAdvanceInput()
		return caixa.options.get_child_count() == 7), 'e, fechada, o menu volta')
	cliente._cancelar.rpc_id(1)
	checa(await ate(func() -> bool: return not caixa.visible and not jogador.currentNpc), 'cancelar fecha a caixa')
	checa(not cliente.sessao.isTalking(), 'e a conversa acaba na sessão')


const Item := Enums.Item
const Stat := PlayerSession.Stat
const CAMPOS: Array[String] = ['playerName', 'female', 'stats', 'items', 'itemFields', 'money', 'equipment', 'skills', 'vars', 'effects',
	'transformMob', 'sitting', 'castDelay', 'shopNpc', 'shopName', 'shopMoney', 'shopBuy', 'shopSell', 'chatChannels']
const VERME := 1002

## O que a sessão `b` tem de diferente da `a`.
func _diferencas(a: PlayerSession, b: PlayerSession) -> PackedStringArray:
	var out := PackedStringArray()
	for campo in CAMPOS:
		if a.get(campo) != b.get(campo): out.append('%s: %s e %s' % [campo, a.get(campo), b.get(campo)])
	if a.spells.keys() != b.spells.keys() or a.spells.keys().any(func(w: String) -> bool: return not a.spells[w].equals(b.spells[w])):
		out.append('spells: %s e %s' % [a.spells.keys(), b.spells.keys()])
	for efeito in a.effects:
		if absi(a.effectTimeLeft(efeito) - b.effectTimeLeft(efeito)) > 500: out.append('o tempo do efeito %d' % efeito)
	if absi(a.invincibleTimeLeft() - b.invincibleTimeLeft()) > 500: out.append('a invencibilidade')
	return out


func _iguais(a: PlayerSession, b: PlayerSession, oQue: String) -> void:
	var ok := await ate(func() -> bool: return _diferencas(a, b).is_empty(), 2.0)
	checa(ok, oQue if ok else '%s: %s' % [oQue, '; '.join(_diferencas(a, b))])


## Os avisos (o que não fica no estado), na ordem.
func _anotar(s: PlayerSession) -> Array:
	var lista := []
	for nome: String in ['died', 'respawned', 'shopOpened', 'shopClosed']:
		s.connect(nome, func() -> void: lista.append([nome]))
	for nome: String in ['leveledUp', 'expGained', 'messaged']:
		s.connect(nome, func(a: Variant) -> void: lista.append([nome, a]))
	for nome: String in ['pickedUp', 'pickupFailed', 'spellCast', 'spellFailed', 'shopDone']:
		s.connect(nome, func(a: Variant, b: Variant) -> void: lista.append([nome, a, b]))
	return lista


## O que muda no servidor chega ao cliente.
func _estado(servidor: Node, cliente: Node, jogador: PlayerServer) -> void:
	print('o estado')
	var es := servidor.estado as EstadoAnotado
	var id := jogador.name.to_int()
	var sl := es._players[id].session
	var sc: NetSession = cliente.sessao
	await _iguais(sl, sc, 'quem entra recebe tudo')
	checa(sc.items.get(Item.croconut) == 5 and sc.getStat(Stat.MAX_HP) > 0 and sc.getLook(PlayerSession.Look.HAIR) == 2, 'com os itens, o status e a aparência')
	checa(cliente.barras.visible and cliente.inventario.visible, 'e a interface aparece')

	var noServidor := _anotar(sl)
	var noCliente := _anotar(sc)
	await quadros(2)
	es.envios.clear()
	for i in 3: jogador.heal(-1)
	jogador.addItem(Item.croconut, 2)
	jogador.delItem(Item.croconut, 1)
	await quadros(2)
	var enviado := es.envios.duplicate()
	var nossas := func(m: Array) -> bool: return m.slice(0, 2) in [[NetState.ToClient.STAT, Stat.HP], [NetState.ToClient.ITEM, Item.croconut]]
	checa(enviado.size() == 1 and enviado[0].filter(nossas) == [[NetState.ToClient.STAT, Stat.HP, jogador.hp], [NetState.ToClient.ITEM, Item.croconut, 6]],
		'as mudanças do mesmo valor no quadro viram uma: %s' % [enviado])

	jogador.setSkill(Enums.Skill.druida, 1)
	jogador.intelligence = 30
	jogador.vitality = 30
	jogador.setSkill(Enums.Skill.lum, 1)
	jogador.setSkill(Enums.Skill.mago, 1)
	jogador.setSkill(Enums.Skill.mago, 0)
	jogador.setVar('hairStyle', 5)
	jogador.scStart(Enums.Effect.blessing, 60000, 7)
	jogador.scStart(Enums.Effect.poison, 60000, 1)
	jogador.equip(Item.knife)
	jogador.monTransform(VERME, 60000)
	jogador.sit()
	jogador.getExp(500)
	jogador.message('Olá')
	jogador.addItem(Item.ovoAbelha, 1)
	await _iguais(sl, sc, 'status, skills, magias, variáveis, efeitos, equipamento, forma, sentar e os números do ovo')
	checa(sc.spells.has('#lum') and sc.effects.size() == 2 and sc.transformMob == VERME and sc.sitting
			and sc.isEquipped(Item.knife) and sc.getLook(PlayerSession.Look.HAIR) == 5
			and sc.getItemFields(Item.ovoAbelha).get('companionLevel') == 5, 'com os valores certos')
	jogador.scEnd(Enums.Effect.poison)
	await _iguais(sl, sc, 'o efeito acaba')

	jogador._setInvincible()
	checa(await ate(sc.isInvincible), 'a invencibilidade começa')
	await _iguais(sl, sc, 'com o tempo que falta')
	jogador.endInvincible()
	checa(await ate(func() -> bool: return not sc.isInvincible()), 'e acaba antes da hora')
	await quadros(2)
	es.envios.clear()
	jogador.endInvincible()
	await quadros(2)
	checa(es.envios.is_empty(), 'e acabar de novo não manda nada')
	jogador._setInvincible()

	# do zero, com o estado cheio
	var nova := NetSession.new(cliente.estado, cliente.net, cliente.mundo, cliente.chat)
	cliente.estado.session = nova
	es._sendEntered(id)
	await _iguais(sl, nova, 'e quem entrasse agora receberia tudo isso')
	checa(nova.isInvincible(), 'com a invencibilidade')
	cliente.estado.session = sc
	jogador.delItem(Item.ovoAbelha, 1)

	# a morte e a volta no mesmo quadro: a vida de cada aviso é a da hora (pela
	# cena: com `sc` no lambda, a sessão seguraria a si mesma)
	var mortoNaHora := [null, null]
	sc.died.connect(func() -> void: mortoNaHora[0] = cliente.sessao.isDead())
	sc.respawned.connect(func() -> void: mortoNaHora[1] = cliente.sessao.isDead())
	jogador.takeDamage(99999)
	sl.respawn()
	checa(await ate(func() -> bool: return mortoNaHora[1] != null) and mortoNaHora == [true, false], 'a morte chega com a vida em 0, e a volta, com a nova')
	await _iguais(sl, sc, 'e tudo continua igual')
	checa(not noServidor.is_empty() and noCliente == noServidor, 'os avisos chegam na ordem: %s' % [noCliente])


## O que o cliente pede, o servidor faz, e a resposta volta.
func _pedidos(servidor: Node, cliente: Node, jogador: PlayerServer) -> void:
	print('os pedidos')
	var sl: PlayerSession = servidor.estado._players[jogador.name.to_int()].session
	var sc: NetSession = cliente.sessao
	var avisos := _anotar(sc)
	jogador.cell = Vector2i(3, 3)
	sc.moveTo(Vector2i(3, 4))
	sc.sit()
	checa(await ate(func() -> bool: return sc.sitting) and jogador.cell == Vector2i(3, 4), 'andar e sentar, na ordem')
	sc.stand()
	checa(await ate(func() -> bool: return not sc.sitting), 'levantar')
	sc.unequip(Item.knife)
	checa(await ate(func() -> bool: return not sc.isEquipped(Item.knife)), 'tirar')
	sc.equip(Item.knife)
	checa(await ate(func() -> bool: return sc.isEquipped(Item.knife)), 'equipar')
	var pontos := sc.getStat(Stat.STATUS_POINT)
	var agi := sc.getStat(Stat.AGI)
	sc.statusUp(Stat.AGI)
	checa(pontos > 0 and await ate(func() -> bool: return sc.getStat(Stat.AGI) == agi + 1 and sc.getStat(Stat.STATUS_POINT) < pontos), 'subir um atributo')

	var tinha := sc.items[Item.croconut]
	sc.dropItem(Item.croconut, 2)
	checa(await ate(func() -> bool: return sc.items[Item.croconut] == tinha - 2), 'largar')
	var noChao: Dictionary = servidor.mapa.floorItemList()[0]
	sc.moveTo(noChao.cell)
	sc.takeItem(noChao.id)
	checa(await ate(func() -> bool: return ['pickedUp', Item.croconut, 2] in avisos) and sc.items[Item.croconut] == tinha, 'e pegar')

	jogador.heal(0, 9999)
	sc.castSpell('#lum')
	checa(await ate(func() -> bool: return avisos.any(func(a: Array) -> bool: return a[0] in ['spellCast', 'spellFailed'] and a[1] == '#lum')), 'lançar a magia: %s' % [avisos.back()])

	jogador.openShop(Shop.new('npcGodette', 'Godette', {Item.croconut: 10}))
	checa(await ate(func() -> bool: return sc.isShopOpen()), 'a loja abre')
	await _iguais(sl, sc, 'com as listas')
	var ouro := sc.items[Item.gold]
	sc.buyItems({Item.croconut: 3})
	checa(await ate(func() -> bool: return ['shopDone', false, 0] in avisos) and sc.items[Item.gold] == ouro - 30, 'comprar')
	sc.sellItems({Item.croconut: 1})
	checa(await ate(func() -> bool: return ['shopDone', true, 0] in avisos) and sc.items[Item.croconut] == tinha + 2, 'vender')
	sc.closeShop()
	checa(await ate(func() -> bool: return not sc.isShopOpen()) and not jogador.shop, 'fechar a loja')

	jogador.takeDamage(99999)
	checa(await ate(sc.isDead), 'a morte')
	sc.respawn()
	checa(await ate(func() -> bool: return not sc.isDead()), 'e a volta')
	sc.useItem(Item.croconut)
	checa(await ate(sc.isTalking) and cliente.box.visible, 'usar o item que conversa')
	cliente._cancelar.rpc_id(1)
	checa(await ate(func() -> bool: return not sc.isTalking()), 'e cancelar')

	# o que um cliente alterado pode pedir
	await _iguais(sl, sc, 'tudo igual nos dois lados')
	var antes := jogador.items.duplicate()
	ErrosEsperados.inicio()
	for item: int in [0, -1, 987654, Item.gold]:
		sc.equip(item)
		sc.unequip(item)
		sc.useItem(item)
		sc.dropItem(item, 1)
	for qtd: int in [0, -5, 99999]: sc.dropItem(Item.croconut, qtd)
	for npc: String in ['', 'nada', '../p1', '/root']: sc.talk(npc)
	sc.takeItem(987654)
	sc.attack(987654)
	sc.castSpell('#nada', 'x', -1)
	sc.statusUp(Stat.HP)
	sc.respawn()
	sc.closeShop()
	sc.buyItems({Item.croconut: 1})
	cliente.estado.post(1, NetState.ToServer.BUY, {'x': [], Item.croconut: 'muitos'})
	cliente.estado.post(1, NetState.ToServer.MOVE, 'x')
	cliente.estado.post(1, NetState.ToServer.MOTION, Vector2(INF, NAN), Vector2(NAN, 0), 1 << 40)
	cliente.estado.post(1, NetState.ToServer.ENTER, 'pt_BR') # já entrou
	await quadros(15)
	checa(ErrosEsperados.fim([]), 'os pedidos sem sentido não dão erro no servidor')
	checa(jogador.items == antes and not jogador.currentNpc, 'nem mudam nada')
	await _iguais(sl, sc, 'e os dois lados continuam iguais')


## O que a vista `b` tem de diferente da `a` (os jogadores, à parte: cada um não vê a si mesmo).
func _diferencasDoMapa(a: WorldView, b: WorldView) -> PackedStringArray:
	var out := PackedStringArray()
	for campo: String in ['mapId', 'instanceId', 'npcs', 'mobs', 'floorItems']:
		if a.get(campo) != b.get(campo): out.append('%s: %s e %s' % [campo, a.get(campo), b.get(campo)])
	return out


## O que a vista avisa, na ordem.
func _anotarMapa(v: WorldView) -> Array:
	var lista := []
	for nome: String in ['floorItemAdded', 'floorItemRemoved', 'mobSpawned', 'mobDied', 'mobLeft']:
		v.connect(nome, func(a: Variant) -> void: lista.append([nome, a]))
	for nome: String in ['npcChanged', 'npcTalked', 'mobWalked']:
		v.connect(nome, func(a: Variant, b: Variant) -> void: lista.append([nome, a, b]))
	for nome: String in ['playerHitMob', 'mobHitPlayer', 'mobHitMob']:
		v.connect(nome, func(a: Variant, b: Variant, c: int, d: int, e: int) -> void: lista.append([nome, a, b, c, d, e]))
	return lista


## O mapa: a Bia, no mesmo mapa e sem rede, vê o que o cliente tem que ver.
func _mundo(servidor: Node, cliente: Node, jogador: PlayerServer) -> void:
	print('o mapa')
	const To := NetWorld.ToClient
	var mapa: Map = servidor.mapa
	var mundo := servidor.mundo as MundoAnotado
	var id := jogador.name.to_int()
	var vista: WorldView = cliente.vista
	checa(vista.mapId == 'mapa' and vista.npcs.is_empty(), 'quem entra recebe o mapa')

	(mapa.get_node('npcGodette') as ScriptNode).sprite = 142
	var vermes := mapa.monster(5, 5, VERME, 3)
	for verme in vermes: verme.set_process(false)
	mapa.makeItem(Item.croconut, 2, 7, 7)
	var vila := Map.new()
	vila.name = 'vila'
	servidor.add_child(vila)
	var bia := PlayerServer.new()
	bia.name = 'bia'
	bia.playerName = 'Bia'
	bia.sex = PlayerServer.Sex.FEMALE
	mapa.add_child(bia)
	bia.addItem(Item.knife)
	bia.setVar('hairStyle', 7)
	var gabarito := WorldView.new()
	bia.world = gabarito
	checa(await ate(func() -> bool: return vista.players.has('Bia')), 'outro jogador aparece')
	var chegadas := []
	vista.mapEntered.connect(func(mapId: String, cell: Vector2i) -> void: chegadas.append([mapId, cell]))
	jogador.warp('mapa', 4, 6)
	checa(await ate(func() -> bool: return chegadas == [['mapa', Vector2i(4, 6)]]), 'o warp no mesmo mapa: %s' % [chegadas])
	checa(_diferencasDoMapa(gabarito, vista).is_empty() and vista.npcs.size() == 1 and vista.mobs.size() == 3 and not vista.floorItems.is_empty(),
		'com os NPCs, os monstros e os itens: %s' % ['; '.join(_diferencasDoMapa(gabarito, vista))])
	var daBia := func() -> bool: return vista.players == {'Bia': bia.info()}
	checa(daBia.call() and vista.players.Bia.vars.hairStyle == 7, 'e a Bia como ela está')

	# tudo no mesmo quadro
	var avisosDaBia := _anotarMapa(gabarito)
	var avisos := _anotarMapa(vista)
	var caminho: Array[Vector2i] = [Vector2i(5, 6), Vector2i(5, 7)]
	var a := vermes[0].id
	var b := vermes[1].id
	await quadros(2)
	mundo.envios.clear()
	mapa.disableNpc('npcGodette')
	mapa.npcTalk('npcGodette', 'Olá!')
	mapa.mobWalked.emit(a, caminho)
	mapa.playerHitMob.emit(bia, b, 12, WorldChannel.Hit.CRITICAL, 900)
	mapa.mobHitPlayer.emit(b, jogador, 0, WorldChannel.Hit.DODGE, 800)
	mapa.mobHitMob.emit(a, b, 3, WorldChannel.Hit.NORMAL, 700)
	vermes[1].remove()
	mapa.makeItem(Item.croconut, 1, 8, 8)
	mapa.clearFloorItem(mapa.floorItems.keys()[0])
	mapa.monster(9, 9, VERME)[0].set_process(false)
	checa(await ate(func() -> bool: return avisos.size() == avisosDaBia.size()) and avisos == avisosDaBia and avisos.size() == 10,
		'os avisos chegam na ordem: %s' % [avisos])
	checa(mundo.envios.size() == 1, 'numa RPC só: %s' % [mundo.envios])
	checa(_diferencasDoMapa(gabarito, vista).is_empty(), 'e o mapa fica igual')

	mundo.envios.clear()
	bia.cell = Vector2i(0, 9)
	for x in range(1, 5): bia.moveTo(Vector2i(x, 9))
	bia.setVar('hairStyle', 3)
	bia.equip(Item.knife)
	bia.sit()
	bia.monTransform(VERME, 60000)
	checa(await ate(daBia) and vista.players.Bia.cell == Vector2i(4, 9) and vista.players.Bia.equipment.size() > 0, 'a Bia anda, se veste, senta e vira monstro')
	checa(mundo.envios.size() == 1 and mundo.envios[0].count(To.PLAYER_MOVE) == 1, 'os passos do mesmo quadro viram um: %s' % [mundo.envios])
	mundo.envios.clear()
	for x in range(1, 4): bia.setMotion(MapGrid.centerOf(Vector2i(4, 9)) + Vector2(x, 0.25), Vector2(150.5, 0), 0)
	checa(await ate(daBia) and vista.players.Bia.velocity == Vector2(150.5, 0) and vista.players.Bia.point == bia.point, 'o movimento em pixels chega igual')
	checa(mundo.envios == [[To.PLAYER_MOTION]], 'e o do mesmo quadro vira um: %s' % [mundo.envios])
	bia.setMotion(bia.point, Vector2.ZERO, 180)
	bia.takeDamage(99999)
	checa(await ate(daBia) and vista.players.Bia.dead, 'morre')
	bia.saveMap = 'mapa'
	bia.respawn()
	checa(await ate(daBia) and not vista.players.Bia.dead, 'e volta')

	# o monstro que vai para longe some, vivo, e volta
	var longe := []
	vista.mobLeft.connect(func(mobId: int) -> void: longe.append(mobId))
	var fujao := vermes[2]
	fujao.cell = Vector2i(100, 100)
	mapa.area.moved(fujao)
	checa(await ate(func() -> bool: return longe == [fujao.id]) and fujao.id not in vista.mobs, 'o monstro que sai de perto some')
	fujao.cell = Vector2i(6, 6)
	mapa.area.moved(fujao)
	checa(await ate(func() -> bool: return fujao.id in vista.mobs) and vista.mobs[fujao.id] == fujao.info(), 'e volta, como está')

	# os golpes sozinhos vão na RPC que pode perder
	mundo.envios.clear()
	avisos.clear()
	mapa.playerHitMob.emit(bia, a, 5, WorldChannel.Hit.NORMAL, 900)
	checa(await ate(func() -> bool: return avisos == [['playerHitMob', 'Bia', a, 5, WorldChannel.Hit.NORMAL, 900]]), 'um golpe sozinho chega')

	# o cliente ainda anda no mapa antigo quando o servidor já o levou
	var sc: NetSession = cliente.sessao
	chegadas.clear()
	jogador.warp('vila', 1, 1)
	sc.moveTo(Vector2i(2, 2))
	sc.reportMotion(MapGrid.centerOf(Vector2i(1, 2)), Vector2(100, 0), 0)
	checa(await ate(func() -> bool: return chegadas == [['vila', Vector2i(1, 1)]]), 'a troca de mapa')
	checa(vista.mobs.is_empty() and vista.npcs.is_empty() and vista.players.is_empty(), 'esquece o anterior')
	await quadros(5)
	checa(jogador.cell == Vector2i(1, 1) and not jogador.velocity and (jogador.world as NetWorldChannel).arriving == 0, 'o passo do mapa antigo não vale no novo')
	cliente.estado.envios.clear()
	for i in 3: sc.moveTo(Vector2i(2, 2))
	checa(await ate(func() -> bool: return jogador.cell == Vector2i(2, 2)), 'e o seguinte, no mesmo tile, vale')
	checa(cliente.estado.envios == [[[NetState.ToServer.MOVE, Vector2i(2, 2)]]], 'pedido uma vez só')
	bia.warp('vila', 2, 2)
	checa(await ate(daBia), 'a Bia chega')
	var noPonto := MapGrid.centerOf(Vector2i(2, 2)) + Vector2(3.5, -2)
	sc.reportMotion(noPonto, Vector2(0, 120), 90)
	checa(await ate(func() -> bool: return gabarito.players[jogador.playerName].point == noPonto) and gabarito.players[jogador.playerName].velocity == Vector2(0, 120),
		'e vê o jogador remoto andar em pixels')

	# o passo que não vale: o cliente volta, e os que já vinham dele se perdem
	var correcoes := []
	vista.positionFixed.connect(func(cell: Vector2i) -> void: correcoes.append(cell))
	cliente.estado.envios.clear()
	for cell: Vector2i in [Vector2i(9, 9), Vector2i(3, 2), Vector2i(4, 2)]: sc.moveTo(cell)
	checa(await ate(func() -> bool: return not correcoes.is_empty()) and correcoes == [Vector2i(2, 2)], 'o salto volta: %s' % [correcoes])
	await quadros(5)
	checa(jogador.cell == Vector2i(2, 2) and correcoes.size() == 1 and (jogador.world as NetWorldChannel).arriving == 0, 'uma vez só, e os passos a caminho não valem')
	checa(gabarito.players[jogador.playerName].point == MapGrid.centerOf(Vector2i(2, 2)) and not gabarito.players[jogador.playerName].velocity, 'e a Bia o vê parado no tile')
	sc.moveTo(Vector2i(3, 2))
	checa(await ate(func() -> bool: return jogador.cell == Vector2i(3, 2)), 'e dali ele anda de novo')
	jogador.warp('vila', 2, 2)
	await quadros(5)
	bia.queue_free()
	checa(await ate(func() -> bool: return vista.players.is_empty()), 'e sai do jogo')

	# mensagens malformadas não perdem as outras do lote
	avisos.clear()
	mundo._fromServer.rpc_id(id, [null, [999], [To.MOB, [1, 2]], [To.MOB, ['x', 0, Vector2i.ZERO, 0, [], false, '']], [To.PLAYER, []],
		[To.MOB_WALK, 1, ['x']], [To.FLOOR_ITEM, [1, 2, 3, Vector2i.ONE, Vector2i.ONE, 'campo novo']]])
	checa(await ate(func() -> bool: return not avisos.is_empty()) and avisos.size() == 1 and vista.floorItems[1].item == 2, 'as mensagens malformadas são ignoradas')

	# o mapa que chega antes do estado
	var outra := WorldView.new()
	cliente.mundo.world = null
	vila.sendMap(jogador)
	await quadros(5)
	checa(outra.mapId == '', 'sem ninguém para receber, o mapa espera')
	cliente.mundo.world = outra
	checa(outra.mapId == 'vila', 'e é entregue depois')
	cliente.mundo.world = vista
	jogador.warp('mapa', 3, 3)
	checa(await ate(func() -> bool: return vista.mapId == 'mapa'), 'de volta')
	var copia := Map.new()
	copia.name = 'vila#7'
	servidor.add_child(copia)
	jogador.warp('vila#7', 2, 2)
	checa(await ate(func() -> bool: return vista.mapId == 'vila' and vista.instanceId == '7'), 'a cópia do mapa chega com o id do mapa e o da instância')
	jogador.warp('mapa', 3, 3)
	checa(await ate(func() -> bool: return vista.mapId == 'mapa' and vista.instanceId == ''), 'e a volta, sem instância')
	copia.queue_free()


## O chat: a Bia, no servidor e sem rede, conversa com o cliente.
func _chat(servidor: Node, cliente: Node, jogador: PlayerServer) -> void:
	print('o chat')
	const Fail := PlayerSession.ChatFail
	var cs := servidor.chat as ChatAnotado
	var cc := cliente.chat as ChatAnotado
	var sc: NetSession = cliente.sessao
	var eu := jogador.playerName
	var bia := PlayerServer.new()
	bia.name = 'bia'
	bia.playerName = 'Bia'
	bia.cell = jogador.cell
	servidor.mapa.add_child(bia)
	var daBia := []
	bia.chatted.connect(func(canal: String, quem: String, texto: String) -> void: daBia.append([canal, quem, texto]))
	var lidas := []
	sc.chatReceived.connect(func(canal: String, quem: String, texto: String) -> void: lidas.append([canal, quem, texto]))
	var recusas := []
	sc.chatFailed.connect(func(canal: String, motivo: Fail) -> void: recusas.append([canal, motivo]))
	checa(sc.chatChannels == ['#world'], 'o cliente conhece os canais')
	await quadros(2)
	cs.envios.clear()
	cc.envios.clear()

	sc.chat('', ' oi\tgente ')
	checa(await ate(func() -> bool: return lidas == [['', eu, 'oi gente']]), 'a própria fala volta: %s' % [lidas])
	checa(daBia == [['', eu, 'oi gente']], 'e quem está perto a lê')
	lidas.clear()
	cs.envios.clear()
	bia.chat('', 'olá')
	bia.chat('#world', '[b]a todos[/b]')
	bia.chat('@' + eu, 'psiu')
	checa(await ate(func() -> bool: return lidas.size() == 3)
			and lidas == [['', 'Bia', 'olá'], ['#world', 'Bia', '[b]a todos[/b]'], ['@Bia', 'Bia', 'psiu']], 'os três canais, na ordem: %s' % [lidas])
	checa(cs.envios.size() == 1, 'numa RPC só')
	lidas.clear()
	sc.chat('@Bia', 'sim?')
	checa(await ate(func() -> bool: return lidas == [['@Bia', eu, 'sim?']]) and daBia.back() == ['@' + eu, eu, 'sim?'], 'a resposta particular')

	lidas.clear()
	cc.envios.clear()
	sc.chat('@Ninguém', 'a')
	sc.chat('', 'x'.repeat(5000))
	sc.chat('#outro', 'b')
	checa(await ate(func() -> bool: return recusas.size() == 3)
			and recusas == [['@Ninguém', Fail.OFFLINE], ['', Fail.TOO_LONG], ['#outro', Fail.CHANNEL]], 'a que não sai diz por quê: %s' % [recusas])
	checa(lidas.is_empty() and cc.envios[0][1][2].length() == PlayerSession.CHAT_MAX + 1, 'e a comprida nem vai inteira')
	var magias := _anotar(sc)
	sc.chat('', '#lum Bia')
	checa(await ate(func() -> bool: return magias.any(func(a: Array) -> bool: return a[0] in ['spellCast', 'spellFailed'])) and lidas.is_empty(), 'a palavra da magia a lança')

	recusas.clear()
	jogador._chatResetAt = 0
	for i in 20: sc.chat('', 'fala %d' % i)
	checa(await ate(func() -> bool: return lidas.size() + recusas.size() == 20) and lidas.size() == PlayerServer.FLOOD_LINES
			and recusas.all(func(r: Array) -> bool: return r == ['', Fail.FLOOD]), 'o anti-flood')
	jogador._chatResetAt = 0

	# mais gente falando no #world do que dá para ler
	await get_tree().create_timer(NetChat.WORLD_TIME / 1000.0).timeout
	lidas.clear()
	const N := NetChat.WORLD_LINES
	for i in 3 * N: jogador.chatted.emit('#world', 'Alguém', str(i))
	bia.chat('@' + eu, 'e eu?')
	jogador.chat('#world', 'minha')
	var textos := func() -> Array: return lidas.map(func(m: Array) -> String: return m[2])
	var primeiras := range(N).map(str) + ['e eu?', 'minha']
	checa(await ate(func() -> bool: return lidas.size() >= N + 2) and textos.call() == primeiras, 'o #world tem limite, e a particular e a própria fala, não: %s' % [textos.call()])
	checa(await ate(func() -> bool: return lidas.size() > N + 2) and textos.call() == primeiras + range(2 * N, 3 * N).map(str), 'as últimas vêm depois, e as do meio se perdem: %s' % [textos.call()])
	await get_tree().create_timer(NetChat.WORLD_TIME / 1000.0).timeout
	lidas.clear()
	bia.chat('#world', 'calmo')
	checa(await ate(func() -> bool: return textos.call() == ['calmo']), 'e, passado o aperto, volta ao normal')

	# o que um cliente alterado pode mandar
	lidas.clear()
	recusas.clear()
	jogador._chatResetAt = 0
	cc._fromClient.rpc_id(1, [null, [], [999, 'a'], [1], [1, 'a'], [1, '', 7], [1, '@' + 'x'.repeat(9999), 'a'], [1, '', 'vale', 'campo novo']])
	cs._fromServer.rpc_id(jogador.name.to_int(), [null, [999], [1, 'a'], [2, '', 'x'], [1, '', 'Bia', 'também']])
	checa(await ate(func() -> bool: return lidas.size() == 2), 'as malformadas não perdem as outras: %s' % [lidas])
	await quadros(5)
	checa(lidas.size() == 2 and recusas.is_empty(), 'e são ignoradas')

	# a mensagem que chega antes do estado
	lidas.clear()
	cc.session = null
	bia.chat('', 'antes')
	await quadros(5)
	checa(lidas.is_empty(), 'sem a sessão, a mensagem espera')
	cc.session = sc
	checa(textos.call() == ['antes'], 'e é entregue depois')
	bia.queue_free()
	await quadros(2)


## Trocar a sessão do jogador: a velha é liberada, e a nova só atende depois de entrar.
func _outraSessao(servidor: Node, cliente: Node, jogador: PlayerServer) -> void:
	print('outra sessão')
	await quadros(2) # a função anterior solta as variáveis dela
	var id := jogador.name.to_int()
	var estado: NetState = servidor.estado
	var velha: WeakRef = weakref(estado._players[id].session)
	var nova := SessaoAnotada.new(jogador)
	estado.register(id, nova, NetWorldChannel.new(servidor.mundo, id), jogador.channel)
	servidor.chat.register(id, nova)
	checa(velha.get_ref() == null, 'a sessão trocada é liberada')
	var velhaNoCliente: WeakRef = weakref(cliente.sessao)
	var ditas := []
	jogador.chatted.connect(func(_canal: String, _quem: String, texto: String) -> void: ditas.append(texto))
	cliente.sessao.sit()
	cliente.sessao.chat('', 'cedo')
	await quadros(10)
	checa(not jogador.sitting and ditas.is_empty(), 'antes de entrar, os pedidos não valem')
	var sc := NetSession.new(cliente.estado, cliente.net, cliente.mundo, cliente.chat)
	cliente.sessao = sc
	cliente.barras.setup(sc)
	cliente.inventario.setup(sc)
	var vista := WorldView.new()
	sc.enter(vista, UiChannel.new(cliente.box, cliente.pagina), 'pt_BR')
	checa(velhaNoCliente.get_ref() == null, 'a velha do cliente também')
	checa(await ate(func() -> bool: return jogador.lang == 'pt_BR'), 'o idioma vem na entrada')
	sc.attack(7)
	sc.stopAttack()
	checa(await ate(func() -> bool: return nova.ataques == [7, 0]), 'atacar e parar')
	await _iguais(nova, sc, 'e o estado é o dela')
	checa(vista.mapId == 'mapa' and not vista.mobs.is_empty(), 'e o mapa vai para a vista nova')
	sc.chat('', 'agora')
	checa(await ate(func() -> bool: return ditas == ['agora']), 'e o chat volta a valer')


## O que passa dos limites do NetModule (docs/rede.md, "O que o cliente pode mandar").
func _limites(servidor: Node, cliente: Node, jogador: PlayerServer) -> void:
	print('os limites')
	const To := NetState.ToServer
	@warning_ignore("integer_division")
	const DE_UMA_VEZ := NetModule.REQUEST_CREDIT / NetModule.REQUEST_INTERVAL
	var id := jogador.name.to_int()
	var estado: NetState = cliente.estado
	var ataques: Array = (servidor.estado._players[id].session as SessaoAnotada).ataques
	await get_tree().create_timer(NetModule.REQUEST_CREDIT / 1000.0).timeout # o saldo cheio
	ataques.clear()
	for i in 100: estado.post(1, To.ATTACK, i)
	estado.post(1, To.STOP_ATTACK)
	checa(await ate(func() -> bool: return ataques.has(0) and ataques.back() == 0), 'os outros tipos não esperam o que passou do limite')
	checa(ataques == range(DE_UMA_VEZ) + [0], 'de uma vez, só o saldo do tipo: %s' % [ataques])
	await get_tree().create_timer(3.5 * NetModule.REQUEST_INTERVAL / 1000.0).timeout
	ataques.clear()
	for i in 100: estado.post(1, To.ATTACK, i)
	await quadros(10)
	checa(ataques.size() >= 3 and ataques.size() <= 10, 'depois, um a cada intervalo: %d' % ataques.size())
	var mundo := jogador.world as NetWorldChannel
	mundo.arriving = 100
	for i in 100: estado.post(1, To.ARRIVED)
	checa(await ate(func() -> bool: return mundo.arriving == 0), 'a chegada ao mapa não tem limite')
	checa(servidor.multiplayer.get_peers().size() == 1, 'e ninguém é desconectado por isso')

	# quem manda dados demais, de uma vez (antes de entrar também) ou aos poucos
	servidor.sistema.entryRequested.disconnect(servidor._onEntrar)
	for caso: String in ['grande', 'muitos']:
		var mau := _lado(caso, '--cliente')
		checa(await ate(func() -> bool: return servidor.multiplayer.get_peers().size() == 2), 'outro cliente conecta')
		checa(cliente.multiplayer.get_peers() == PackedInt32Array([1]) and mau.multiplayer.get_peers() == PackedInt32Array([1]),
				'e um não sabe do outro (server_relay)')
		ErrosEsperados.inicio()
		if caso == 'grande':
			mau.chat._fromClient.rpc_id(1, [[NetChat.ToServer.SAY, '', 'x'.repeat(NetModule.BYTES_MAX)]])
		else:
			for i in 1000: mau.estado._fromClient.rpc_id(1, [[To.SIT]])
		checa(await ate(func() -> bool: return 'desconectou' in mau.status.text), '%s: é desconectado' % caso)
		checa(await ate(func() -> bool: return servidor.multiplayer.get_peers().size() == 1), '%s: e sai do servidor' % caso)
		checa(ErrosEsperados.fim(['dados demais']), '%s: com um aviso só' % caso)
		checa(NetModule._kicked.is_empty() and servidor.estado._senders.keys() == [id] and servidor.chat._senders.keys() == [id],
				'%s: e nada dele fica guardado' % caso)
	servidor.sistema.entryRequested.connect(servidor._onEntrar)
	checa(servidor.sistema.isEntered(id), 'e quem já jogava continua')


## Sem esperar: a resposta fica em `resposta[0]`.
func _escolher(canal: NetChannel, opcoes: PackedStringArray, resposta: Array) -> void:
	resposta[0] = await canal.requestChoice(opcoes)


## Uma testeRede com a própria conexão, no ramo `nome`.
func _lado(nome: String, papel: String, versao := NetModule.PROTOCOL_VERSION) -> Node:
	var ramo := Node.new()
	ramo.name = nome
	add_child(ramo)
	get_tree().set_multiplayer(SceneMultiplayer.new(), ramo.get_path())
	var cena := CENA.instantiate()
	cena.get_node('net').set_script(NetAnotado)
	cena.get_node('estado').set_script(EstadoAnotado)
	cena.get_node('mundo').set_script(MundoAnotado)
	cena.get_node('chat').set_script(ChatAnotado)
	cena.papel = papel
	cena.porta = PORTA
	cena.get_node('sistema').version = versao
	ramo.add_child(cena)
	return cena


## Espera até `pronto` (false se passou do tempo).
func ate(pronto: Callable, segundos := 5.0) -> bool:
	var limite := Time.get_ticks_msec() + int(segundos * 1000)
	while not pronto.call():
		if Time.get_ticks_msec() > limite: return false
		await get_tree().process_frame
	return true


func quadros(n: int) -> void:
	for i in n: await get_tree().process_frame


func checa(ok: bool, oQue: String) -> void:
	verificacoes += 1
	print_rich(('  [color=green]ok[/color]  ' if ok else '  [color=red]FALHOU[/color]  ') + oQue)
	if not ok: falhas.append(oQue)


func _fim() -> void:
	print()
	if falhas.is_empty(): print_rich('[color=green]%d verificação(ões) ok[/color]' % verificacoes)
	else: print_rich('[color=red]%d falha(s):[/color]\n  %s' % [falhas.size(), '\n  '.join(falhas)])
	for ramo in get_children():
		get_tree().set_multiplayer(null, ramo.get_path())
		ramo.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if falhas else 0)
