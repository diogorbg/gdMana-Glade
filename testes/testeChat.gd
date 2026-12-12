extends Node
## O chat do servidor (PlayerServer.chat): quem está perto, o #world, a
## conversa particular, a magia pela palavra, o anti-flood e o que é recusado,
## pela LocalSession. Termina com "N verificação(ões) ok" ou as falhas, e sai
## sozinha. Ver docs/cenas-de-teste.md.
##   godot --headless --path . res://testes/testeChat.tscn

const Fail := PlayerSession.ChatFail

var falhas := PackedStringArray()
var verificacoes := 0
## O que cada jogador leu desde o último falar(): nome → ['canal|quem|texto'].
var lidas: Dictionary[String, Array] = {}


func _ready() -> void:
	var mapas := Node.new()
	add_child(mapas)
	var praia := _mapa(mapas, '007')
	var vila := _mapa(mapas, '007-4')
	var ana := _jogador(praia, 'Ana', Vector2i(10, 10))
	_jogador(praia, 'Beto', Vector2i(10 + Map.AREA_SIZE, 10))
	_jogador(praia, 'Longe', Vector2i(11 + Map.AREA_SIZE, 10))
	_jogador(vila, 'Dona Vila', Vector2i(10, 10))
	var sessao := LocalSession.new(ana)
	sessao.enter(WorldChannel.new(), ConsoleChannel.new(), '')
	var daSessao := []
	sessao.chatReceived.connect(func(canal: String, quem: String, texto: String) -> void: daSessao.append([canal, quem, texto]))
	checa(sessao.chatChannels == ['#world'], 'a sessão conhece os canais')

	sessao.chat('', '  oi\tgente\n')
	checa(daSessao == [['', 'Ana', 'oi gente']], 'a própria fala volta, numa linha só %s' % [daSessao])
	checa(lidas == {'Ana': ['|Ana|oi gente'], 'Beto': ['|Ana|oi gente']}, 'só quem está perto lê: %s' % lidas)
	checa(falar(ana, '#world', 'olá') == Fail.OKAY and lidas.size() == 4, 'o #world vai a todos os mapas')
	checa(falar(ana, '@Dona Vila', 'psiu') == Fail.OKAY
			and lidas == {'Dona Vila': ['@Ana|Ana|psiu'], 'Ana': ['@Dona Vila|Ana|psiu']}, 'a particular, só aos dois: %s' % lidas)
	checa(falar(ana, '@Ninguém', 'a') == Fail.OFFLINE and lidas.is_empty(), 'quem não está no jogo')
	checa(falar(ana, '@Ana', 'b') == Fail.SELF, 'falar sozinho')
	checa(falar(ana, '#outro', 'c') == Fail.CHANNEL, 'canal que não existe')
	checa(falar(ana, '', 'x'.repeat(PlayerSession.CHAT_MAX)) == Fail.OKAY, 'o tamanho máximo passa')
	checa(falar(ana, '', 'x'.repeat(PlayerSession.CHAT_MAX + 1)) == Fail.TOO_LONG and lidas.is_empty(), 'e uma letra a mais, não')
	checa(falar(ana, '', ' \n ') == Fail.OKAY and lidas.is_empty(), 'a vazia não é nada')

	var recusadas := []
	ana.spellFailed.connect(func(palavra: String, _motivo: Spell.Fail) -> void: recusadas.append(palavra))
	falar(ana, '', '#lum Beto')
	checa(recusadas == ['#lum'] and lidas.is_empty(), 'a palavra da magia a lança, e ninguém lê')

	ana._chatResetAt = 0
	var saíram := 0
	for i in 20: saíram += int(falar(ana, '', 'fala %d' % i) == Fail.OKAY)
	checa(saíram == PlayerServer.FLOOD_LINES, 'no máximo %d em %d ms (%d)' % [PlayerServer.FLOOD_LINES, PlayerServer.FLOOD_TIME, saíram])
	ana._chatResetAt = 0
	saíram = 0
	for i in 20: saíram += int(falar(ana, '', 'igual') == Fail.OKAY)
	checa(saíram == 4, 'e menos, repetidas (%d)' % saíram)
	ana._chatResetAt = 0
	checa(falar(ana, '', 'voltei') == Fail.OKAY, 'depois do tempo, volta a falar')

	print()
	if falhas.is_empty(): print_rich('[color=green]%d verificação(ões) ok[/color]' % verificacoes)
	else: print_rich('[color=red]%d falha(s):[/color]\n  %s' % [falhas.size(), '\n  '.join(falhas)])
	mapas.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if falhas else 0)


func _mapa(pai: Node, id: String) -> Map:
	var mapa := Map.new()
	mapa.name = id
	pai.add_child(mapa)
	return mapa


func _jogador(mapa: Map, nome: String, tile: Vector2i) -> PlayerServer:
	var p := PlayerServer.new()
	p.name = nome
	p.playerName = nome
	p.cell = tile
	mapa.add_child(p)
	p.chatted.connect(func(canal: String, quem: String, texto: String) -> void:
		if nome not in lidas: lidas[nome] = []
		lidas[nome].append('%s|%s|%s' % [canal, quem, texto]))
	return p


func falar(p: PlayerServer, canal: String, texto: String) -> Fail:
	lidas.clear()
	return p.chat(canal, texto)


func checa(ok: bool, oQue: String) -> void:
	verificacoes += 1
	print_rich(('  [color=green]ok[/color]  ' if ok else '  [color=red]FALHOU[/color]  ') + oQue)
	if not ok: falhas.append(oQue)
