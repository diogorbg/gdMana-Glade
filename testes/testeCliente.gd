extends Node

## O cliente jogado por um roteiro: abre a testePraiaPorto num SubViewport e
## joga com eventos de mouse e de teclado (push_input), como um jogador: anda,
## conversa, ataca, pega e larga itens, equipa, sobe atributos, morre, revive e
## troca de mapa.
## Confere o que o servidor (p1) e a tela mostram, sem chamar as funções da
## cena: o teste continua valendo quando o código muda de lugar. Termina com
## "N verificação(ões) ok" ou as falhas, e sai sozinha. Ver docs/cenas-de-teste.md.
##   godot --headless --path . res://testes/testeCliente.tscn
## Com "-- --rede", o cliente joga pela rede (RedeNoProcesso).

const Item := Enums.Item
const JOGO := 'res://testes/testePraiaPorto.tscn'
const PraiaPorto := preload('res://testes/testePraiaPorto.gd')
const VERME := 1002
const LIMO_VERMELHO := 1008  # agressivo
## Um lugar do 007 sem paredes em volta (10 tiles para os lados, 6 para cima e
## para baixo), longe dos NPCs e dos warps.
const CAMPO := Vector2i(117, 84)

var tela: SubViewport
var jogo: Node
var cliente: TmwClient
var p1: PlayerServer
var box: DialogBox
## Os textos que apareceram no mapa (os números de dano e os avisos).
var textos := PackedStringArray()
## Os NPCs com quem o p1 conversou (os nomes).
var conversas := PackedStringArray()
var falhas := PackedStringArray()
var verificacoes := 0
var rede := '--rede' in OS.get_cmdline_user_args()


func _ready() -> void:
	TranslationServer.set_locale('pt_BR')  # os textos conferidos
	tela = SubViewport.new()
	tela.size = Vector2i(1280, 720)
	tela.disable_3d = true
	tela.gui_embed_subwindows = true # as dicas abrem na tela do jogo (no headless, a raiz é minúscula)
	add_child(tela)
	get_tree().node_added.connect(_entrou)
	jogo = (load(JOGO) as PackedScene).instantiate()
	jogo.salvar = false # o roteiro conta com o p1 da cena
	jogo.personagem = PraiaPorto.Personagem.NIVEL_50 # os itens pedem o nível 50
	p1 = jogo.get_node('Servidor/007/p1')
	cliente = jogo.get_node('Cliente')
	p1.talkEnded.connect(func(npc: ScriptRes, _cancelada: bool) -> void: conversas.append(npc.name))
	tela.add_child(jogo)
	# o roteiro clica em seres a até 10 tiles do jogador: no zoom padrão, saem da tela
	cliente.camera.zoom = Vector2.ONE
	# sem isto, o picking de física (o ser embaixo do mouse) ignora os eventos
	tela.notify_mouse_entered()
	box = da('DialogBox')
	await quadros(5)
	if rede: await ate(func() -> bool: return mapaNaTela() != '')
	await _entrada()
	await _andar()
	await _conversa()
	await _combate()
	await _sentar()
	await _preferencia()
	await _itens()
	await _inventario()
	await _loja()
	await _avisos()
	await _atributos()
	await _magia()
	await _skills()
	await _atalhos()
	await _chat()
	await _morte()
	await _warp()
	print()
	if falhas.is_empty():
		print_rich('[color=green]%d verificação(ões) ok[/color]' % verificacoes)
	else:
		print_rich('[color=red]%d falha(s):[/color]\n  %s' % [falhas.size(), '\n  '.join(falhas)])
	get_tree().node_added.disconnect(_entrou)
	tela.queue_free()
	await quadros(2)
	get_tree().quit(1 if falhas else 0)


func _entrou(no: Node) -> void:
	if no is Label and no.get_parent() is Node2D and no.text:
		textos.append(no.text)


func checa(ok: bool, oQue: String) -> void:
	verificacoes += 1
	print_rich(('  [color=green]ok[/color]  ' if ok else '  [color=red]FALHOU[/color]  ') + oQue)
	if not ok: falhas.append(oQue)


# --- Esperar ----------------------------------------------------------------

func quadros(n: int) -> void:
	for i in n: await get_tree().physics_frame


func segundos(s: float) -> void:
	await get_tree().create_timer(s).timeout


## Pela rede, o pedido e a resposta levam alguns quadros; no mesmo processo, é na hora.
func resposta() -> void:
	if not rede: return
	for i in 6: await get_tree().process_frame # a rede só anda nele, e não no da física


## Espera a [param condicao] por até [param prazo] segundos. Devolve se ela veio.
func ate(condicao: Callable, prazo := 5.0) -> bool:
	var fim := Time.get_ticks_msec() + int(prazo * 1000)
	while not condicao.call():
		if Time.get_ticks_msec() > fim: return false
		await get_tree().physics_frame
	return true


# --- O jogador de mentira ---------------------------------------------------

## O ponto da tela do ponto [param global] do mapa.
func naTela(global: Vector2) -> Vector2:
	return tela.get_canvas_transform() * global


func doTile(tile: Vector2i) -> Vector2:
	return naTela(cliente.map.to_global(cliente.map.cellCenter(tile)))


## Leva o mouse até [param ponto] e espera o picking ver o que há embaixo.
func mouse(ponto: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = ponto
	m.global_position = ponto
	tela.push_input(m, true)
	await quadros(3)


func clique(ponto: Vector2, botao := MOUSE_BUTTON_LEFT, shift := false) -> void:
	await mouse(ponto)
	for apertado: bool in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = botao
		b.pressed = apertado
		b.shift_pressed = shift
		b.position = ponto
		b.global_position = ponto
		tela.push_input(b, true)


## Clica no meio do corpo do ser (ele pode ter andado: usa onde está agora).
func cliqueNo(ser: TmwBeing, botao := MOUSE_BUTTON_LEFT, shift := false) -> void:
	await clique(naTela(ser.bodyCenter()), botao, shift)


## Aperta e solta a ação, como uma tecla.
func acao(nome: StringName) -> void:
	for apertada: bool in [true, false]:
		var a := InputEventAction.new()
		a.action = nome
		a.pressed = apertada
		tela.push_input(a, true)
		await quadros(1)


func tecla(codigo: Key) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = codigo
	k.keycode = codigo
	k.pressed = true
	tela.push_input(k, true)
	await quadros(1)


# --- O que está na tela -----------------------------------------------------

func seres(classe: String) -> Array[Node]:
	return cliente.map.find_children('*', classe, true, false).filter(
			func(n: Node) -> bool: return not n.is_queued_for_deletion())


func npcDe(npcId: String) -> TmwNpc:
	for n: TmwNpc in seres('TmwNpc'):
		if n.npcId == npcId: return n
	return null


func mobDe(mobId: int) -> TmwMob:
	for m: TmwMob in seres('TmwMob'):
		if m.mobId == mobId: return m
	return null


func itemDe(floorId: int) -> TmwFloorItem:
	for i: TmwFloorItem in seres('TmwFloorItem'):
		if i.floorId == floorId: return i
	return null


func selecionado() -> TmwBeing:
	for classe: String in ['TmwMob', 'TmwNpc', 'TmwFloorItem']:
		for s: TmwBeing in seres(classe):
			if s.model.selected: return s
	return null


func da(nome: String) -> Node:
	return jogo.find_child(nome, true, false)


## Se algum texto do painel [param nome] tem [param parte].
func mostra(nome: String, parte: String) -> bool:
	for l: Label in da(nome).find_children('*', 'Label', true, false):
		if parte in l.text: return true
	return false


## Quantos textos iguais a [param texto] estão no mapa.
func _avisosNaTela(texto: String) -> int:
	return tela.find_children('*', 'Label', true, false).filter(func(l: Label) -> bool:
		return l.get_parent() is Node2D and l.text == texto and not l.is_queued_for_deletion()).size()


func mapaNaTela() -> String:
	return (cliente.map.tmxPath).get_file().get_basename()


func parado() -> bool:
	return not cliente.player.isFollowingPath()


func livre() -> bool:
	return not p1.currentNpc and not box.visible


# --- O servidor -------------------------------------------------------------

func servidor() -> Map:
	return p1.get_parent()


## Leva o p1 a [param tile] (no mesmo mapa, sem fade) e espera a tela.
func levar(tile: Vector2i) -> void:
	p1.warp(servidor().name, tile.x, tile.y)
	if rede: await ate(func() -> bool: return cliente.map.cellAt(cliente.player.position) == p1.cell)
	await quadros(5)


## Para os monstros do mapa e tira os do CAMPO: um não se mete na vez do outro.
func congelar() -> void:
	for mob: Mob in servidor().mobs.values():
		if Map.distance(mob.cell, CAMPO) < 25: mob.remove()
		mob.set_process(false)


## Um monstro parado no [param tile].
func criarMob(classe: int, tile: Vector2i) -> Mob:
	var mob := servidor().monster(tile.x, tile.y, classe)[0]
	mob.set_process(false)
	await quadros(2)
	return mob


func limparMobs() -> void:
	servidor().killMonster()
	await quadros(2)


# --- O roteiro --------------------------------------------------------------

func _entrada() -> void:
	print('== Entrada ==')
	checa(mapaNaTela() == '007', 'abre no 007 (%s)' % mapaNaTela())
	checa(cliente.map.cellAt(cliente.player.position) == p1.cell, 'o jogador está no tile do p1 %s' % p1.cell)
	checa(seres('TmwNpc').size() > 20, 'os NPCs estão no mapa (%d)' % seres('TmwNpc').size())
	var perto := servidor().mobList(p1).size()
	checa(perto > 0 and perto < servidor().mobList().size() and seres('TmwMob').size() == perto, 'um TmwMob por monstro perto dele (%d de %d)' % [seres('TmwMob').size(), perto])
	checa(mostra('StatusBars', 'Vida %s/%s' % [GladeNumber.text(p1.hp), GladeNumber.text(p1.maxHp)]) and mostra('StatusBars', 'Nível 50'), 'as barras mostram a vida e o nível')
	checa(mostra('StatusBars', 'invencível'), 'quem entra está invencível')
	var lista := da('Inventory').find_children('*', 'ItemList', true, false)[0] as ItemList
	checa(lista.item_count == p1.items.size(), 'o inventário lista os %d itens' % p1.items.size())
	congelar()


func _andar() -> void:
	print('== Andar ==')
	await levar(CAMPO)
	var destino := CAMPO + Vector2i(4, 2)
	await clique(doTile(destino))
	checa(await ate(func() -> bool: return p1.cell == destino and parado()), 'o clique leva até o tile %s (%s)' % [destino, p1.cell])
	checa(not mostra('StatusBars', 'invencível'), 'andar acaba a invencibilidade')

	Input.action_press('move_left')
	checa(await ate(func() -> bool: return p1.cell.x <= destino.x - 2), 'a ação move_left anda')
	Input.action_release('move_left')

	await clique(doTile(CAMPO + Vector2i(8, 0)))
	await segundos(0.2)
	Input.action_press('move_down')
	await quadros(3)
	Input.action_release('move_down')
	await quadros(3)
	var onde := p1.cell
	await segundos(0.4)
	checa(parado() and p1.cell == onde, 'a ação cancela o caminho do clique')

	# segurando, o destino segue o mouse
	await levar(CAMPO)
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	b.position = doTile(CAMPO + Vector2i(2, 0))
	await mouse(b.position)
	Input.parse_input_event(b)  # para o is_mouse_button_pressed
	Input.flush_buffered_events()
	tela.push_input(b, true)
	await quadros(2)
	await mouse(doTile(CAMPO + Vector2i(0, 4)))
	checa(await ate(func() -> bool: return p1.cell.y >= CAMPO.y + 3), 'segurando, o destino segue o mouse (%s)' % p1.cell)
	b = b.duplicate()
	b.pressed = false
	Input.parse_input_event(b)
	Input.flush_buffered_events()
	tela.push_input(b, true)
	await ate(parado)


func _conversa() -> void:
	print('== Conversa ==')
	await levar(Vector2i(62, 40))
	var fred := npcDe('fred')
	var tileFred: Vector2i = cliente.map.cellAt(fred.position)
	# outro jogador em cima do NPC não pode tirar o clique dele
	var intrometido := PlayerServer.new()
	intrometido.playerName = 'Intrometido'
	intrometido.cell = tileFred
	servidor().add_child(intrometido)
	await quadros(2)
	var naFrente := cliente.world.players['Intrometido']
	await mouse(naTela(fred.bodyCenter()))
	checa(naFrente.position == fred.position and fred.model.hovered and not naFrente.model.hovered, 'com outro jogador no mesmo tile, o mouse pega o NPC')
	await cliqueNo(fred)
	checa(await ate(func() -> bool: return p1.currentNpc != null), 'o clique no NPC vai até ele e conversa')
	intrometido.queue_free()
	checa(Map.distance(p1.cell, tileFred) <= 2, 'conversa a até 2 tiles (%s, %s)' % [p1.cell, tileFred])
	checa(box.visible, 'a caixa abre')
	var onde := p1.cell
	Input.action_press('move_down')
	await segundos(0.3)
	Input.action_release('move_down')
	checa(p1.cell == onde, 'conversando, não anda')
	await _terminarConversa()
	checa(livre(), 'a conversa termina pelo ui_accept')

	# longe do Jaime, o vizinho dele
	await levar(Vector2i(58, 36))
	checa(await ate(func() -> bool: return fred.model.highlighted), 'o NPC perto fica destacado')
	conversas.clear()
	await acao('interact')
	checa(box.visible, 'a ação interact fala com o destacado')
	await _terminarConversa()
	checa(conversas.size() == 1 and conversas[0].begins_with('Fred'), 'e é com o Fred %s' % conversas)

	# a ilha do operário não se alcança a pé: fala do tile mais perto
	await levar(Vector2i(154, 69))
	conversas.clear()
	await cliqueNo(npcDe('operario'))
	checa(await ate(func() -> bool: return conversas.size() == 1 or box.visible, 8.0), 'fala de longe com o NPC aonde não dá para chegar')
	await _terminarConversa()


## Passa as falas e escolhe a última opção (a de sair) até a conversa acabar.
func _terminarConversa() -> void:
	for i in 80:
		if livre(): return
		var botoes := box.options.get_children().filter(
				func(n: Node) -> bool: return n is Button and n.is_visible_in_tree() and not n.is_queued_for_deletion())
		if botoes: (botoes[-1] as Button).pressed.emit()
		else: await acao('ui_accept')
		await quadros(3)
	p1.cancelTalk()
	await quadros(3)
	falhas.append('a conversa não acabou em 80 passos')


func _combate() -> void:
	print('== Combate ==')
	await levar(CAMPO)
	textos.clear()
	var mob := await criarMob(VERME, CAMPO + Vector2i(5, 0))
	var ser := mobDe(mob.id)
	checa(ser != null, 'o monstro novo aparece')

	await cliqueNo(ser, MOUSE_BUTTON_LEFT, true)
	checa(selecionado() == ser and p1.attackTarget() == null, 'Shift + clique só seleciona')
	var painel := da('MobPanel') as Control
	checa(painel.visible and mostra('MobPanel', ser.displayName), 'e a janela dele abre')
	await quadros(2)
	await clique((painel.find_child('ignore') as Button).get_global_rect().get_center())
	await cliqueNo(ser, MOUSE_BUTTON_RIGHT)
	await acao('attack')
	await quadros(3)
	checa(p1.attackTarget() == null and cliente.control.target == null, 'ignorado, nem o botão direito nem a attack o atacam')
	await clique((painel.find_child('ignore') as Button).get_global_rect().get_center())
	await tecla(KEY_ESCAPE)
	checa(selecionado() == null and not painel.visible, 'o Esc tira a seleção')

	await cliqueNo(ser, MOUSE_BUTTON_RIGHT)
	checa(selecionado() == ser, 'o botão direito marca o alvo')
	checa(await ate(func() -> bool: return p1.attackTarget() == mob), 'vai até ele e pede o ataque')
	var alvo := mob.id
	checa(await ate(func() -> bool: return not servidor().mobs.has(alvo), 30.0), 'o monstro morre')
	checa(await ate(func() -> bool: return mobDe(alvo) == null, 3.0), 'e sai da tela')
	checa(selecionado() == null, 'o morto sai da seleção')
	var numeros := Array(textos).filter(func(t: String) -> bool: return t.is_valid_int() or t == 'errou')
	checa(not numeros.is_empty(), 'os números do dano aparecem %s' % [numeros])
	checa(await ate(func() -> bool: return Array(textos).any(func(t: String) -> bool: return t.begins_with('+') and t.ends_with(' exp')), 3.0),
			'e a exp ganha')

	# o automático passa de um ao outro e, sem mais nenhum, espera
	var a := (await criarMob(VERME, CAMPO + Vector2i(3, 2))).id
	var b := (await criarMob(VERME, CAMPO + Vector2i(5, -2))).id
	await clique(doTile(CAMPO + Vector2i(4, 0)), MOUSE_BUTTON_RIGHT, true)
	checa((da('AutoNotice') as Control).visible and mostra('AutoNotice', 'Automático: ataque e coleta'), 'Shift + direito liga o automático')
	checa(await ate(func() -> bool: return not servidor().mobs.has(a) and not servidor().mobs.has(b), 60.0), 'o automático mata os dois')
	await segundos(1.5)
	checa((da('AutoNotice') as Control).visible and cliente.control.target == null, 'e continua ligado sem mais nenhum')
	var novo := (await criarMob(VERME, CAMPO + Vector2i(2, 1))).id
	checa(await ate(func() -> bool: return not servidor().mobs.has(novo), 30.0), 'o que aparece depois também morre')
	await tecla(KEY_ESCAPE)
	checa(not (da('AutoNotice') as Control).visible, 'o Esc o desliga')

	# e pega os itens, os de antes e o que cai depois da morte
	await levar(CAMPO)
	for solto: int in servidor().floorItems.keys(): servidor().clearFloorItem(solto)
	servidor().makeItem(Item.flecha, 1, CAMPO.x - 4, CAMPO.y)
	var c := (await criarMob(VERME, CAMPO + Vector2i(3, 0)))
	var morto := c.id
	var flechas: int = p1.items.get(Item.flecha, 0)
	servidor().mobDied.connect(func(_id: int) -> void:
		servidor().createTimer(Mob.DROP_DELAY / 1000.0).timeout.connect(func() -> void:
			servidor().makeItem(Item.flecha, 1, CAMPO.x + 3, CAMPO.y + 1)), CONNECT_ONE_SHOT)
	# o atalho: um toque na attack e ela segurada
	var ligado := func() -> bool: return (da('AutoNotice') as Control).visible
	Input.action_press('attack')
	await acao('attack')
	await segundos(0.7)
	checa(not ligado.call(), 'a attack só segurada não liga o automático')
	Input.action_release('attack')
	await quadros(2)
	await acao('attack')
	Input.action_press('attack')
	await acao('attack')
	checa(not ligado.call(), 'nem o toque duplo, antes do tempo')
	checa(await ate(ligado, 1.0), 'um toque e ela segurada liga')
	Input.action_release('attack')
	checa(await ate(func() -> bool: return not servidor().mobs.has(morto), 40.0) and ligado.call(), 'solta, ele continua e mata o monstro')
	checa(await ate(func() -> bool: return p1.items.get(Item.flecha, 0) >= flechas + 2 and servidor().floorItems.is_empty(), 10.0),
			'e pega os itens, até o que cai depois da morte (%d flechas)' % (p1.items.get(Item.flecha, 0) - flechas))
	await tecla(KEY_ESCAPE)
	await limparMobs()
	await _revide()


## O automático golpeado de fora da zona.
func _revide() -> void:
	var golpeia := func(mob: Mob) -> void: p1.world.showMobHit(mob.id, p1.playerName, 1, WorldChannel.Hit.NORMAL, 1000)
	var centro := CAMPO + Vector2i(-4, 0)
	await levar(CAMPO)
	var longe := await criarMob(VERME, CAMPO + Vector2i(8, 0))
	var id := longe.id
	await clique(doTile(centro), MOUSE_BUTTON_RIGHT, true)
	await segundos(0.5)
	checa(cliente.control.target == null, 'o automático não vai atrás de quem está fora da zona')
	golpeia.call(longe)
	checa(await ate(func() -> bool: return not servidor().mobs.has(id), 30.0), 'mas revida se ele golpeia')
	checa(await ate(func() -> bool: return p1.cell == centro, 10.0) and (da('AutoNotice') as Control).visible, 'e volta ao centro da zona %s' % p1.cell)
	await tecla(KEY_ESCAPE)

	# do outro lado das pedras, aonde não se chega
	centro = Vector2i(147, 77)
	for mob: Mob in servidor().mobs.values():
		if Map.distance(mob.cell, centro) < 25: mob.remove()
	await levar(centro)
	var isolado := await criarMob(VERME, Vector2i(160, 73))
	await clique(doTile(centro), MOUSE_BUTTON_RIGHT, true)
	await quadros(5)
	golpeia.call(isolado)
	checa(await ate(func() -> bool: return p1.cell.x > centro.x + 3), 'tenta chegar até o inacessível')
	checa(await ate(func() -> bool:
		golpeia.call(isolado)
		return p1.cell == centro, 10.0), 'e, sem conseguir, volta ao centro %s' % p1.cell)
	await segundos(0.5)
	golpeia.call(isolado)
	await segundos(0.5)
	checa(p1.cell == centro and cliente.control.target == null and (da('AutoNotice') as Control).visible, 'onde espera, sem tentar de novo')
	await tecla(KEY_ESCAPE)
	await limparMobs()


## O X, a vida que volta em dobro e o que levanta.
func _sentar() -> void:
	print('== Sentar ==')
	await levar(CAMPO)
	var corpo := cliente.player.avatar.body
	var volta := func() -> int:
		p1.hp = 1
		p1._hpSub = 0
		p1._naturalHeal(PlayerServer.NATURAL_HEAL_HP_INTERVAL)
		return p1.hp - 1
	await segundos(0.5) # parado, para o servidor
	checa(volta.call() == p1.nhealHp, 'de pé, a vida volta %d a cada 6 s' % p1.nhealHp)
	await acao('sit')
	await quadros(2)
	checa(p1.sitting and corpo.action == 'sit', 'o X senta')
	checa(volta.call() == p1.nhealHp * 2, 'sentado, o dobro')
	await acao('sit')
	await quadros(2)
	checa(not p1.sitting and corpo.action == 'stand', 'o X de novo levanta')

	await acao('sit')
	Input.action_press('move_left')
	await quadros(3)
	Input.action_release('move_left')
	checa(not p1.sitting, 'andar levanta')
	await quadros(2)

	# segurado, as setas só viram
	var jogador := cliente.player
	var antes := jogador.position
	Input.action_press('sit')
	await acao('sit')
	var viradas: Array[String] = []
	for lado: String in ['up', 'right', 'down', 'left']:
		Input.action_press('move_' + lado)
		await quadros(3)
		viradas.append(jogador.avatar.direction)
		if lado != 'left': Input.action_release('move_' + lado)
	checa(','.join(viradas) == 'up,right,down,left' and p1.sitting and corpo.action == 'sit' and jogador.position == antes,
			'com o X segurado, as setas só viram %s' % [viradas])
	Input.action_release('sit')
	await quadros(5)
	checa(p1.sitting and jogador.position == antes, 'soltar o X antes da seta não levanta')
	Input.action_release('move_left')
	await quadros(2)
	Input.action_press('move_left')
	await quadros(3)
	Input.action_release('move_left')
	checa(not p1.sitting and jogador.position.x < antes.x, 'e a seta de novo anda')
	await quadros(2)
	p1.hp = p1.maxHp
	await acao('sit')
	p1.takeDamage(1)
	checa(not p1.sitting, 'o golpe levanta')
	var mob := await criarMob(VERME, p1.cell + Vector2i(1, 0))
	await acao('sit')
	var sentou := p1.sitting
	await cliqueNo(mobDe(mob.id), MOUSE_BUTTON_RIGHT)
	checa(await ate(func() -> bool: return p1.attackTarget() == mob) and sentou and not p1.sitting, 'atacar levanta')
	await acao('sit')
	checa(p1.sitting and p1.attackTarget() == null, 'e sentar para o ataque')
	await acao('sit')
	await limparMobs()
	p1.hp = p1.maxHp


## Quem a ação attack escolhe entre vários monstros.
func _preferencia() -> void:
	print('== Preferência da mira ==')
	await levar(CAMPO)
	var perto := await criarMob(VERME, CAMPO + Vector2i(3, 0))
	var agressivo := await criarMob(LIMO_VERMELHO, CAMPO + Vector2i(-5, 0))
	await acao('attack')
	checa(selecionado() == mobDe(agressivo.id), 'o agressivo vem antes do passivo mais perto')
	checa(await ate(func() -> bool: return p1.attackTarget() == agressivo), 'e o ataque começa')
	await clique(doTile(p1.cell + Vector2i(0, 1)))
	await resposta()
	checa(p1.attackTarget() == null, 'o clique no chão para o ataque na hora')
	await tecla(KEY_ESCAPE)

	# andar pelas ações, mesmo sem sair do alcance, e atacar segurando
	await levar(CAMPO)
	var colado := await criarMob(VERME, CAMPO + Vector2i(1, 0))
	await cliqueNo(mobDe(colado.id), MOUSE_BUTTON_RIGHT)
	await ate(func() -> bool: return p1.attackTarget() == colado)
	Input.action_press('move_up')
	await quadros(3)
	checa(p1.attackTarget() == null and Map.distance(p1.cell, colado.cell) <= 1, 'andar pelas ações para o ataque na hora')
	Input.action_press('attack')
	await quadros(5)
	checa(p1.attackTarget() == null, 'a attack segurada não ataca andando')
	Input.action_release('move_up')
	checa(await ate(func() -> bool: return p1.attackTarget() != null), 'e ataca quando ele para')
	Input.action_release('attack')

	# ir pegar um item também para
	var solto := servidor().makeItem(Item.flecha, 1, p1.cell.x, p1.cell.y + 4)
	await quadros(2)
	await cliqueNo(itemDe(solto))
	await resposta()
	checa(p1.attackTarget() == null, 'o clique no item para o ataque na hora')
	colado.remove()
	await tecla(KEY_ESCAPE)

	# um verme que revida: golpeia o p1
	await levar(CAMPO)
	var revida := await criarMob(VERME, CAMPO + Vector2i(-1, 1))
	textos.clear()
	p1.endInvincible()
	var vida := p1.hp
	revida.attackedBy = p1
	revida.set_process(true)
	checa(await ate(func() -> bool: return Array(textos).any(func(t: String) -> bool: return t.is_valid_int() or t in ['errou', 'desviou']), 15.0),
			'o golpe do monstro mostra o número %s' % [textos])
	revida.set_process(false)
	checa(p1.hp == vida or mostra('StatusBars', 'Vida %s/' % GladeNumber.text(p1.hp)), 'a barra acompanha a vida (%d)' % p1.hp)
	await acao('attack')
	checa(selecionado() == mobDe(revida.id), 'quem golpeou o p1 vem antes do agressivo')
	perto.set_process(false)
	await limparMobs()
	await tecla(KEY_ESCAPE)


func _itens() -> void:
	print('== Itens no chão ==')
	await levar(CAMPO)
	# o que os vermes do combate largaram
	for solto: int in servidor().floorItems.keys(): servidor().clearFloorItem(solto)
	var antes: int = p1.items.get(Item.flecha, 0)
	textos.clear()
	var id := servidor().makeItem(Item.flecha, 2, CAMPO.x + 4, CAMPO.y)
	await quadros(2)
	checa(itemDe(id) != null, 'o item aparece no chão')
	var fantasma := itemDe(id).get_node_or_null('ghost') as CanvasItem
	checa(fantasma != null and fantasma.z_index > 0 and fantasma.material == TmwGhost.MATERIAL, 'com o fantasma por cima do cenário')
	var doCorpo := cliente.player.avatar.body._ghost as TmwGhost
	checa(doCorpo.is_visible_in_tree() and doCorpo.z_index > 0, 'e o jogador também tem o dele')
	await cliqueNo(itemDe(id))
	checa(await ate(func() -> bool: return p1.items.get(Item.flecha, 0) == antes + 2), 'o clique vai até ele e pega')
	checa(await ate(func() -> bool: return itemDe(id) == null), 'e ele sai do chão')
	checa(Array(textos).any(func(t: String) -> bool: return t.ends_with(' x2')), 'o nome do item sobe %s' % [textos])

	# a tecla pega em volta; segurada, um atrás do outro
	await levar(CAMPO)
	for i in 3: servidor().makeItem(Item.flecha, 1, p1.cell.x, p1.cell.y)
	await quadros(2)
	await acao('pickup')
	checa(p1.items[Item.flecha] == antes + 3, 'a ação pickup pega um')
	Input.action_press('pickup')
	await quadros(8)
	Input.action_release('pickup')
	checa(p1.items[Item.flecha] == antes + 5, 'segurada, pega os outros (%d)' % p1.items[Item.flecha])

	# Shift + clique: todos em volta
	for d: int in [3, 6]: id = servidor().makeItem(Item.flecha, 1, CAMPO.x + d, CAMPO.y)
	await quadros(2)
	await cliqueNo(itemDe(id), MOUSE_BUTTON_LEFT, true)
	checa(await ate(func() -> bool: return p1.items[Item.flecha] == antes + 7, 10.0), 'Shift + clique pega todos em volta')
	id = servidor().makeItem(Item.flecha, 1, CAMPO.x + 2, CAMPO.y + 2)
	checa(await ate(func() -> bool: return p1.items[Item.flecha] == antes + 8, 10.0), 'e espera os que caem depois')
	await tecla(KEY_ESCAPE)

	# o item de outro jogador, na vez dele
	var outro := PlayerServer.new()
	outro.name = 'outro'
	outro.cell = CAMPO
	servidor().add_child(outro)
	textos.clear()
	await levar(CAMPO)
	id = servidor().addFloorItem(Item.flecha, 1, CAMPO, [outro, null, null] as Array[PlayerServer])
	await quadros(2)
	Input.action_press('pickup')
	await acao('pickup')
	await quadros(10)
	Input.action_release('pickup')
	# os avisos saem um a um (TmwWorld.NOTICE_INTERVAL): os da coleta anterior vêm antes
	await ate(func() -> bool: return 'O item é de outra pessoa.' in textos, 8.0)
	var recusas := Array(textos).count('O item é de outra pessoa.')
	checa(p1.items[Item.flecha] == antes + 8 and recusas > 0, 'o item de outro não vem, e avisa')
	checa(recusas <= 2, 'segurada, a tecla não repete o pedido recusado (%d avisos)' % recusas)
	servidor().clearFloorItem(id)
	outro.queue_free()
	await quadros(2)


func _inventario() -> void:
	print('== Inventário ==')
	var painel := da('Inventory') as Control
	var lista := painel.find_children('*', 'ItemList', true, false)[0] as ItemList
	await tecla(KEY_F3)
	checa(not painel.visible, 'a tecla F3 esconde')
	await tecla(KEY_F3)
	checa(painel.visible, 'e mostra')
	await _dica(lista)
	_clicarItem(lista, Item.adaga)
	await quadros(2)
	checa(p1.isEquipped(Item.adaga), 'o clique equipa a adaga')
	checa('[E]' in lista.get_item_text(_linha(lista, Item.adaga)), 'ela fica marcada na lista')
	checa(cliente.player.avatar._items.values().has(Item.adaga), 'e vai para a camada do jogador')
	_clicarItem(lista, Item.adaga)
	checa(await ate(func() -> bool: return not p1.isEquipped(Item.adaga), 1.0), 'o clique de novo tira')
	_clicarItem(lista, Item.saiaAlgodao)
	await quadros(2)
	checa(not p1.isEquipped(Item.saiaAlgodao), 'o servidor recusa a saia (feminina)')

	var flechas: int = p1.items[Item.flecha]
	var noChao := servidor().floorItems.size()
	_clicarItem(lista, Item.flecha, MOUSE_BUTTON_RIGHT)
	await quadros(2)
	checa(p1.items[Item.flecha] == flechas - 1 and servidor().floorItems.size() == noChao + 1, 'o botão direito larga um no chão')
	_clicarItem(lista, Item.croconut)
	checa(await ate(func() -> bool: return box.visible, 1.0), 'o clique usa o croconut, que conversa')
	await _terminarConversa()


## A dica flutuante do item embaixo do mouse.
func _dica(lista: ItemList) -> void:
	var achar := func() -> Array[Node]: return lista.find_children('*', 'GladeItemTip', true, false)
	var meioDaAdaga := lista.get_item_rect(_linha(lista, Item.adaga)).get_center()
	var rolagem := lista.get_v_scroll_bar()
	# a linha pode estar abaixo do que a lista mostra
	rolagem.value = maxf(meioDaAdaga.y - lista.size.y / 2, 0)
	await mouse(lista.get_global_transform() * (meioDaAdaga - Vector2(0, rolagem.value)))
	checa(await ate(func() -> bool: return not achar.call().is_empty(), 2.0), 'o mouse na adaga abre a dica dela')
	if achar.call().is_empty(): return
	var textos: Array = achar.call()[0].find_children('*', 'Label', true, false).map(func(l: Label) -> String: return l.text)
	checa(textos[0] == GladeContent.items.displayNameOf(Item.adaga) and 'Arma de uma mão' in textos
		and 'Ataque: +15\nAlcance: 1' in textos and 'Peso: 100 g' in textos, 'com o nome, o tipo, os efeitos e o peso: %s' % [textos])
	_aoLado(lista, Item.adaga, achar.call()[0], 'à esquerda do inventário')
	await mouse(Vector2.ZERO)
	await ate(func() -> bool: return achar.call().is_empty(), 1.0)
	var barra := lista.get_v_scroll_bar()
	barra.value = barra.max_value
	checa(barra.value > 0, 'a lista do inventário rola')
	await mouse(lista.get_global_rect().get_center())
	if await ate(func() -> bool: return not achar.call().is_empty(), 2.0):
		var meio := lista.get_item_at_position(lista.size / 2, true)
		_aoLado(lista, lista.get_item_metadata(meio), achar.call()[0], 'à esquerda com a lista rolada')
	else:
		checa(false, 'a dica abre com a lista rolada')
	await mouse(Vector2.ZERO)
	barra.value = 0


## A [param dica] fica à esquerda da janela da lista, na altura da linha do item.
func _aoLado(lista: ItemList, item: int, dica: GladeItemTip, onde: String) -> void:
	var popup := Rect2(dica.get_window().position, dica.get_window().size)
	var janela := (lista.owner as Control).get_global_rect()
	var linha := lista.global_position.y + lista.get_item_rect(_linha(lista, item)).position.y - lista.get_v_scroll_bar().value
	var topo := minf(linha, tela.size.y - popup.size.y)
	checa(popup.end.x <= janela.position.x and popup.end.x > janela.position.x - 10 and absf(popup.position.y - topo) <= 1.0,
		'a dica fica %s, na altura do item: %s, janela %s, linha %s' % [onde, popup, janela, linha])


func _loja() -> void:
	print('== Loja ==')
	await levar(Vector2i(70, 40))
	var loja := da('Shop') as Control
	var lista := loja.find_children('*', 'ItemList', true, false)[0] as ItemList
	var botao := func(nome: String) -> Button: return loja.find_child(nome, true, false)
	await cliqueNo(npcDe('nestor'))
	checa(await ate(func() -> bool: return loja.visible and p1.shop != null), 'o clique no Nestor abre a loja dele')
	checa(await ate(livre), 'e o jogador fica livre')
	p1.addItem(Item.gold, 100)
	var ouro: int = p1.items[Item.gold]
	var bebidas: int = p1.items.get(Item.bebidaCactus, 0)
	var dicas := func() -> Array[Node]: return lista.find_children('*', 'GladeItemTip', true, false)
	await quadros(2)
	await mouse(lista.get_global_transform() * lista.get_item_rect(_linha(lista, Item.bebidaCactus)).get_center())
	if await ate(func() -> bool: return not dicas.call().is_empty(), 2.0):
		_aoLado(lista, Item.bebidaCactus, dicas.call()[0], 'à esquerda da loja')
	else:
		checa(false, 'o mouse na bebida abre a dica dela na loja')
	await mouse(Vector2.ZERO)
	lista.item_selected.emit(_linha(lista, Item.bebidaCactus))
	(botao.call('more') as Button).pressed.emit()
	(botao.call('action') as Button).pressed.emit()
	await resposta()
	checa(p1.items.get(Item.bebidaCactus, 0) == bebidas + 2 and p1.items[Item.gold] == ouro - 100, 'compra 2 Bebidas de Cactus por 100')
	(loja.find_children('*', 'TabBar', true, false)[0] as TabBar).current_tab = 1
	lista.item_selected.emit(_linha(lista, Item.bebidaCactus))
	(botao.call('more') as Button).pressed.emit()
	(botao.call('action') as Button).pressed.emit()
	await resposta()
	checa(p1.items.get(Item.bebidaCactus, 0) == bebidas and p1.items[Item.gold] == ouro - 50, 'e as vende por 50')
	await tecla(KEY_ESCAPE)
	await resposta()
	checa(not loja.visible and p1.shop == null, 'o Esc fecha a loja')


func _linha(lista: ItemList, item: int) -> int:
	for i in lista.item_count:
		if lista.get_item_metadata(i) == item: return i
	return -1


## O esquerdo age ao soltar (apertar e mover arrasta o item).
func _clicarItem(lista: ItemList, item: int, botao := MOUSE_BUTTON_LEFT) -> void:
	lista.item_clicked.emit(_linha(lista, item), Vector2.ZERO, botao)
	var soltar := InputEventMouseButton.new()
	soltar.button_index = botao
	lista.gui_input.emit(soltar)


func _avisos() -> void:
	print('== Avisos ==')
	textos.clear()
	p1.message('Olá!')
	await resposta()
	checa('Olá!' in textos, 'o message sobe do jogador')
	p1.getExp(p1.nextBaseExp() - p1.baseExp)
	await quadros(2)
	checa(await ate(func() -> bool: return 'nível 51!' in textos, 8.0) and mostra('StatusBars', 'Nível 51'), 'o nível novo aparece')
	var fred := npcDe('fred')
	servidor().disableNpc('fred')
	await resposta()
	checa(not fred.visible, 'o NPC desligado some')
	servidor().enableNpc('fred')
	await resposta()
	checa(fred.visible, 'e volta')


func _atributos() -> void:
	print('== Atributos ==')
	var painel := da('Stats') as Control
	checa(not painel.visible, 'a janela dos atributos começa escondida')
	await tecla(KEY_F2)
	checa(painel.visible, 'a tecla F2 mostra')
	checa(mostra('Stats', '%d pontos para gastar' % p1.statusPoint), 'com os %d pontos do p1' % p1.statusPoint)
	var mais := painel.find_child('STR', true, false) as Button
	var forca := p1.strength
	var pontos := p1.statusPoint
	var custo := p1.statusUpCost(PlayerServer.Param.STR)
	await clique(mais.get_global_rect().get_center())
	await quadros(2)
	checa(p1.strength == forca + 1 and p1.statusPoint == pontos - custo, 'o + sobe a força (%d → %d) e paga %d' % [forca, p1.strength, custo])
	checa(mostra('Stats', '%d pontos para gastar' % p1.statusPoint), 'e a janela mostra os pontos que sobraram')
	p1.statusPoint = 0
	await quadros(1)
	checa(mais.disabled, 'sem pontos, o + desliga')
	p1.statusPoint = pontos
	p1.strength = PlayerServer.MAX_PARAMETER
	await quadros(1)
	checa(mais.disabled and mostra('Stats', 'máx.'), 'no máximo também, e mostra "máx."')
	p1.strength = forca
	await tecla(KEY_F2)
	checa(not painel.visible, 'e o F2 esconde')


## Pelos atalhos: o #lum do Veterano (lum 3) nele mesmo, e o #versi no monstro
## selecionado (o jogador se vê como ele), com os avisos de quando não saem.
func _magia() -> void:
	print('== Magia ==')
	p1.hp = p1.maxHp / 2
	p1.sp = p1.maxSp
	await tecla(KEY_E)
	checa(p1.hp == p1.maxHp and p1.sp == p1.maxSp - p1.maxSp / 3,
		'o E cura com o #lum (vida %d/%d, mana %d/%d)' % [p1.hp, p1.maxHp, p1.sp, p1.maxSp])
	checa(mostra('StatusBars', 'Vida %s/%s' % [GladeNumber.text(p1.hp), GladeNumber.text(p1.maxHp)]), 'as barras mostram a cura')
	p1.hp = 1
	textos.clear()
	await tecla(KEY_E)
	await tecla(KEY_E)
	checa(p1.hp == 1 and Array(textos) == ['Ainda recarregando.', 'Ainda recarregando.'], 'de novo, antes da recarga: só o aviso %s' % [textos])
	checa(_avisosNaTela('Ainda recarregando.') == 1, 'e o novo substitui o anterior')

	p1.delItem(Item.grimoriumVerde)
	await tecla(KEY_E)
	checa(textos[-1] == 'Falta: ' + GladeContent.items.displayNameOf(Item.grimoriumVerde), 'sem o grimório, diz qual item falta: %s' % textos[-1])
	p1.addItem(Item.grimoriumVerde)

	# o #versi no monstro selecionado, e o jogador se vê como ele
	p1.hp = p1.maxHp
	p1.sp = p1.maxSp
	p1.castUntil = 0
	p1.setSkill(Enums.Skill.versipellis, 1)
	await levar(CAMPO)
	# o item no chão (a flecha largada antes) pegaria o Shift + clique
	for solto: int in servidor().floorItems.keys(): servidor().clearFloorItem(solto)
	var mob := await criarMob(VERME, CAMPO + Vector2i(1, 0))
	cliente.shortcuts.setSpell(9, '#versi')
	textos.clear()
	await tecla(KEY_R)
	checa(p1.transformMob == 0 and 'Selecione um monstro.' in textos, 'o #versi no R sem monstro selecionado pede um %s' % [textos])
	var longe := await criarMob(VERME, CAMPO + Vector2i(5, 0))
	cliente.control.select(mobDe(longe.id).model)
	await tecla(KEY_R)
	checa(p1.transformMob == 0 and 'Longe demais.' in textos, 'no de longe, avisa, mesmo com outro perto %s' % [textos])
	await cliqueNo(mobDe(mob.id), MOUSE_BUTTON_LEFT, true)
	await tecla(KEY_R)
	cliente.shortcuts.clearSlot(9)
	var jogador := cliente.player.avatar
	var sprite: String = TmwMob.infoOf(VERME).sprites[0][0]
	checa(p1.transformMob == VERME and jogador.form == VERME, 'no Verme selecionado: a forma dele')
	checa(not jogador.body.visible and not jogador.hair.visible
		and jogador.get_children().any(func(n: Node) -> bool: return n is TmwSprite and n.visible and n.xmlPath == sprite),
		'o jogador aparece com o sprite do Verme, sem o corpo e o cabelo')
	p1.monTransformEnd()
	await quadros(2)
	checa(jogador.form == 0 and jogador.body.visible
		and not jogador.get_children().any(func(n: Node) -> bool: return n is TmwSprite and n.xmlPath == sprite and not n.is_queued_for_deletion()),
		'no fim da forma, volta o corpo e o Verme sai')
	await tecla(KEY_ESCAPE)
	await limparMobs()


func _skills() -> void:
	print('== Skills ==')
	var painel := da('Skills') as GladeSkillWindow
	var lista := painel.find_child('list') as ItemList
	var linhas := func() -> Array: return range(lista.item_count).map(func(i: int) -> String: return lista.get_item_text(i))
	p1.setSkill(Enums.Skill.versipellis, 0) # a do _magia
	checa(not painel.visible, 'a janela das skills começa escondida')
	await tecla(KEY_F5)
	await quadros(2)
	checa(painel.visible, 'a tecla F5 mostra')
	checa(linhas.call() == ['Emoticons (nível 1)', 'Negociação (nível 1)', 'Druida / Druidesa (nível 1)', 'Lum (nível 3)  #lum'],
		'com as skills do Veterano, e a palavra da magia: %s' % [linhas.call()])
	var lum := lista.item_count - 1
	var dica := lista.get_item_tooltip(lum)
	checa('Mana: %d' % (p1.maxSp / 3) in dica and 'Recarga: 20 s' in dica and 'Alcance: 6' in dica and 'Alvo: um jogador' in dica
		and 'Precisa ter: Grimorium Verde' in dica and 'Gasta' not in dica,
		'a dica do #lum tem os números do servidor e o item: %s' % dica.replace('\n', ' | '))

	p1.hp = p1.maxHp / 2
	p1.sp = p1.maxSp
	p1.castUntil = 0
	await clique(lista.get_global_transform() * lista.get_item_rect(lum).get_center())
	await quadros(2)
	checa(p1.hp == p1.maxHp, 'o clique no Lum lança o #lum')
	p1.sp = 0
	await quadros(1)
	checa(lista.get_item_icon_modulate(lum) == GladeSkillWindow.NO_MANA_COLOR and lista.get_item_icon_modulate(0) == Color.WHITE,
		'sem mana, a magia apaga, e as outras skills não')
	p1.sp = p1.maxSp
	var espaco := cliente.shortcuts.find_children('*', 'GladeShortcutSlot', true, false)[9] as Control
	var mana := p1.sp
	p1.castUntil = 0
	await arrastar(lista.get_global_transform() * lista.get_item_rect(0).get_center(), espaco.get_global_rect().get_center())
	checa(cliente.shortcuts.shortcuts[9].is_empty(), 'a skill sem magia não se arrasta')
	await arrastar(lista.get_global_transform() * lista.get_item_rect(lum).get_center(), espaco.get_global_rect().get_center())
	checa(cliente.shortcuts.shortcuts[9].get('spell') == '#lum' and p1.sp == mana, 'o Lum arrastado até a barra fica no espaço, sem ser lançado')
	cliente.shortcuts.clearSlot(9)

	p1.setSkill(Enums.Skill.versipellis, 1)
	await quadros(3)
	checa(lista.item_count == 5 and linhas.call()[4] == 'Versipellis (nível 1)  #versi', 'a skill nova aparece com a magia')
	await _versi(lista)
	p1.setSkill(Enums.Skill.versipellis, 0)
	await quadros(3)
	checa(lista.item_count == 4 and not cliente.session.spells.has('#versi'), 'e some quando sai')
	await tecla(KEY_F5)
	checa(not painel.visible, 'e o F5 esconde')


## O #versi pela janela, no monstro selecionado.
func _versi(lista: ItemList) -> void:
	var versi := lista.item_count - 1
	checa('Alvo: o monstro selecionado' in lista.get_item_tooltip(versi), 'a dica do #versi pede o monstro selecionado')
	var lugar := lista.get_global_transform() * lista.get_item_rect(versi).get_center()
	p1.sp = p1.maxSp
	p1.castUntil = 0
	cliente.control.select(null)
	await clique(lugar)
	await quadros(2)
	checa(p1.transformMob == 0 and p1.sp == p1.maxSp, 'o clique no #versi sem monstro selecionado: nada')
	var tile := p1.cell
	var alvo := await criarMob(VERME, tile + Vector2i(0, 1))
	cliente.control.select(mobDe(alvo.id).model)
	await clique(lugar)
	await quadros(2)
	checa(p1.transformMob == VERME, 'com o Verme selecionado: a forma dele')
	p1.monTransformEnd()
	p1.castUntil = 0
	p1.sp = p1.maxSp
	p1.hp = p1.maxHp / 2
	cliente.control.castSpell('#lum')
	await resposta()
	checa(p1.hp == p1.maxHp, 'com o monstro selecionado, o #lum continua no próprio jogador')
	p1.castUntil = 0
	await limparMobs()


func _atalhos() -> void:
	print('== Atalhos ==')
	var barra := cliente.shortcuts
	var espacos := barra.find_children('*', 'GladeShortcutSlot', true, false)
	var tecla1 := espacos[0].find_child('key') as Label
	var teclaE := espacos[8].find_child('key') as Label
	checa(espacos.size() == 12 and tecla1.text == '1' and teclaE.text == 'E', 'a barra tem 12 espaços, do 1 ao 8 e do E ao Y')
	checa(barra.shortcuts[0].get('item') == Item.croconut and barra.shortcuts[8].get('spell') == '#lum', 'quem não tinha atalhos começa com o croconut e o #lum')
	await mouse((espacos[0] as Control).get_global_rect().get_center())
	checa(await ate(func() -> bool: return not espacos[0].find_children('*', 'GladeItemTip', true, false).is_empty(), 2.0), 'o mouse no croconut abre a dica do item')
	await mouse(Vector2.ZERO)

	checa(espacos[8].icon == GladeContent.skills.iconOf(Enums.Skill.lum) and espacos[8].text == '', 'o #lum aparece com o ícone da skill')
	p1.sp = 0
	await quadros(1)
	var apagado: Color = espacos[8].get_theme_color('icon_normal_color')
	p1.sp = p1.maxSp
	await quadros(1)
	checa(apagado != Color.WHITE and espacos[8].get_theme_color('icon_normal_color') == Color.WHITE, 'apagado sem mana, e aceso com ela')

	p1.hp = p1.maxHp / 2
	p1.sp = p1.maxSp
	p1.castUntil = 0
	await tecla(KEY_E)
	await quadros(2)
	checa(p1.hp == p1.maxHp, 'o E lança o #lum')
	checa(cliente.session.castTimeLeft() > 0 and (espacos[8].find_child('recharge') as Control).visible, 'e o espaço mostra a recarga')

	var lugares := func(g: int) -> Array:
		return espacos.slice(g, g + 4).map(func(e: Control) -> Vector2: return e.global_position - (espacos[g] as Control).global_position)
	var linhas := cliente.chat.find_child('lines') as Control
	var emFila := [Vector2(0, 0), Vector2(46, 0), Vector2(92, 0), Vector2(138, 0)]
	checa([0, 4, 8].all(func(g: int) -> bool: return lugares.call(g) == emFila) and barra.size == Vector2(570, 44), 'no teclado, cada grupo é uma fila %s' % barra.size)
	await botaoControle(JOY_BUTTON_DPAD_LEFT)
	checa(await ate(func() -> bool: return box.visible, 2.0), 'o direcional para a esquerda usa o croconut (1), que conversa')
	await _terminarConversa()
	var emCruz := [Vector2(0, 0), Vector2(46, -23), Vector2(92, 0), Vector2(46, 23)]
	var nomes := espacos.map(func(e: Node) -> String: return (e.find_child('key') as Label).text)
	checa([0, 4, 8].all(func(g: int) -> bool: return lugares.call(g) == emCruz)
			and nomes == ['←', '↑', '→', '↓', 'LT←', 'LT↑', 'LT→', 'LT↓', 'LTX', 'LTY', 'LTB', 'LTA'], 'no controle, cada grupo é uma cruz, como os botões %s' % [nomes])
	checa(tela.get_visible_rect().encloses(barra.get_global_rect()) and linhas.get_global_rect().end.y <= barra.global_position.y, 'a barra cabe na tela, e o chat passa acima dela %s' % barra.get_global_rect())
	await clique((espacos[7] as Control).get_global_rect().get_center())
	await quadros(2)
	checa(lugares.call(4) == emCruz, 'o clique na barra não muda o desenho')
	await tecla(KEY_7)
	await quadros(2)
	checa(lugares.call(4) == emFila and barra.size == Vector2(570, 44) and linhas.get_global_rect().end.y == barra.global_position.y - 8, 'e o teclado volta para a fila %s' % barra.get_global_rect())

	espacos[4]._drop_data(Vector2.ZERO, GladeShortcutSlot.itemDrag(Item.flecha))
	checa(barra.shortcuts[4].get('item') == Item.flecha, 'o item arrastado do inventário fica no espaço')
	Input.action_press('shortcut_layer')
	await botaoControle(JOY_BUTTON_DPAD_LEFT)
	await quadros(2)
	checa(p1.isEquipped(Item.flecha) and not box.visible, 'com o LT, o direcional usa o grupo do 5 (equipa a flecha)')
	await botaoControle(JOY_BUTTON_X)
	await quadros(2)
	checa(p1.attackTarget() == null, 'e o X é o atalho do E, e não o ataque')
	Input.action_release('shortcut_layer')

	await tecla(KEY_5)
	await quadros(2)
	checa(not p1.isEquipped(Item.flecha), 'o 5 tira a flecha')
	await tecla(KEY_5)
	p1.scStart(Enums.Effect.atkPot, 3000, 1)
	await quadros(2)
	checa((espacos[4].find_child('effectBack') as Control).visible, 'o efeito que começa logo depois do uso aparece no espaço')

	espacos[5]._drop_data(Vector2.ZERO, espacos[4].dragData)
	checa(barra.shortcuts[5].get('item') == Item.flecha and barra.shortcuts[4].is_empty(), 'arrastar de um espaço a outro troca os dois')
	await clique((espacos[5] as Control).get_global_rect().get_center(), MOUSE_BUTTON_RIGHT)
	await quadros(2)
	checa(barra.shortcuts[5].is_empty(), 'o botão direito tira o atalho')
	p1.unequip(Item.flecha)


## Arrasta com o botão esquerdo, de um ponto da tela a outro.
func arrastar(de: Vector2, ate_: Vector2) -> void:
	for passo: Array in [[de, true], [de.lerp(ate_, 0.5), null], [ate_, null], [ate_, false]]:
		var evento: InputEventMouse
		if passo[1] == null:
			evento = InputEventMouseMotion.new()
			evento.relative = (ate_ - de) / 2.0
			evento.button_mask = MOUSE_BUTTON_MASK_LEFT
		else:
			evento = InputEventMouseButton.new()
			evento.button_index = MOUSE_BUTTON_LEFT
			evento.pressed = passo[1]
		evento.position = passo[0]
		evento.global_position = passo[0]
		tela.push_input(evento, true)
		await quadros(1)


## Aperta e solta o botão do controle.
func botaoControle(botao: JoyButton) -> void:
	for apertado: bool in [true, false]:
		var b := InputEventJoypadButton.new()
		b.button_index = botao
		b.pressed = apertado
		tela.push_input(b, true)
		await quadros(1)


## O servidor e a janela juntos; o resto está na testeChat e na testeSemServidor.
func _chat() -> void:
	print('== Chat ==')
	var conversas := cliente.chat._logs
	cliente.chat.send('oi')
	checa(await ate(func() -> bool: return not conversas[''].is_empty()) and conversas[''][-1].sender == p1.playerName, 'a própria fala volta para a aba')
	cliente.chat.send('/w Sumido oi')
	checa(await ate(func() -> bool: return not conversas.get('@Sumido', []).is_empty()) and conversas['@Sumido'][-1].sender == '', 'e a que não saiu avisa')
	checa('#world' in conversas, 'a aba do #world vem do servidor')
	cliente.chat._input.clear()


func _morte() -> void:
	print('== Morte ==')
	await levar(CAMPO)
	await clique(doTile(CAMPO + Vector2i(6, 0)))
	await quadros(5)
	p1.takeDamage(99999)
	await quadros(2)
	var aviso := da('DeathNotice') as Control
	checa(aviso.visible and cliente.player.avatar.dead, 'o jogador deita e o aviso aparece')
	var onde := p1.cell
	await clique(doTile(CAMPO + Vector2i(-4, 0)))
	await segundos(0.4)
	checa(p1.cell == onde, 'morto, não anda')
	await acao('ui_accept')
	checa(not p1.isDead() and not aviso.visible and not cliente.player.avatar.dead, 'o botão Reviver (pelo ui_accept) revive')
	checa(p1.hp < p1.maxHp and mostra('StatusBars', 'Vida %s/' % GladeNumber.text(p1.hp)), 'com metade da vida')
	checa(await ate(func() -> bool: return mapaNaTela() == '007-4'), 'e leva ao hospital (%s)' % mapaNaTela())
	await segundos(0.5)
	checa(cliente.map.cellAt(cliente.player.position) == p1.cell, 'no tile do ponto de retorno %s' % p1.cell)


func _warp() -> void:
	print('== Warp ==')
	checa(npcDe('fred') == null and not seres('TmwNpc').is_empty(), 'os NPCs são os do 007-4')
	await levar(Vector2i(100, 29))
	await clique(doTile(Vector2i(100, 32)))
	checa(await ate(func() -> bool: return servidor().name == '007'), 'andar até a porta leva ao 007')
	checa(await ate(func() -> bool: return mapaNaTela() == '007'), 'a tela troca de mapa')
	await segundos(0.5)
	checa(cliente.map.cellAt(cliente.player.position) == p1.cell, 'o jogador sai no tile do warp %s' % p1.cell)
	checa(npcDe('fred') != null, 'os NPCs do 007 voltam')
	var aqui := p1.cell
	await clique(doTile(aqui + Vector2i(0, 4)))
	checa(await ate(func() -> bool: return p1.cell != aqui), 'e ele anda no mapa novo')
