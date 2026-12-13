extends Node
## A rede num processo só: a testeRede como servidor e como cliente, cada uma
## com a própria conexão (um SceneMultiplayer por ramo da árvore). Confere a
## fila e as mensagens do NetModule/NetDialog, uma conversa e uma página pela
## DialogBox, a entrada, os avisos e o ping do NetSystem e a saída do jogador. Termina com "N verificação(ões) ok"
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

	await _recusas(servidor)

	# o cliente cai no meio da conversa
	cliente._pedirFala('npcIdioma')
	checa(await ate(func() -> bool: return jogador.currentNpc != null), 'começa outra conversa')
	cliente.multiplayer.multiplayer_peer.close()
	checa(await ate(func() -> bool: return servidor.multiplayer.get_peers().is_empty()), 'o servidor vê a queda')
	checa(servidor.sistema._entries.is_empty() and not servidor.sistema.accept(id, 'x'), 'e quem caiu não entra mais')
	ns.envios.clear()
	ns.sendNext(id)
	await quadros(2)
	checa(ns.envios.is_empty() and ns._queues.is_empty() and ns._channels.is_empty(), 'e não manda nem guarda nada para quem saiu')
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
	await quadros(2) # o botão da opção pega o foco no fim do quadro
	caixa._onOptionPressed(1)
	checa(await ate(func() -> bool: return pagina.visible), 'a página abre')
	pagina.close()
	checa(await ate(func() -> bool:
		caixa._onAdvanceInput()
		return caixa.options.get_child_count() == 7), 'e, fechada, o menu volta')
	cliente._cancelar.rpc_id(1)
	checa(await ate(func() -> bool: return not caixa.visible and not jogador.currentNpc), 'cancelar fecha a caixa')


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
