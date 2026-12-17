extends Node

## Os monstros dos scripts na Praia do Porto (007): o evento de morte do
## Mob007, o monster/areaMonster/killMonster/mobCount, o message, a recompensa
## do db (os Pontos de Monstro, o mobsQuest.tsv e o Elixir da Sabedoria), a
## Verônica (que
## troca os pontos dos monstros), as cartolas do Miraj (o npcTalk) e a forma
## de monstro (monTransform), os servos (summon), os ovos de monstro, a fúria, a revanche e o cajado. Termina com "N verificação(ões) ok" ou as falhas, e
## sai sozinha. Ver docs/cenas-de-teste.md.
##   godot --headless --path . res://testes/testeMobs.tscn

const Q := Enums.Quest
## O transcript da conversa sem fala nenhuma (a caixa não abre).
const SO_O_FIM := ['[fim]']

var map: Map
var p1: PlayerServer
var p2: PlayerServer
var falhas := PackedStringArray()
var verificacoes := 0
## Os message de cada jogador e as falas sobre a cabeça do Miraj (npcTalk).
var mensagens: Dictionary[String, PackedStringArray] = {}
var falasMiraj := PackedStringArray()

func _ready() -> void:
	map = load('res://server-data/npcsTmwBr/007_PraiaPorto/praiaPorto.tscn').instantiate()
	map.name = '007'
	p1 = _jogador('p1', Vector2i(58, 77))
	p2 = _jogador('p2', Vector2i(58, 77))
	# o Larne, que mostra os ovos (só está na testePraiaPorto)
	var larne := ScriptNode.new()
	larne.name = 'larne'
	larne.npc = NPC_LarneSimples.new()
	larne.position = Vector2(Vector2i(59, 77) * Map.TILE_SIZE)
	map.add_child(larne)
	add_child(map)
	var mundo := WorldView.new()
	mundo.npcTalked.connect(_npcFalou)
	p1.world = mundo
	await get_tree().process_frame
	await _eventosDeMorte()
	await _elixir()
	await _veronica()
	await _cartolas()
	await _formaDeMonstro()
	await _servos()
	await _furia()
	await _revanche()
	await _cajado()
	await _copiasDoMapa()
	await _instancias()
	print()
	if falhas.is_empty():
		print_rich('[color=green]%d verificação(ões) ok[/color]' % verificacoes)
	else:
		print_rich('[color=red]%d falha(s):[/color]\n  %s' % [falhas.size(), '\n  '.join(falhas)])
	map.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if falhas else 0)

func _jogador(nome: String, cell: Vector2i) -> PlayerServer:
	var p := PlayerServer.new()
	p.name = nome
	p.playerName = nome
	p.cell = cell
	map.add_child(p)
	mensagens[nome] = PackedStringArray()
	p.messaged.connect(_avisou.bind(nome))
	return p

func _avisou(texto: String, nome: String) -> void:
	mensagens[nome].append(texto)

func _npcFalou(npcId: String, texto: String) -> void:
	if npcId == 'miraj': falasMiraj.append(texto)

func checa(ok: bool, oQue: String) -> void:
	verificacoes += 1
	print_rich(('  [color=green]ok[/color]  ' if ok else '  [color=red]FALHOU[/color]  ') + oQue)
	if not ok: falhas.append(oQue)

func _spawnDe(nome: String) -> Mob:
	for mob: Mob in map.mobs.values():
		if mob.spawn.name == nome and not mob.isDead(): return mob
	return null

func _vivosCom(metodo: StringName) -> int:
	var n := 0
	for mob: Mob in map.mobs.values():
		if not mob.isDead() and mob.event and mob.event[1] == metodo: n += 1
	return n

func _vivosDeSpawn() -> int:
	var n := 0
	for mob: Mob in map.mobs.values():
		if not mob.isDead() and not mob.spawn.temporary: n += 1
	return n

func _matar(mob: Mob) -> void:
	mob.takeDamage(p1, 999999)

func _abelhas(colmeia: String) -> Callable:
	return Callable(map.getNpc('Mob007'), &'_onAbelha').bind(colmeia)

# --- O Mob007 e os comandos ------------------------------------------------

func _eventosDeMorte() -> void:
	print('== Eventos de morte (Mob007) ==')
	var npc := map.getNpc('Mob007')
	checa(npc is NPC_Mobs007, 'Mob007 é o NPC_Mobs007')
	var comEvento := 0
	for mob: Mob in map.mobs.values():
		if mob.event and mob.event[0] == npc: comEvento += 1
	checa(comEvento == 8, 'só as 7 colmeias e o Verme guloso têm evento (%d)' % comEvento)

	# verme com a quest da praia em 7 e registrado no Igor: o mobsQuest.tsv
	p1.setQuest(Q.mpQuest, 1)
	p1.setQuest(Q.praia, 7)
	var verme := _spawnDe('Verme (10)')
	var pontos: int = db.pontosDeMonstro(verme.expFor(1.0))
	_matar(verme)
	await get_tree().process_frame
	checa(pontos == 1 and p1.getQuest(Q.mobPt) == 1, 'verme: 1 ponto de monstro, o mínimo (%d)' % p1.getQuest(Q.mobPt))
	checa(p1.getQuest(Q.contaMobs) == 1, 'verme: contaMobs 1 (%d)' % p1.getQuest(Q.contaMobs))
	checa(mensagens.p1 == PackedStringArray(['Verme: 1/15']), 'verme: aviso %s' % mensagens.p1)
	checa(verme.isDead() and is_instance_valid(verme) and verme.get_parent() == map, 'verme de spawn continua no mapa, morto')
	# o escorpião não conta no estado 7 da praia, só no 12
	_matar(_spawnDe('Escorpião (5)'))
	checa(p1.getQuest(Q.contaMobs) == 1, 'escorpião na praia 7: não conta')
	p1.setQuest(Q.praia, 12)
	p1.setQuest(Q.contaMobs, 0)
	_matar(_spawnDe('Escorpião (5)'))
	checa(p1.getQuest(Q.contaMobs) == 1, 'escorpião na praia 12: conta')
	# os pontos seguem a exp, até 100 (o Jack-O dá 16130)
	var jack: Mob = map.monster(p1.cell.x, p1.cell.y, 1022)[0]
	var antes := p1.getQuest(Q.mobPt)
	pontos = db.pontosDeMonstro(jack.expFor(1.0))
	# os drops sorteados dele ainda não estão no items.tsv (docs/planejamento.md)
	ErrosEsperados.inicio()
	_matar(jack)
	checa(ErrosEsperados.fimSo('não está na tabela de itens'), 'os drops que faltam no items.tsv avisam')
	checa(pontos == GameDb.PONTOS_MAX and p1.getQuest(Q.mobPt) - antes == pontos, 'Jack-O: %d pontos, o máximo' % (p1.getQuest(Q.mobPt) - antes))
	p1.setQuest(Q.mpQuest, 0)
	antes = p1.getQuest(Q.mobPt)
	_matar(_spawnDe('Escorpião (5)'))
	checa(p1.getQuest(Q.mobPt) == antes, 'sem o registro no Igor, sem pontos')
	p1.setQuest(Q.mpQuest, 1)
	await get_tree().process_frame

	# o Verme guloso dá o bilhete uma vez
	mensagens.p1.clear()
	_matar(_spawnDe('Verme (guloso)(1)'))
	await get_tree().process_frame
	checa(p1.countItem(Enums.Item.bilheteMagico) == 1, 'guloso: bilhete')
	checa('Consegui um Bilhete Mágico!' in mensagens.p1, 'guloso: aviso %s' % mensagens.p1)

	# a colmeia solta 5 abelhas; matar uma e a colmeia de novo repõe até 5
	var colmeia := _spawnDe('Colmeia 1')
	var c := colmeia.spawn.cell()
	_matar(colmeia)
	await get_tree().process_frame
	var abelhas1 := _abelhas('Colmeia 1')
	checa(map.mobCount(abelhas1) == 5, 'colmeia 1: 5 abelhas (%d)' % map.mobCount(abelhas1))
	var perto := true
	for mob: Mob in map.mobs.values():
		if mob.event == Mob.eventOf(abelhas1): perto = perto and Map.distance(mob.cell, c) <= 2
	checa(perto, 'as abelhas nascem a até 2 tiles da colmeia')
	_matar(_spawnDe('Colmeia 2'))
	await get_tree().process_frame
	checa(map.mobCount(_abelhas('Colmeia 2')) == 5 and map.mobCount(abelhas1) == 5, 'colmeia 2: as abelhas dela contam à parte')

	var abelha: Mob = null
	for mob: Mob in map.mobs.values():
		if mob.event == Mob.eventOf(abelhas1): abelha = mob
	p1.setQuest(Q.ursinho, 1)
	_matar(abelha)
	checa(map.mobCount(abelhas1) == 4, 'abelha morta não conta (%d)' % map.mobCount(abelhas1))
	checa(p1.getQuest(Q.ursinhoAbelhas) == 1, 'abelha: ursinhoAbelhas 1')
	await get_tree().process_frame
	checa(not is_instance_valid(abelha), 'abelha morta saiu do mapa')
	p1.runEvent(npc, &'_onColmeia', [colmeia])
	checa(map.mobCount(abelhas1) == 5, 'colmeia de novo repõe até 5 (%d)' % map.mobCount(abelhas1))
	# o aviso do ursinho é a cada 25: a 2ª abelha não avisa, a 25ª sim
	mensagens.p1.clear()
	for avisos: Array in [[1, []], [24, ['Abelha: 25/1125']]]:
		p1.setQuest(Q.ursinhoAbelhas, avisos[0])
		for mob: Mob in map.mobs.values():
			if mob.event == Mob.eventOf(abelhas1) and not mob.isDead():
				_matar(mob)
				break
		checa(mensagens.p1 == PackedStringArray(avisos[1]), 'abelha %d: avisos %s' % [avisos[0] + 1, mensagens.p1])
		mensagens.p1.clear()
	p1.runEvent(npc, &'_onColmeia', [colmeia])

	# killMonster com evento: as abelhas da colmeia 1 somem, as da 2 ficam
	var exp := p1.baseExp
	map.killMonster(abelhas1)
	checa(map.mobCount(abelhas1) == 0 and map.mobCount(_abelhas('Colmeia 2')) == 5, 'killMonster(abelhas da 1)')
	checa(p1.baseExp == exp, 'killMonster não dá exp')
	# com o evento de um spawn: as colmeias morrem e ficam no mapa
	var colmeiasVivas := _vivosCom(&'_onColmeia')
	map.killMonster(Callable(npc, &'_onColmeia'))
	checa(colmeiasVivas > 0 and _vivosCom(&'_onColmeia') == 0, 'killMonster(_onColmeia): %d colmeias' % colmeiasVivas)
	# sem evento: só os temporários
	var deSpawn := _vivosDeSpawn()
	map.monster(60, 60, 1323, 3)
	await get_tree().process_frame
	map.killMonster()
	await get_tree().process_frame
	checa(map.mobCount(_abelhas('Colmeia 2')) == 0, 'killMonster(): as abelhas da 2 somem')
	checa(_vivosDeSpawn() == deSpawn, 'killMonster(): os de spawn ficam')
	checa(_temporarios().is_empty(), 'killMonster(): nenhum temporário (%d)' % _temporarios().size())

	# monster com evento de outro NPC, e os erros
	var criados := map.monster(56, 70, 1322, 2, Callable(map.getNpc('miraj'), &'_deGraca'))
	checa(criados.size() == 2 and criados[0].cell == Vector2i(56, 70), 'monster(56, 70): 2 no tile')
	ErrosEsperados.inicio()
	checa(map.monster(56, 70, 1322, 1, _lambdaRecusado()).is_empty(), 'lambda é recusado')
	checa(map.monster(56, 70, 999, 1).is_empty(), 'classe inexistente é recusada')
	checa(ErrosEsperados.fim(['não um lambda', 'classe 999']), 'e os dois avisam')
	map.killMonster()
	await get_tree().process_frame

# --- O Elixir da Sabedoria (a recompensa do db) -----------------------------

func _elixir() -> void:
	print('== Elixir da Sabedoria ==')
	const ELIXIR := Enums.Item.elixirSabedoria
	const VAR := ITEM_ElixirSabedoria.EXP_VAR
	const GUARDA := ITEM_ElixirSabedoria.EXP_POR_ELIXIR
	var nivel := p1.baseLevel
	p1.baseLevel = 50 # longe do próximo nível, para a exp não perder os 10%
	p1.baseExp = 0
	p1.addItem(ELIXIR)
	mensagens.p1.clear()
	var sim := await p1.simulateItem(ELIXIR)
	checa(sim.ok and p1.countItem(ELIXIR) == 0, 'o elixir se usa e é gasto')
	checa(p1.getVar(VAR) == GUARDA, 'guarda %d de exp (%d)' % [GUARDA, p1.getVar(VAR)])
	checa(_narrou(sim, ' 1,000 '), 'narra ao usar: %s' % sim.transcript)
	# com exp guardada, pergunta antes: "não" guarda o item, "sim" soma
	p1.addItem(ELIXIR)
	sim = await p1.simulateItem(ELIXIR, [1])
	checa(sim.ok and p1.countItem(ELIXIR) == 1 and p1.getVar(VAR) == GUARDA, 'recusar outro elixir não gasta')
	sim = await p1.simulateItem(ELIXIR, [0])
	checa(sim.ok and p1.countItem(ELIXIR) == 0 and p1.getVar(VAR) == 2 * GUARDA
		and _narrou(sim, ' 2,000 '), 'outro elixir soma: %d' % p1.getVar(VAR))
	p1.addItem(ELIXIR)
	p1.lang = 'pt_BR'
	sim = await p1.simulateItem(ELIXIR, [0])
	checa(_narrou(sim, 'guarda 2.000 de exp') and _narrou(sim, ' 3.000 pontos'), 'em português, com o ponto de milhar: %s' % sim.transcript)
	p1.lang = ''
	p1.setVar(VAR, GUARDA)
	checa(mensagens.p1.is_empty(), 'usar não manda message: %s' % mensagens.p1)

	var ganho := await _matarUmVerme()
	checa(p1.baseExp == 2 * ganho and p1.getVar(VAR) == GUARDA - ganho,
		'com o elixir, a exp dobra: %d de %d, sobram %d' % [p1.baseExp, ganho, p1.getVar(VAR)])
	p1.setVar(VAR, 1)
	var antes := p1.baseExp
	ganho = await _matarUmVerme()
	checa(p1.baseExp - antes == ganho + 1 and p1.getVar(VAR) == 0, 'o resto do elixir soma só 1')
	checa(mensagens.p1.size() == 1, 'avisa que acabou: %s' % mensagens.p1)
	antes = p1.baseExp
	ganho = await _matarUmVerme()
	checa(p1.baseExp - antes == ganho and mensagens.p1.size() == 1, 'sem o elixir, só a exp do monstro')
	p1.baseLevel = nivel
	p1.baseExp = 0

## Mata um verme temporário (sem evento) no tile do p1 e devolve a exp dele
## (sozinho, o p1 fica com a parte inteira).
func _matarUmVerme() -> int:
	var mob: Mob = map.monster(p1.cell.x, p1.cell.y, 1002)[0]
	var ganho := mob.expFor(1.0)
	_matar(mob)
	await get_tree().process_frame
	return ganho

func _lambdaRecusado() -> Callable:
	return func(_m: Mob) -> void: pass

func _temporarios() -> Array[Mob]:
	var out: Array[Mob] = []
	for mob: Mob in map.mobs.values():
		if mob.spawn.temporary: out.append(mob)
	return out

# --- As cartolas do Miraj ---------------------------------------------------

## Um prêmio é uma narração; mais de um, uma página com os iguais somados.
func _veronica() -> void:
	print('\nVerônica')
	var antes := p1.cell
	p1.cell = Vector2i(84, 54) # ao lado dela
	p1.setQuest(Q.mpQuest, 1)
	p1.setQuest(Q.tvis, 1)
	p1.setQuest(Q.mobPt, 60)
	p1.items.clear()
	var sim := await p1.simulate('veronica', [0])
	checa(sim.ok and not _pagina(sim) and Array(sim.transcript).any(func(t: String) -> bool:
		return t.begins_with('[narração] Você ganhou 1 ')), 'um prêmio: só a narração')
	p1.items.clear()
	sim = await p1.simulate('veronica', [8])
	var pagina := _pagina(sim)
	var total := 0
	for item in p1.items:
		total += p1.items[item]
		if not pagina.contains('](item:%d) ' % item) or not pagina.contains(' | %d |' % p1.items[item]): total = -999
	checa(sim.ok and total == 9, 'nove prêmios: a página tem todos (%d)' % total)
	checa(pagina.count('](item:') == p1.items.size(), 'uma linha por tipo de item')
	checa(p1.getQuest(Q.mobPt) == 5 and pagina.contains('Restam **5** Pontos'), 'e os pontos que restam')
	# "Todos": 1 + 2 + ... + 13 = 91 dos 100 pontos
	p1.setQuest(Q.tvis, 1)
	p1.setQuest(Q.mobPt, 100)
	p1.items.clear()
	sim = await p1.simulate('veronica', [10])
	total = 0
	for item in p1.items: total += p1.items[item]
	checa(sim.ok and total == 13 and p1.getQuest(Q.mobPt) == 9 and p1.getQuest(Q.tvis) == 14,
		'todos os prêmios: 13 por 91 pontos (%d)' % total)
	# a recusa vem depois do "Todos"
	p1.setQuest(Q.mobPt, 1000)
	p1.items.clear()
	sim = await p1.simulate('veronica', [11])
	checa(sim.ok and p1.items.is_empty() and p1.getQuest(Q.mobPt) == 1000, 'a recusa não troca nada')
	p1.cell = antes

## Se alguma narração do [param sim] contém [param texto].
func _narrou(sim: SimulatedChannel, texto: String) -> bool:
	for t in sim.transcript:
		if t.begins_with('[narração] ') and t.contains(texto): return true
	return false

func _pagina(sim: SimulatedChannel) -> String:
	for t in sim.transcript:
		if t.begins_with('[page] '): return t
	return ''

func _bichosDa(cartola: String) -> Array[Mob]:
	var e := Mob.eventOf(Callable(map.getNpc(cartola), &'_onSolto'))
	var out: Array[Mob] = []
	for mob: Mob in map.mobs.values():
		if not mob.isDead() and mob.event == e: out.append(mob)
	return out

func _cartolas() -> void:
	print('== Cartolas do Miraj ==')
	# sem jogo: o Miraj reclama sobre a cabeça, sem abrir a caixa
	var sim := await p1.simulate('cartola1')
	checa(sim.ok and Array(sim.transcript) == SO_O_FIM, 'cartola sem jogo: sem caixa %s' % sim.transcript)
	checa(falasMiraj.size() == 1 and falasMiraj[0].begins_with('Ei! Não mexa'), 'cartola sem jogo: o Miraj fala %s' % falasMiraj)

	# p1 acha o coelho na 2; p2 tira a 1 (o coelho dele está na 3) e, com um
	# jogo novo (o coelho dele agora é a 1), só a tira de novo depois da fumaça
	falasMiraj.clear()
	p1.temp['CARTOLA'] = 2
	p2.temp['CARTOLA'] = 3
	sim = await p1.simulate('cartola2')
	checa(sim.ok and Array(sim.transcript) == SO_O_FIM, 'tirar a cartola: sem caixa %s' % sim.transcript)
	checa(p1.currentNpc == null, 'tirar a cartola: o jogador fica livre na hora')
	checa(falasMiraj == PackedStringArray(['Abracadabra... simsalabim... coelho apareça para mim!']), 'as palavras mágicas %s' % falasMiraj)
	checa(p1.temp.get('CARTOLA_premio', false) and p1.temp.get('CARTOLA', -1) == 0, 'p1 achou o coelho (prêmio marcado)')
	await p2.simulate('cartola1')
	p2.temp['CARTOLA'] = 1
	checa(not map.isNpcEnabled('cartola1') and map.isNpcEnabled('cartola1Puft'), 'a fumaça fica no lugar da cartola 1')
	checa(map.isNpcEnabled('cartola3') and not map.isNpcEnabled('cartola3Puft'), 'e a 3 continua na mesa')
	checa(_bichosDa('cartola2').is_empty(), 'nada pula antes do tempo')
	await get_tree().create_timer(NPC_Cartola.ESPERA_MS / 1000.0 + 0.2).timeout

	var bichos2 := _bichosDa('cartola2')
	checa(bichos2.size() == 1 and bichos2[0].spawn.mobClass == NPC_Cartola.COELHO and bichos2[0].cell == Vector2i(58, 78), 'da cartola 2 pula um coelho no tile dela')
	var bichos1 := _bichosDa('cartola1')
	checa(bichos1.size() == 1 and bichos1[0].spawn.mobClass == NPC_Cartola.RATO, 'da cartola 1 pula um rato (%d)' % bichos1.size())
	checa('Parabéns, p1! Venha falar comigo para receber o grande prêmio. \\o/' in falasMiraj, 'o Miraj dá os parabéns ao p1')
	checa('Que pena, p2! Era só um rato. O coelho estava na cartola Nº 3.' in falasMiraj, 'o Miraj avisa o p2 do rato')

	await get_tree().create_timer((NPC_Cartola.FUMACA_MS - NPC_Cartola.ESPERA_MS) / 1000.0).timeout
	checa(map.isNpcEnabled('cartola1') and not map.isNpcEnabled('cartola1Puft'), 'a fumaça some e a cartola volta')
	await p2.simulate('cartola1')
	await get_tree().create_timer(NPC_Cartola.ESPERA_MS / 1000.0 + 0.2).timeout
	bichos1 = _bichosDa('cartola1')
	checa(bichos1.size() == 1 and bichos1[0].spawn.mobClass == NPC_Cartola.COELHO, 'cartola 1 tirada 2 vezes: o rato sumiu e ficou o coelho (%d)' % bichos1.size())

	# o bicho é para a batalha: morre e sai do mapa
	var coelho := bichos2[0]
	_matar(coelho)
	await get_tree().process_frame
	checa(not is_instance_valid(coelho) and _bichosDa('cartola2').is_empty(), 'o coelho morto sai do mapa')

	# já achou: a cartola só lembra do prêmio; o Miraj entrega
	falasMiraj.clear()
	await p1.simulate('cartola3')
	checa(falasMiraj.size() == 1 and falasMiraj[0].begins_with('p1, você já achou'), 'cartola depois do coelho: %s' % falasMiraj)
	sim = await p1.simulate('miraj')
	checa(sim.ok and p1.countItem(NPC_Miraj.PREMIO) == 1, 'o Miraj entrega o prêmio')
	checa("'p1' achou o coelho da cartola!" in falasMiraj, 'o Miraj anuncia o vencedor')
	map.killMonster()

# --- A forma de monstro (monTransform) ----------------------------------------

const LIMO := 1008
const ESCORPIAO := 1009

func _formaDeMonstro() -> void:
	print('\n== Forma de monstro (monTransform) ==')
	var formas: Array[int] = []
	var anotar := func(mobClass: int) -> void: formas.append(mobClass)
	p1.transformChanged.connect(anotar)
	for p: PlayerServer in [p1, p2]:
		if p.isDead(): p.respawn()
		p.endInvincible()
		p.percentHeal(100)

	checa(p1.monTransform(LIMO, 60000, 30) and p1.transformMob == LIMO and formas == [LIMO], 'p1 na forma do limo (%s)' % [formas])
	p2.monTransform(LIMO, 60000)
	var limo: Mob = map.monster(p1.cell.x, p1.cell.y, LIMO)[0]
	limo._search()
	checa(limo.target == null, 'o limo não procura quem tem a forma dele')
	var escorpiao: Mob = map.monster(p1.cell.x, p1.cell.y, ESCORPIAO)[0]
	escorpiao._search()
	checa(escorpiao.target != null, 'o escorpião procura')
	_matar(limo)
	_matar(escorpiao)
	checa(p2.monTransformEnd() and p2.transformMob == 0 and not p2.monTransformEnd(), 'monTransformEnd volta à forma (e sem forma devolve false)')

	p1.takeDamage(20)
	checa(p1.transformMob == LIMO and p1.transformHpLeft == 10, 'perdeu 20 de 30: continua (%d)' % p1.transformHpLeft)
	p1.takeDamage(15)
	checa(p1.transformMob == 0 and formas == [LIMO, 0], 'perdeu mais 15: a forma acaba (%s)' % [formas])

	p1.monTransform(LIMO, 60000)
	p1.monTransform(ESCORPIAO, 60000)
	checa(p1.transformMob == ESCORPIAO, 'outra forma troca a atual')
	p1.takeDamage(p1.hp - 1)
	checa(p1.transformMob == ESCORPIAO, 'sem limite de vida: o dano não acaba com ela')

	p1.monTransform(LIMO, 50)
	await get_tree().create_timer(0.2).timeout
	checa(p1.transformMob == 0, 'o tempo acaba com ela')

	p1.monTransform(LIMO, 60000)
	p1.takeDamage(p1.hp)
	checa(p1.isDead() and p1.transformMob == 0, 'a morte acaba com ela')
	checa(not p1.monTransform(LIMO, 60000), 'o morto não toma forma')
	p1.respawn()
	p1.percentHeal(100)
	p1.transformChanged.disconnect(anotar)

# --- Os servos (summon) -------------------------------------------------------

const ESQUELETO := 1302
const VERME := 1002

func _servos() -> void:
	print('\n== Servos (summon) ==')
	for p: PlayerServer in [p1, p2]:
		if p.isDead(): p.respawn()
		p.endInvincible()
		p.percentHeal(100)
		p.stopAttack()
	var c := p1.cell
	var servos := map.summon(p1, ESQUELETO, 60000, 2)
	var perto := servos.size() == 2
	for s in servos: perto = perto and s.master == p1 and Map.distance(s.cell, c) <= Map.SUMMON_RADIUS
	checa(perto, 'summon: 2 esqueletos do p1, a até %d tiles dele' % Map.SUMMON_RADIUS)
	var s := servos[0]
	checa(s.info().master == 'p1' and _infoDe(s.id).master == 'p1', 'o cliente sabe do dono (info e mobList)')
	checa(not p2.attack(s.id) and not p1.attack(s.id), 'jogador não ataca servo')
	ErrosEsperados.inicio()
	checa(map.summon(null, ESQUELETO).is_empty(), 'summon sem dono no mapa é recusado')
	checa(ErrosEsperados.fim(['o dono precisa estar neste mapa']), 'e avisa')
	map.killMonster()
	await get_tree().process_frame
	checa(is_instance_valid(s) and not s.isDead(), 'killMonster() não leva os servos')

	# o alvo: o do dono; senão, quem ataca o dono
	var verme: Mob = map.monster(c.x, c.y, VERME)[0]
	var outro: Mob = map.monster(c.x, c.y, VERME)[0]
	outro.target = p1
	p1.attack(verme.id)
	s._assist()
	checa(s.target == verme, 'o servo ataca o alvo do dono')
	p1.stopAttack()
	servos[1]._assist()
	checa(servos[1].target == outro, 'sem o do dono, o que ataca o dono')
	s._assist()
	checa(s.target == verme, 'e não larga o que já tinha')
	servos[1].target = s
	checa(not servos[1]._canTarget(s), 'servo não ataca servo')

	# o golpe conta para o dono, e o monstro revida no dono
	var bichado: Mob = map.monster(c.x, c.y, VERME)[0]
	bichado.attackedBy = null
	s._hitMob(bichado)
	checa(bichado.attackedBy == p1 and bichado.status.damageLog.has(p1.get_instance_id()), 'o golpe do servo é do dono: revide e exp')
	verme.remove()
	bichado.remove()

	# de verdade: os servos matam quem ataca o p1, e a exp é dele
	var golpes := [0]
	var contar := func(_m: int, _t: int, _d: int, _h: Battle.Hit, _ms: int) -> void: golpes[0] += 1
	map.mobHitMob.connect(contar)
	var exp := p1.baseExp
	for i in 100:
		await get_tree().create_timer(0.1).timeout
		if not is_instance_valid(outro): break
	map.mobHitMob.disconnect(contar)
	checa(not is_instance_valid(outro) and golpes[0] > 0, 'os servos mataram o verme (%d golpes)' % golpes[0])
	checa(p1.baseExp > exp, 'a exp foi do p1 (%d)' % (p1.baseExp - exp))

	# longe do dono, reaparece ao lado dele
	s.target = null
	s.cell = c + Vector2i(Mob.TELEPORT_RANGE, 0)
	s._followMaster(Time.get_ticks_msec())
	checa(Map.distance(s.cell, p1.cell) <= Mob.FOLLOW_RANGE, 'longe do dono, reaparece ao lado dele')

	# o tempo e a morte do dono acabam com eles
	var curto: Mob = map.summon(p1, ESQUELETO, 50)[0]
	var doP2: Mob = map.summon(p2, ESQUELETO)[0]
	p2.takeDamage(p2.hp)
	await get_tree().create_timer(0.3).timeout
	checa(not is_instance_valid(curto), 'o tempo acaba com o servo')
	checa(not is_instance_valid(doP2), 'a morte do dono acaba com o servo')
	p2.respawn()

	# o servo que bateu e já sumiu não quebra a exp de quem fica
	var some: Mob = map.summon(p1, ESQUELETO)[0]
	var ferido: Mob = map.monster(c.x, c.y, VERME)[0]
	ferido.takeDamage(p1, 1, some)
	ferido.takeDamage(p1, 1, s)
	some.remove()
	await get_tree().process_frame
	exp = p1.baseExp
	var premiados: Array[Mob] = []
	Mob.setupServantReward(func(servo: Mob, _m: Mob, _s: float) -> void: premiados.append(servo))
	ferido.takeDamage(p1, ferido.status.hp, s)
	Mob.setupServantReward(db._recompensaServo)
	checa(p1.baseExp > exp and premiados == [s], 'o servo que bateu e sumiu não tira a exp dos outros')

	# o spawn do effect das magias
	var antes := _servosDe(p1)
	Spell.Effect.new(p1, 2, null).spawn(ESQUELETO, 2, 30000)
	checa(_servosDe(p1) == antes + 2, 'o spawn do effect: 2 servos do lançador')

	# o summon do useScript
	antes = _servosDe(p1)
	ItemUse.Commands.new(p1, 0).summon(ESQUELETO, 30000)
	checa(_servosDe(p1) == antes + 1, 'o summon do useScript: 1 servo do jogador')
	for mob in map.servantsOf(p1): mob.remove()
	await get_tree().process_frame
	await _ovos()

# --- Os ovos de monstro (ITEM_OvoMonstro) ------------------------------------

const ABELHA := 1049

func _ovos() -> void:
	print('\n== Ovos de monstro ==')
	const OVO := Enums.Item.ovoAbelha
	const VINCULUM := Enums.Skill.vinculum
	p1.addItem(OVO, 1)
	p1.setSkill(VINCULUM, 0)
	mensagens['p1'].clear()
	await p1.useItem(OVO)
	checa(map.servantsOf(p1).is_empty() and mensagens['p1'].size() == 1, 'sem o Vinculum, o ovo não chama e avisa')

	p1.setSkill(VINCULUM, 1)
	await p1.useItem(OVO)
	var abelha := _companheiro(ABELHA)
	checa(abelha and abelha.endsAt == 0 and p1.countItem(OVO) == 1, 'o ovo chama a abelha, sem tempo, e não se gasta')
	checa(abelha and abelha.status.speed == PlayerServer.WALK_STEP and _infoDe(abelha.id).speed == PlayerServer.WALK_STEP,
		'a abelha anda no passo do dono')
	if abelha:
		abelha._thinkServant(Time.get_ticks_msec() + 1000 * 60 * 60 * 24)
		checa(is_instance_valid(abelha) and not abelha.isDead(), 'a abelha não some com o tempo')
	await p1.useItem(OVO)
	checa(not _companheiro(ABELHA), 'o mesmo ovo de novo guarda a abelha')

	# Vinculum 1: um companheiro; o ovo de outro troca
	var verme: Mob = map.summon(p1, VERME, Map.FOREVER)[0]
	var temporario: Mob = map.summon(p1, ESQUELETO, 60000)[0]
	await p1.useItem(OVO)
	checa(verme.isDead() and _companheiro(ABELHA) and not temporario.isDead(), 'no Vinculum 1, o ovo troca o companheiro (o servo com tempo não conta)')
	checa(temporario.status.speed == Registry.getMob(ESQUELETO).speed, 'o servo com tempo mantém o passo dele')

	# Vinculum 2: dois
	p1.setSkill(VINCULUM, 2)
	await p1.useItem(OVO)
	map.summon(p1, VERME, Map.FOREVER)
	await p1.useItem(OVO)
	checa(_companheiro(ABELHA) and _companheiro(VERME), 'no Vinculum 2, a abelha e o verme juntos')

	# o warp leva os servos, com o tempo que faltava
	var outro := Map.new()
	outro.name = 'outro'
	add_child(outro)
	var antes := map.servantsOf(p1).size()
	p1.warp('outro', 10, 10)
	await get_tree().process_frame
	var la := outro.servantsOf(p1)
	var tempos := la.map(func(m: Mob) -> int: return m.endsAt)
	checa(la.size() == antes and map.servantsOf(p1).is_empty() and tempos.count(0) == 2,
		'o warp leva os %d servos (os companheiros, sem tempo)' % antes)
	p1.warp('007', 58, 77)
	await get_tree().process_frame
	checa(map.servantsOf(p1).size() == antes, 'e os traz de volta')
	checa(_companheiro(ABELHA) and _companheiro(ABELHA).status.speed == PlayerServer.WALK_STEP, 'no passo do dono, depois do warp')
	outro.queue_free()
	for mob in map.servantsOf(p1): mob.remove()
	p1.delItem(OVO, 1)
	p1.setSkill(VINCULUM, 0)
	await get_tree().process_frame

	# a exp do companheiro, por espécie
	var tabela := PlayerServer.expTable
	var varExp := ITEM_OvoMonstro.varExp(ABELHA)
	checa(Registry.varDef(varExp) != null and p1.getVar(varExp) == 0, 'cada ovo tem a variável da exp (%s)' % varExp)
	var ovosOk := true
	var ovos := {Enums.Item.ovoAbelha: ABELHA, Enums.Item.ovoEscorpiao: 1003, Enums.Item.ovoMorcego: 1017}
	for o: int in ovos:
		var classe: int = ovos[o]
		ovosOk = ovosOk and ItemUse.scriptOf(o) is ITEM_OvoMonstro and ITEM_OvoMonstro.classeDo(o) == classe \
			and ITEM_OvoMonstro.ovoDa(classe) == o and Registry.varDef(ITEM_OvoMonstro.varExp(classe)) != null
	checa(ovosOk and ITEM_OvoMonstro.classeDo(Enums.Item.croconut) == -1 and ITEM_OvoMonstro.ovoDa(VERME) == -1,
		'os ovos do mobsDruida.tsv chamam o monstro deles e têm a exp')
	_tabelaDruida()
	checa(ITEM_OvoMonstro.nivel(ABELHA, 0) == 5 and ITEM_OvoMonstro.nivel(ABELHA, tabela[4] - 1) == 5
		and ITEM_OvoMonstro.nivel(ABELHA, tabela[4]) == 6 and ITEM_OvoMonstro.nivel(ABELHA, tabela[4] + tabela[5]) == 7,
		'o nível começa no da abelha (5) e sobe pela tabela do jogador')
	checa(ITEM_OvoMonstro.nivel(ABELHA, 1 << 40) == 35 and ITEM_OvoMonstro.nivel(ABELHA, ITEM_OvoMonstro.expMax(ABELHA)) == 35
		and ITEM_OvoMonstro.nivel(ABELHA, ITEM_OvoMonstro.expMax(ABELHA) - 1) == 34, 'até 30 níveis acima (35), no expMax')

	# o status pelo nível: em linha reta do da classe até o do mobsDruida.tsv
	p1.addItem(OVO, 1)
	checa(p1.itemFields.get(OVO) == {'companionLevel': 5, 'companionProgress': 0, 'companionMaxLevel': 35},
		'o ovo que chega traz os números da dica: %s' % p1.itemFields.get(OVO))
	p1.setSkill(VINCULUM, 1)
	await p1.useItem(OVO)
	var abelha5 := _companheiro(ABELHA)
	checa(abelha5 and abelha5.status.level == 5 and abelha5.status.maxHp == 50 and abelha5.status.hp == 50
		and abelha5.status.atk2 == 10, 'no nível 5, o status da abelha')
	abelha5.remove()
	p1.setVar(varExp, tabela[4] + tabela[5])
	await p1.useItem(OVO)
	abelha = _companheiro(ABELHA)
	checa(abelha and abelha.status.level == 7 and abelha.status.maxHp == 55 and abelha.status.hp == 55
		and abelha.status.atk1 == 6 and abelha.status.atk2 == 12 and abelha.status.dexterity == 7 and abelha.status.hit == 14,
		'no nível 7: vida 55, ataque 6-12, destreza 7 (acerto 14)')

	# a exp: a parte do dano dela (o dono ganha a dele também); e sobe com ela fora
	var expAntes := tabela[4] + tabela[5] + tabela[6] - 1
	p1.setVar(varExp, expAntes)
	var presa: Mob = map.monster(p1.cell.x, p1.cell.y, VERME)[0]
	var e := presa.expFor(1.0)
	mensagens['p1'].clear()
	presa.takeDamage(p1, 999999, abelha)
	await get_tree().process_frame
	# a do dono, 10%, é 0 no verme
	@warning_ignore("integer_division")
	checa(e < 10 and p1.getVar(varExp) == expAntes + e, 'a abelha ganha a parte dela no dano (%d)' % e)
	checa(abelha.status.level == 8 and abelha.status.maxHp == 57 and abelha.status.hp == 57,
		'ela sobe para o nível 8 e cresce ali mesmo')
	checa(Array(mensagens['p1']).any(func(m: String) -> bool: return 'Abelha' in m and '8' in m), 'e o dono é avisado')
	var xp: int = p1.getVar(varExp)
	checa(p1.itemFields.get(OVO, {}).get('companionLevel') == 8
		and p1.itemFields[OVO].get('companionProgress') == ITEM_OvoMonstro.progresso(ABELHA, xp),
		'e a dica do ovo também: %s' % p1.itemFields.get(OVO))

	# o golpe do dono dá 10% da exp dele
	expAntes = p1.getVar(varExp)
	presa = map.monster(p1.cell.x, p1.cell.y, ESQUELETO)[0]
	e = presa.expFor(1.0)
	_matar(presa)
	await get_tree().process_frame
	@warning_ignore("integer_division")
	checa(e >= 10 and p1.getVar(varExp) == expAntes + e * ITEM_OvoMonstro.EXP_DO_DONO / 100,
		'o golpe do dono dá 10%% da exp dele (%d) à abelha' % e)

	# no máximo, a exp para
	p1.setVar(varExp, ITEM_OvoMonstro.expMax(ABELHA) - 1)
	presa = map.monster(p1.cell.x, p1.cell.y, VERME)[0]
	presa.takeDamage(p1, 999999, abelha)
	await get_tree().process_frame
	checa(p1.getVar(varExp) == ITEM_OvoMonstro.expMax(ABELHA) and abelha.status.level == 35
		and abelha.status.maxHp == 125 and abelha.status.atk1 == 20 and abelha.status.atk2 == 40 and abelha.status.dexterity == 35
		and abelha.status.hit == 70 and abelha.status.def == 0, 'no nível 35 (os da tabela, e a defesa vazia não muda), a exp para')
	checa(p1.itemFields.get(OVO) == {'companionLevel': 35, 'companionMaxLevel': 35}, 'no máximo, a dica não tem o próximo nível')
	await _larne()
	for m in map.servantsOf(p1): m.remove()
	p1.setVar(varExp, 0)
	var avisos := []
	var anotar := func(item: int, fields: Dictionary) -> void: avisos.append([item, fields])
	p1.itemFieldsChanged.connect(anotar)
	p1.delItem(OVO, 1)
	p1.itemFieldsChanged.disconnect(anotar)
	checa(not p1.itemFields.has(OVO) and avisos == [[OVO, {}]], 'o ovo que sai leva os números e avisa: %s' % [avisos])
	p1.setSkill(VINCULUM, 0)
	ITEM_OvoMonstro.setup(TsvTable.rowsOf('res://server-data/db/mobsDruida.tsv'))
	await get_tree().process_frame

## A leitura do mobsDruida.tsv, numa tabela de mentira (depois, a da
## _tabelaComAbelhaFixa): a vazia não evolui, e as linhas com erro ficam de fora.
func _tabelaDruida() -> void:
	var erros: Array[String] = []
	ManaLog.handler = func(msg: String, _isWarning: bool) -> void: erros.append(msg)
	var linha := func(mob: String, ovo: String, niveis := '', vida := '', ataque := '') -> Dictionary:
		return {'mob': mob, 'ovo': ovo, 'niveis': niveis, 'vidaMax': vida, 'ataqueMax': ataque, 'defesaMax': '', 'dexMax': ''}
	ITEM_OvoMonstro.setup([
		linha.call('1049', 'ovoAbelha', '10', '', '30'),
		linha.call('1003', 'ovoEscorpiao'),
		linha.call('1049', 'ovoMorcego'),
		linha.call('1017', 'ovoAbelha'),
		linha.call('9999', 'ovoMorcego'),
		linha.call('1017', 'naoExiste'),
		linha.call('1017', 'ovoMorcego', '', 'x'),
	])
	ManaLog.handler = Callable()
	var ovos := ITEM_OvoMonstro.ovos()
	checa(ovos.size() == 2 and Enums.Item.ovoEscorpiao in ovos and Enums.Item.ovoAbelha in ovos and erros.size() == 5
		and ['monstro repetido', 'ovo repetido', 'monstro desconhecido', 'ovo desconhecido', 'vidaMax não é um número'].all(
			func(e: String) -> bool: return erros.any(func(m: String) -> bool: return e in m)),
		'mobsDruida.tsv: as linhas com erro ficam de fora (%d erros)' % erros.size())
	checa(ITEM_OvoMonstro.nivelMax(ABELHA) == 15 and ITEM_OvoMonstro.atributo(ABELHA, 15, MobStatus.Stat.MAX_HP) == 50
		and ITEM_OvoMonstro.atributo(ABELHA, 10, MobStatus.Stat.ATK2) == 20 and ITEM_OvoMonstro.atributo(ABELHA, 99, MobStatus.Stat.ATK2) == 30
		and ITEM_OvoMonstro.atributo(ABELHA, 15, MobStatus.Stat.ATK1) == 15,
		'a coluna vazia não evolui; a outra vai em linha reta até o nivelMax, e o atk1 na proporção')
	checa(ITEM_OvoMonstro.nivelMax(1003) == 10 and ITEM_OvoMonstro.nivel(1003, 1 << 40) == 10
		and ITEM_OvoMonstro.atributo(1003, 10, MobStatus.Stat.ATK2) == 15, 'sem niveis, o companheiro não sobe')
	_tabelaComAbelhaFixa()

## A tabela verdadeira com a abelha em números fixos (a defesa vazia, que não
## evolui), para o balanceamento do mobsDruida.tsv não mudar o teste. A
## verdadeira volta no fim dos ovos.
func _tabelaComAbelhaFixa() -> void:
	var linhas := TsvTable.rowsOf('res://server-data/db/mobsDruida.tsv')
	for linha in linhas:
		if linha.mob == str(ABELHA):
			linha.merge({'niveis': '30', 'vidaMax': '125', 'ataqueMax': '40', 'defesaMax': '', 'dexMax': '35'}, true)
	ITEM_OvoMonstro.setup(linhas)

## O Larne mostra os ovos numa página (a abelha 35, que está fora, e o
## morcego guardado, no meio de um nível) e os chama e guarda por ela.
func _larne() -> void:
	const MORCEGO := Enums.Item.ovoMorcego
	const ABELHA_OVO := Enums.Item.ovoAbelha
	var classe := ITEM_OvoMonstro.classeDo(MORCEGO)
	var lv0 := Registry.getMob(classe).level
	var varExp := ITEM_OvoMonstro.varExp(classe)
	@warning_ignore("integer_division")
	var xp: int = PlayerServer.expTable[lv0 - 1] / 4
	p1.addItem(Enums.Item.grimoriumVerde)
	p1.addItem(MORCEGO, 2)
	p1.setVar(varExp, xp)

	# cada espécie tem um só, mesmo com dois ovos
	await p1.useItem(MORCEGO)
	await p1.useItem(MORCEGO)
	checa(not _companheiro(classe) and not _companheiro(ABELHA), 'com dois ovos, o segundo uso guarda o mesmo morcego')
	await p1.useItem(ABELHA_OVO)

	var sim := await p1.simulate('larne', [0])
	var pagina := _pagina(sim)
	checa(sim.ok and pagina.contains('35 \\/ 35') and pagina.contains('| 125 |') and pagina.contains('20–40')
		and pagina.contains('| max |') and pagina.contains('](op:guardar_%d)' % ABELHA_OVO), 'o Larne mostra a abelha 35, que está fora')
	var pct := ITEM_OvoMonstro.progresso(classe, xp)
	checa(pct > 0 and pct < 100 and pagina.contains('%d \\/ %d' % [lv0, ITEM_OvoMonstro.nivelMax(classe)])
		and pagina.contains('| %d\\%% |' % pct) and pagina.contains('](op:chamar_%d)' % MORCEGO), 'e o morcego, em %d%% do nível e guardado' % pct)
	checa(ITEM_OvoMonstro.progresso(classe, 0) == 0 and ITEM_OvoMonstro.progresso(classe, 1 << 40) == 100, 'o progresso: 0% no começo, 100% no máximo')

	# Chamar o morcego troca a abelha (Vinculum 1), e a página volta com o Guardar
	sim = await p1.simulate('larne', [0, 'op:chamar_%d' % MORCEGO, 'op:guardar_%d' % MORCEGO, 'op:chamar_%d' % ABELHA_OVO])
	var paginas := Array(sim.transcript).filter(func(t: String) -> bool: return t.begins_with('[page]'))
	checa(sim.ok and paginas.size() == 4 and paginas[1].contains('](op:guardar_%d)' % MORCEGO)
		and paginas[1].contains('](op:chamar_%d)' % ABELHA_OVO), 'Chamar o morcego troca a abelha')
	checa(paginas.size() == 4 and paginas[2].contains('](op:chamar_%d)' % MORCEGO) and not paginas[2].contains('op:guardar_'),
		'Guardar o morcego')
	checa(_companheiro(ABELHA) and not _companheiro(classe), 'e Chamar a abelha de novo')

	# sem o Vinculum, sem links
	p1.setSkill(Enums.Skill.vinculum, 0)
	sim = await p1.simulate('larne', [0])
	checa(sim.ok and not _pagina(sim).contains('](op:') and _pagina(sim).contains('Without Vinculum'), 'sem o Vinculum, a página não chama')
	p1.setSkill(Enums.Skill.vinculum, 1)

	p1.delItem(MORCEGO, 2)
	p1.setVar(varExp, 0)
	var tinha := p1.countItem(ABELHA_OVO)
	p1.delItem(ABELHA_OVO, tinha)
	sim = await p1.simulate('larne', [0])
	checa(sim.ok and not _pagina(sim), 'sem ovos, o Larne não abre a página')
	p1.addItem(ABELHA_OVO, tinha)
	p1.delItem(Enums.Item.grimoriumVerde)
	p1.setSkill(Enums.Skill.druida, 0)

## O companheiro (servo sem tempo) do p1 da classe [param classe], ou null.
# --- O monstro em fúria -------------------------------------------------------

const TUFO := 1020
const COLMEIA := 1337

func _furia() -> void:
	print('\n== O monstro em fúria ==')
	for p: PlayerServer in [p1, p2]:
		if p.isDead(): p.respawn()
		p.endInvincible()
		p.percentHeal(100)
		p.stopAttack()
	for m in map.servantsOf(p1): m.remove()
	map.killMonster()
	await get_tree().process_frame

	# sem as mutações, que podem baixar a vida e o ataque
	var classe := Registry.getMob(TUFO)
	var mutacoes := classe.mutationCount
	classe.mutationCount = 0
	var bravo := map.furious(p1, TUFO)
	checa(bravo != null and bravo.furious and bravo.target == p1 and Map.distance(bravo.cell, p1.cell) in [5, 6, 7], 'nasce perto do p1, atrás dele')
	var info := _infoDe(bravo.id)
	checa(info.furious and info.aggressive and info.mobClass == TUFO, 'o cliente sabe, e a classe é a mesma')
	var st := bravo.status
	checa(st.maxHp == classe.hp * GameDb.FURIA_VIDA and st.hp == st.maxHp and st.atk2 == roundi(classe.atk2 * GameDb.FURIA_ATAQUE)
		and st.dexterity == classe.dexterity + GameDb.FURIA_DESTREZA and st.hit == st.dexterity + st.level,
		'mais vida (%d), ataque (%d) e destreza (%d)' % [st.maxHp, st.atk2, st.dexterity])
	checa(st.speed <= GameDb.FURIA_PASSO, 'e mais rápido (%d ms por tile)' % st.speed)
	checa(map.furious(p1, TUFO) == null, 'um por jogador')
	ErrosEsperados.inicio()
	checa(map.furious(p1, COLMEIA) == null and map.furious(null, TUFO) == null, 'quem não anda não fica em fúria, e sem alvo também não')
	checa(ErrosEsperados.fim(['não anda ou não ataca', 'o alvo precisa estar neste mapa']), 'e avisa')

	# ele alcança e golpeia o p1, mesmo com o p2 batendo nele
	bravo.takeDamage(p2, 1)
	var golpeados := {}
	var golpe := func(id: int, p: PlayerServer, _d: int, _h: Battle.Hit, _ms: int) -> void:
		if id == bravo.id: golpeados[p] = true
	map.mobHitPlayer.connect(golpe)
	for i in 100:
		await get_tree().create_timer(0.1).timeout
		if golpeados: break
	map.mobHitPlayer.disconnect(golpe)
	checa(golpeados.keys() == [p1] and bravo.target == p1, 'alcança e golpeia o p1, e não quem bateu nele')

	# longe, o comum desistiria
	var aqui := p1.cell
	for i in 200:
		p1.cell = map.randomFreeCell()
		if Map.distance(p1.cell, bravo.cell) > Mob.CHASE_MAX and map.findPath(bravo.cell, p1.cell)[-1] == p1.cell: break
	bravo._think(Time.get_ticks_msec())
	checa(bravo.target == p1 and Map.distance(p1.cell, bravo.cell) > Mob.CHASE_MAX, 'a distância não o faz desistir (%d tiles)' % Map.distance(p1.cell, bravo.cell))
	p1.cell = aqui
	p1.takeDamage(p1.hp)
	await get_tree().create_timer(0.3).timeout
	checa(not is_instance_valid(bravo), 'a morte do p1 acaba com ele')
	p1.respawn()
	map.furious(p1, TUFO, 50)
	await get_tree().create_timer(0.3).timeout
	checa(_emFuria() == null, 'e o tempo também')

	# a contagem (GameDb)
	p1.temp.erase('furia')
	for i in 10: _matar(map.monster(p1.cell.x, p1.cell.y, TUFO)[0])
	checa(p1.temp.furia[TUFO].mortes == 10, '10 mortes contam')
	_matar(map.monster(p1.cell.x, p1.cell.y, COLMEIA)[0])
	checa(COLMEIA not in p1.temp.furia, 'as de quem não pode ficar em fúria, não')
	_matar(map.monster(p1.cell.x, p1.cell.y, VERME)[0])
	_matar(map.monster(p1.cell.x, p1.cell.y, TUFO)[0])
	checa(p1.temp.furia[VERME].mortes == 1 and p1.temp.furia[TUFO].mortes == 11, 'cada espécie conta à parte')
	p1.temp.furia[TUFO].ate = 0
	_matar(map.monster(p1.cell.x, p1.cell.y, TUFO)[0])
	checa(p1.temp.furia[TUFO].mortes == 1 and p1.temp.furia[VERME].mortes == 1, 'a pausa longa recomeça só a da espécie')
	p1.temp.furia.erase(TUFO)
	mensagens.p1.clear()
	var mortes := 0
	while mortes < 1000 and not _emFuria():
		_matar(map.monster(p1.cell.x, p1.cell.y, TUFO)[0])
		mortes += 1
	bravo = _emFuria()
	checa(bravo != null and bravo.prey == p1 and mortes >= GameDb.FURIA_MORTES, 'o furioso vem depois de %d mortes' % mortes)
	checa('Cuidado! Tufo em fúria!' in mensagens.p1 and TUFO not in p1.temp.furia and VERME in p1.temp.furia, 'com o aviso, e só a contagem dele recomeça')
	var comum: Mob = map.monster(p1.cell.x, p1.cell.y, TUFO)[0]
	checa(bravo.expFor(1.0) > comum.expFor(1.0) * 2, 'a exp dele é maior (%d, e a do comum, %d)' % [bravo.expFor(1.0), comum.expFor(1.0)])
	_matar(bravo)
	checa(TUFO not in p1.temp.furia, 'e ele não conta')
	classe.mutationCount = mutacoes
	await get_tree().process_frame

# --- A revanche ----------------------------------------------------------------

func _revanche() -> void:
	print('\n== A revanche ==')
	const GOLD := Enums.Item.gold
	for p: PlayerServer in [p1, p2]:
		if p.isDead(): p.respawn()
		p.endInvincible()
		p.percentHeal(100)
		p.stopAttack()
		p.items.erase(GOLD)
	for m in map.servantsOf(p1): m.remove()
	map.killMonster()
	await get_tree().process_frame
	var novo := func(classe: int) -> Mob: return map.monster(p1.cell.x, p1.cell.y, classe)[0]
	var morrer := func(mob: Mob) -> void:
		p1.takeDamage(p1.hp, mob)
		p1.respawn()
	var nivelAntes := p1.baseLevel
	var tufo: Mob = novo.call(TUFO)
	p1.lang = 'pt_BR'

	# abaixo do nível 20, e sem um monstro, não custa nada
	p1.addItem(GOLD, 1005)
	p1.baseLevel = Revanche.NIVEL - 1
	p1.baseExp = 100
	morrer.call(tufo)
	checa(p1.baseExp == 100 and p1.countItem(GOLD) == 1005 and not Revanche.pendentes(p1), 'abaixo do nível 20, a morte não custa')
	p1.baseLevel = 30
	var pede := p1.nextBaseExp()
	@warning_ignore("integer_division")
	var parte := pede / 10
	p1.baseExp = parte * 5
	morrer.call(null)
	p1.percentHeal(100)
	p1.heal(-p1.hp)
	p1.respawn()
	checa(p1.baseExp == parte * 5 and p1.countItem(GOLD) == 1005 and not Revanche.pendentes(p1), 'sem um monstro, também não')

	# as mortes se somam, só com o que havia
	mensagens.p1.clear()
	morrer.call(tufo)
	checa(p1.baseExp == parte * 4 and p1.countItem(GOLD) == 905 and Revanche.pendentes(p1) == {TUFO: [parte, 100]}, 'o Tufo fica com 10%% da exp e do gold (%s)' % Revanche.pendentes(p1))
	checa(mensagens.p1 == PackedStringArray(['Tufo ficou com %s de exp e 100 GP. Vença-o para recuperar! Se cair de novo para ele, 10%% do que ele guarda se perde.' % NumberText.format(parte, 'pt')]), 'e avisa: %s' % mensagens.p1)
	# a segunda tira 10% do que já estava guardado, e só então soma
	p1.baseExp = 7
	mensagens.p1.clear()
	morrer.call(tufo)
	@warning_ignore("integer_division")
	var guarda := parte - parte / 10 + 7
	@warning_ignore("integer_division")
	checa(mensagens.p1[0] == 'Você caiu de novo para Tufo: perdeu de vez %s de exp e 10 GP.' % NumberText.format(parte / 10, 'pt'), 'cair de novo avisa a perda: %s' % mensagens.p1[0])
	checa(p1.baseExp == 0 and p1.baseLevel == 30 and Revanche.pendentes(p1) == {TUFO: [guarda, 180]}, 'desconta 10%% do guardado e soma só o que havia de exp (%s)' % Revanche.pendentes(p1))
	var bolso := p1.countItem(GOLD)
	p1.items.erase(GOLD)
	var salva := p1.getVar(Revanche.VAR) as String
	morrer.call(tufo)
	@warning_ignore("integer_division")
	checa(Revanche.pendentes(p1) == {TUFO: [guarda - guarda / 10, 162]}, 'sem nada no bolso, a perda vale igual (%s)' % Revanche.pendentes(p1))
	p1.setVar(Revanche.VAR, salva)
	p1.addItem(GOLD, bolso)
	p1.percentHeal(100)
	var verme: Mob = novo.call(VERME)
	morrer.call(verme)
	checa(Revanche.pendentes(p1).size() == 2 and VERME in Revanche.pendentes(p1), 'cada espécie guarda a sua parte')

	# salva
	var lido := PlayerServer.new()
	checa(lido.fromData(str_to_var(var_to_str(p1.toData()))) and Revanche.pendentes(lido) == Revanche.pendentes(p1), 'e vai no save')
	lido.free()

	# o golpe do monstro diz quem é
	var bravo := map.furious(p1, TUFO)
	p1.hp = 1
	p1.addItem(GOLD, 1000)
	for i in 200:
		if p1.isDead(): break
		p1.endInvincible()
		bravo.cell = p1.cell
		bravo.target = p1
		bravo._attack()
	checa(p1.isDead() and -TUFO in Revanche.pendentes(p1) and Revanche.pendentes(p1)[TUFO] == [guarda, 180], 'o golpe do furioso conta à parte (%s)' % Revanche.pendentes(p1))
	checa(mensagens.p1[-1].begins_with('Tufo em fúria ficou com '), 'com o nome dele: %s' % mensagens.p1[-1])
	p1.respawn()
	p1.percentHeal(100)

	# o Breno só informa
	var antes := p1.getVar(Revanche.VAR) as String
	var breno := (map.get_node('cacador') as ScriptNode).cell()
	checa(breno == Vector2i(101, 72), 'o Breno está em %s' % breno)
	var aqui := p1.cell
	p1.cell = breno + Vector2i.DOWN
	p2.cell = p1.cell
	p1.lang = ''
	var sim := await p1.simulate('cacador')
	checa(sim.ok and _pagina(sim).contains('Furious Tufo') and _pagina(sim).contains('| %s | 180 |' % DialogChannel.escapeMarkdown(NumberText.format(guarda, 'en'))) and p1.getVar(Revanche.VAR) == antes, 'o Breno diz quem está com o quê')
	checa(_pagina(sim).contains('| --- | --: | --: |'), 'com os números à direita')
	p1.setVar(Revanche.VAR, antes.replace(str(guarda), '1234567'))
	p1.lang = 'pt_BR'
	sim = await p1.simulate('cacador')
	checa(_pagina(sim).contains('| 1\\.234\\.567 | 180 |'), 'e, em português, com o ponto de milhar: %s' % _pagina(sim))
	p1.setVar(Revanche.VAR, antes)
	sim = await p2.simulate('cacador')
	checa(sim.ok and not _pagina(sim), 'sem revanche, ele não abre a página')
	p1.cell = aqui
	p2.cell = aqui

	# a vitória
	p1.baseExp = 0
	var gold := p1.countItem(GOLD)
	tufo.takeDamage(p2, ceili(tufo.status.hp * 0.6))
	_matar(tufo)
	checa(TUFO in Revanche.pendentes(p1) and mensagens.p1[-1].begins_with('A revanche não valeu'), 'com menos de metade do dano, não vale')
	tufo = novo.call(TUFO)
	var ganho := tufo.expFor(1.0)
	_matar(tufo)
	checa(TUFO not in Revanche.pendentes(p1) and -TUFO in Revanche.pendentes(p1) and VERME in Revanche.pendentes(p1), 'vencer o comum acerta só a revanche dele')
	checa(p1.countItem(GOLD) == gold + 180 and p1.baseExp >= guarda + ganho, 'e devolve a exp e o gold')
	checa('Revanche! Você recuperou %s de exp e 180 GP.' % NumberText.format(guarda, 'pt') in mensagens.p1, 'com o aviso')
	gold = p1.countItem(GOLD)
	_matar(novo.call(TUFO))
	checa(p1.countItem(GOLD) == gold, 'uma vez só')

	# o furioso lembra: vem antes das FURIA_MORTES
	var vezes := 0
	for i in 20:
		p1.temp.erase('furia')
		for n in GameDb.FURIA_MORTES - 1: _matar(novo.call(TUFO))
		if _emFuria():
			vezes += 1
			if vezes == 1: _matar(_emFuria())
			break
	checa(vezes == 1 and -TUFO not in Revanche.pendentes(p1), 'o furioso que deve a revanche vem antes, e vencê-lo a acerta')

	# a exp de vários níveis volta inteira, e o gold que não cabe fica
	p1.baseLevel = 30
	p1.baseExp = 0
	var tudo := p1.nextBaseExp() + PlayerServer.expTable[30] + PlayerServer.expTable[31] + 5
	p1.items[GOLD] = Registry.getItem(GOLD).maxStack() - 10
	p1.setVar(Revanche.VAR, var_to_str({VERME: [tudo, 25]}))
	verme = novo.call(VERME)
	ganho = verme.expFor(1.0)
	_matar(verme)
	checa(p1.baseLevel == 33 and p1.baseExp == 5 + ganho, 'a exp de três níveis volta inteira (nível %d, %d)' % [p1.baseLevel, p1.baseExp])
	checa(p1.countItem(GOLD) == Registry.getItem(GOLD).maxStack() and Revanche.pendentes(p1) == {VERME: [0, 15]}, 'o gold que não cabe continua com ele')
	mensagens.p1.clear()
	p1.items.erase(GOLD)
	p1.setVar(Revanche.VAR, var_to_str({VERME: [1234, 1000000]}))
	_matar(novo.call(VERME))
	checa('Revanche! Você recuperou 1.234 de exp e 1.000.000 GP.' in mensagens.p1, 'os números grandes têm o ponto de milhar: %s' % mensagens.p1)

	# em inglês
	p1.lang = ''
	mensagens.p1.clear()
	p1.baseLevel = 30
	p1.baseExp = 0
	p1.items[GOLD] = 20000
	p1.setVar(Revanche.VAR, var_to_str({-TUFO: [20000, 0]}))
	bravo = map.furious(p1, TUFO)
	morrer.call(bravo)
	checa(mensagens.p1 == PackedStringArray(['You fell to Furious Tufo again: you lost 2,000 exp for good.',
		'Furious Tufo took 2,000 GP. Defeat it to get it back! If you fall to it again, 10% of what it holds is lost.']), 'os avisos da morte em inglês: %s' % mensagens.p1)
	p1.percentHeal(100)
	p1.setVar(Revanche.VAR, var_to_str({VERME: [1234, 1000000]}))
	verme = novo.call(VERME)
	verme.takeDamage(p2, ceili(verme.status.hp * 0.6))
	_matar(verme)
	checa(mensagens.p1[-1] == 'The rematch did not count: less than half of the damage was yours.', 'o da revanche que não vale: %s' % mensagens.p1[-1])
	_matar(novo.call(VERME))
	checa('Rematch! You got back 1,234 exp and 1,000,000 GP.' in mensagens.p1, 'e o da vitória: %s' % mensagens.p1)
	p1.setVar(Revanche.VAR, '')
	p1.items.erase(GOLD)
	p1.baseLevel = nivelAntes
	p1.baseExp = 0
	map.killMonster()
	await get_tree().process_frame

# --- O cajado ------------------------------------------------------------------

func _cajado() -> void:
	print('\n== O cajado ==')
	const BASTAO := Enums.Item.bastaoMadeira
	if p1.isDead(): p1.respawn()
	p1.stopAttack()
	var nivel := p1.baseLevel
	p1.baseLevel = maxi(nivel, 20)
	p1.addItem(BASTAO)
	var aspdSem := p1.aspd
	checa(p1.equip(BASTAO) and p1.weaponType == Battle.STAFF, 'o Bastão de Madeira é um cajado')
	@warning_ignore("integer_division")
	var aspdBase: int = PlayerStatus.JOB_ASPD_BASE[Battle.STAFF] * Battle.STAFF_DELAY_RATE / 100
	@warning_ignore("integer_division")
	var aspdEsperado := maxi(aspdBase - (p1.agility * 4 + p1.dexterity) * aspdBase / 1000, PlayerStatus.MIN_ASPD)
	checa(p1.aspd == aspdEsperado and p1.adelay == aspdEsperado * 2, 'o cajado é mais lento (aspd %d → %d)' % [aspdSem, p1.aspd])
	var antes := p1.baseAtk
	p1.strength += 30
	var comForca := p1.baseAtk
	p1.strength -= 30
	p1.intelligence += 30
	checa(comForca == antes and p1.baseAtk > antes, 'o ataque vem da inteligência (%d → %d), e não da força' % [antes, p1.baseAtk])

	var verme: Mob = map.monster(p1.cell.x, p1.cell.y, VERME)[0]
	var st := verme.status
	st.hp = 100000
	@warning_ignore("integer_division")
	var maximo := (p1.baseAtk + p1.watk) * Battle.STAFF_ATK_RATE / 100 * (100 - st.mdef) / 100 - st.mdef2
	var foraDoLimite := 0
	var tipos := {}
	for i in 300:
		var r := Battle.playerAttack(p1, st, 6)
		tipos[r.hit] = true
		if r.damage < 1 or r.damage > maximo: foraDoLimite += 1
	checa(tipos.keys() == [Battle.Hit.NORMAL], 'não erra nem tem crítico, nem a 6 tiles')
	checa(foraDoLimite == 0, 'o dano passa pelo mdef (%d%%) e pelo mdef2 (%d): de 1 a %d' % [st.mdef, st.mdef2, maximo])

	var mana := Registry.getItem(BASTAO).mana
	var golpes := [0]
	var contar := func(p: PlayerServer, _id: int, _d: int, _h: Battle.Hit, _ms: int) -> void:
		if p == p1: golpes[0] += 1
	map.playerHitMob.connect(contar)
	p1.sp = 2 * mana
	p1._canAttackAt = 0
	p1.attack(verme.id)
	checa(mana > 0 and golpes[0] == 1 and p1.sp == mana, 'cada golpe gasta %d de mana' % mana)
	for i in 2:
		p1._attackAt = 0
		await get_tree().process_frame
	checa(golpes[0] == 2 and p1.sp == 0 and p1.attackTarget() == null, 'sem mana, o ataque para')
	map.playerHitMob.disconnect(contar)

	verme.remove()
	p1.unequip(BASTAO)
	p1.delItem(BASTAO, 1)
	p1.intelligence -= 30
	p1.baseLevel = nivel
	await get_tree().process_frame

# --- Duas cópias do mapa -----------------------------------------------------

func _copiasDoMapa() -> void:
	print('== Duas cópias do mapa ==')
	var cena: PackedScene = load('res://server-data/npcsTmwBr/007_PraiaPorto/praiaPorto.tscn')
	var outro: Map = cena.instantiate()
	outro.name = '007#1'
	add_child(outro)
	var trocados := PackedStringArray()
	for m: Map in [map, outro]:
		for npcId in m.npcs:
			if m.npcs[npcId].map != m or (m.get_node(npcId) as ScriptNode).npc != m.npcs[npcId]:
				trocados.append('%s/%s' % [m.name, npcId])
	checa(trocados.is_empty(), 'cada NPC é do mapa em que está %s' % trocados)
	var iguais := PackedStringArray()
	for npcId in outro.npcs:
		var a := map.getNpc(npcId)
		var b := outro.getNpc(npcId)
		if a == b or a.name != b.name or a.get_script() != b.get_script(): iguais.append(npcId)
	checa(iguais.is_empty(), 'os NPCs não são os mesmos, mas têm o nome e o script %s' % iguais)
	var numeros := []
	for npcId in outro.npcs:
		var cartola := outro.npcs[npcId] as NPC_Cartola
		if cartola: numeros.append([cartola.numero, (map.npcs[npcId] as NPC_Cartola).numero])
	checa(numeros.size() > 1 and numeros.all(func(n: Array) -> bool: return n[0] == n[1]), 'e os @export da cena %s' % [numeros])
	var comEvento := 0
	for mob: Mob in outro.mobs.values():
		if mob.event and mob.event[0] == outro.getNpc('Mob007'): comEvento += 1
	checa(comEvento == 8, 'o evento de morte é do NPC do mapa (%d)' % comEvento)
	checa(p1.copyOf(map.getNpc('miraj')).map == map, 'a cópia do jogador também é do mapa dele')
	outro.queue_free()
	await get_tree().process_frame
	checa(map.getNpc('Mob007').map == map, 'e continua, depois que a outra cópia do mapa sai')

	print('== Os ids da cópia ==')
	outro = cena.instantiate()
	outro.name = '007#1'
	add_child(outro)
	checa(outro.mapId == '007' and outro.instanceId == '1' and map.mapId == '007' and map.instanceId == '', 'o id do mapa e o da instância')
	checa(map.getMap('007#1') == outro and map.getMap('007') == map and outro.getMap('007') == outro, 'o 007 da instância é a cópia dela')
	var vila := Map.new()
	vila.name = 'vila'
	add_child(vila)
	checa(outro.getMap('vila') == vila, 'o mapa que ela não tem é o público')
	var vilaDela := Map.new()
	vilaDela.name = 'vila#1'
	add_child(vilaDela)
	checa(outro.getMap('vila') == vilaDela and map.getMap('vila') == vila, 'e o que ela tem é o dela')
	var vista := WorldView.new()
	var mundoAntes := p2.world
	p2.world = vista
	p2.savePoint('007', 60, 70)
	checa(p2.warp('007#1', 58, 77) and p2.get_parent() == outro, 'o warp com o id da cópia')
	checa(vista.mapId == '007' and vista.instanceId == '1', 'o cliente recebe o id do mapa e o da instância')
	checa(p2.warp('vila', 5, 5) and p2.get_parent() == vilaDela, 'de dentro dela, o warp vai à cópia dela')
	p2.savePoint(vilaDela.name, 5, 5)
	checa(p2.saveMap == 'vila', 'o ponto de retorno é o do mapa, sem a instância')
	var dados := p2.toData()
	checa(dados.map == 'vila' and dados.cell == Vector2i(5, 5), 'na instância, salva no ponto de retorno: %s %s' % [dados.map, dados.cell])
	p2.savePoint('007', 60, 70)
	dados = p2.toData()
	checa(dados.map == '007' and dados.cell == Vector2i(60, 70), 'mesmo noutro mapa: %s %s' % [dados.map, dados.cell])
	p2.saveMap = ''
	dados = p2.toData()
	checa(dados.map == 'vila' and dados.cell == p2.cell, 'sem ele, no mapa público, no mesmo tile: %s %s' % [dados.map, dados.cell])
	checa(p2.warp('vila#', 5, 5) and p2.get_parent() == vila and vista.instanceId == '', "o 'vila#' é o público")
	checa(p2.warp('007', 58, 77) and p2.get_parent() == map, 'e, de fora dela, o 007 também')
	p2.world = mundoAntes
	outro.queue_free()
	vila.queue_free()
	vilaDela.queue_free()
	await get_tree().process_frame

func _instancias() -> void:
	print('== Instância com dono ==')
	var vista := WorldView.new()
	var mundoAntes := p2.world
	p2.world = vista
	p2.savePoint('007', 60, 70)
	var inst := map.createInstance('Praia', ['007'], p2)
	var copia := map.getMap(inst.mapName('007')) if inst else null
	checa(copia and copia.instance == inst and copia.instanceId == inst.id and inst.ownerName == 'p2' and copia.get_parent() == map.get_parent(),
		'createInstance faz a cópia, irmã do público')
	checa(copia.getNpc('Mob007') != map.getNpc('Mob007') and copia.getNpc('Mob007').map == copia and not copia.mobs.is_empty(),
		'com os NPCs e os monstros dela')
	checa(map.findInstance('Praia', p2) == inst and not map.findInstance('Praia', p1) and not map.findInstance('Praia'), 'o findInstance, pelo nome e pelo dono')
	checa(map.createInstance('Praia', ['007'], p2) == null, 'o dono não tem duas com o mesmo nome')
	var outra := map.createInstance('Praia', ['007'], p1)
	checa(outra and outra.id != inst.id, 'outro dono, outra instância (%s e %s)' % [inst.id, outra.id if outra else '?'])
	outra.destroy()
	var erros := PackedStringArray()
	ManaLog.handler = func(msg: String, _aviso: bool) -> void: erros.append(msg)
	checa(map.createInstance('Nada', ['nada']) == null and map.createInstance('Nada', [inst.mapName('007')]) == null and erros.size() == 2,
		'só de mapa público carregado %s' % erros)
	ManaLog.handler = Callable()
	await get_tree().process_frame
	checa(outra.isDestroyed and outra.maps().is_empty(), 'a destruída sai')

	checa(p2.warp(inst.mapName('007'), 58, 77) and p2.get_parent() == copia and vista.instanceId == inst.id, 'o dono entra pelo mapName')
	checa(inst.players() == [p2], 'e está nela')
	inst.setTimeout(0, 0.2)
	p2.warp('007#', 58, 77)
	await get_tree().create_timer(0.1).timeout
	p2.warp(inst.mapName('007'), 58, 77)
	await get_tree().create_timer(0.2).timeout
	checa(not inst.isDestroyed, 'quem volta antes do tempo segura a instância vazia')
	p2.warp('007#', 58, 77)
	await get_tree().create_timer(0.3).timeout
	checa(inst.isDestroyed and not is_instance_valid(copia) and not map.findInstance('Praia', p2), 'vazia pelo tempo, ela acaba')

	print('== O fim da instância ==')
	inst = map.createInstance('Praia', ['007'], p2)
	copia = map.getMap(inst.mapName('007'))
	inst.setTimeout(0.1, 0)
	p2.warp(inst.mapName('007'), 84, 54) # ao lado da Verônica dela
	p2.setQuest(Q.mpQuest, 1)
	p2.setQuest(Q.tvis, 1)
	p2.setQuest(Q.mobPt, 60)
	var conversa: Array[SimulatedChannel] = []
	var conversar := func() -> void: conversa.append(await p2.simulate('veronica', [9], 0.5)) # a resposta ao menu espera
	conversar.call()
	await get_tree().process_frame
	checa(p2.currentNpc and p2.currentNpc.map == copia, 'conversando com um NPC dela')
	await get_tree().create_timer(0.2).timeout
	checa(inst.isDestroyed and p2.get_parent() == map and p2.cell == Vector2i(60, 70) and vista.instanceId == '',
		'no fim do tempo, quem está dentro vai ao ponto de retorno (%s %s)' % [p2.get_parent().name, p2.cell])
	checa(not p2.currentNpc and not is_instance_valid(copia), 'a conversa acaba e a cópia sai')
	inst = map.createInstance('Praia', ['007'], p2)
	p2.warp(inst.mapName('007'), 58, 77)
	p2.saveMap = ''
	inst.warpAll('007', 59, 77)
	checa(p2.get_parent().instance == inst and p2.cell == Vector2i(59, 77), 'o warpAll fica nela')
	inst.destroy()
	checa(p2.get_parent() == map and p2.cell == Vector2i(59, 77), 'sem ponto de retorno, vai ao público, no mesmo tile')
	await get_tree().create_timer(0.5).timeout
	checa(conversa.size() == 1 and conversa[0].transcript[-1] == '[cancelado]' and not p2.currentNpc,
		'e a resposta atrasada do menu não volta a ela %s' % [conversa[0].transcript if conversa else []])
	p2.world = mundoAntes

func _emFuria() -> Mob:
	for mob: Mob in map.mobs.values():
		if mob.furious and not mob.isDead(): return mob
	return null

func _companheiro(classe: int) -> Mob:
	for m in map.servantsOf(p1):
		if m.mobClass == classe and not m.endsAt: return m
	return null

func _servosDe(p: PlayerServer) -> int:
	var n := 0
	for mob: Mob in map.mobs.values():
		if mob.master == p and not mob.isDead(): n += 1
	return n

func _infoDe(mobId: int) -> Dictionary:
	for info in map.mobList():
		if info.id == mobId: return info
	return {}
