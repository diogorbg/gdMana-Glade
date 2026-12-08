extends Node

## Simula conversas com os NPCs de um mapa, sem cena de teste própria.
## Uso (a partir da raiz do projeto):
##   godot --headless --path . res://.claude/skills/portar-npc/simular.tscn -- \
##     <mapa.tscn> npc=camelia escolhas=0,1 quests=bauCamelia:3 npc=bau ...
## Cada `npc=` começa uma simulação, com um jogador novo. Chaves:
##   npc=id         nome do nó ScriptNode
##   escolhas=0,1   índices das opções mostradas, em ordem
##   quests=x:1     estado das quests (nomes do Enums.Quest)
##   horas=x:3600   segundos desde a hora guardada na quest (setQuestTime)
##   itens=x:1      inventário (nomes do Enums.Item)
##   skills=x:1     nível das skills (nomes do Enums.Skill)
##   atributos=INT:20,VIT:30  atributos base (STR, AGI, VIT, INT, DEX, LUK)
##   nivel=20       nível do personagem
##   sexo=m         f (padrão) ou m
##   lang=en        idioma do jogador (padrão: pt_BR)
##   toque          pelo toque (_onTouch), e não pelo clique
##   repete         mantém o jogador da simulação anterior
## Sai com 1 se alguma simulação falhar.

var map: Map
var player: PlayerServer
var falhas := PackedStringArray()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not args[1].begins_with('npc='):
		_erro('uso: -- <mapa.tscn> npc=<id> [escolhas=0,1] [quests=x:1] ...')
		get_tree().quit(1)
		return
	var cena := load(args[0]) as PackedScene
	map = cena.instantiate() as Map if cena else null
	if not map:
		_erro('a cena não é um Map: %s' % args[0])
		get_tree().quit(1)
		return
	add_child(map)

	var pedidos: Array[Dictionary] = []
	for arg in args.slice(1):
		var chave := arg.get_slice('=', 0)
		if chave == 'npc': pedidos.append({})
		pedidos[-1][chave] = arg.substr(chave.length() + 1)
	for pedido in pedidos: await _simular(pedido)

	if falhas: _erro('%d de %d falharam:\n  %s' % [falhas.size(), pedidos.size(), '\n  '.join(falhas)])
	else: print('%d simulação(ões) ok' % pedidos.size())
	map.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if falhas else 0)

func _simular(pedido: Dictionary) -> void:
	var titulo := ' '.join(pedido.keys().map(_par.bind(pedido)))
	print('\n=== %s ===' % titulo)
	var no := map.get_node_or_null(NodePath(pedido.npc)) as ScriptNode
	if not no:
		_falhou(titulo, 'não há um ScriptNode com esse nome no mapa')
		return
	if not player or 'repete' not in pedido: _novoJogador()
	var erro := _preparar(pedido)
	if erro:
		_falhou(titulo, erro)
		return
	player.cell = Map.cellOf(no.position) # longe, o talkNpc recusa

	var escolhas := []
	for e in String(pedido.get('escolhas', '')).split(',', false): escolhas.append(e.to_int())
	var sim: SimulatedChannel
	if 'toque' in pedido: sim = await player.simulateTouch(pedido.npc, escolhas)
	else: sim = await player.simulate(pedido.npc, escolhas)
	if not sim.ok: _falhou(titulo, sim.error)
	# cancelada, a conversa volta de dentro do jogador: ele ainda não pode ser liberado
	await get_tree().process_frame

func _novoJogador() -> void:
	if player: player.free()
	player = PlayerServer.new()
	player.name = 'simulado'
	player.playerName = 'Jogador'
	player.messaged.connect(_avisou)
	map.add_child(player)

## Devolve o erro ('' = ok).
func _preparar(pedido: Dictionary) -> String:
	const CHAVES := ['npc', 'escolhas', 'quests', 'horas', 'itens', 'skills', 'atributos', 'nivel', 'sexo', 'lang', 'toque', 'repete']
	for chave: String in pedido:
		if chave not in CHAVES: return 'chave desconhecida: %s' % chave
	player.lang = pedido.get('lang', player.lang if 'repete' in pedido else 'pt_BR')
	if 'sexo' in pedido: player.sex = PlayerServer.Sex.MALE if pedido.sexo == 'm' else PlayerServer.Sex.FEMALE
	if 'nivel' in pedido: player.baseLevel = String(pedido.nivel).to_int()
	for par in String(pedido.get('quests', '')).split(',', false):
		var quest := par.get_slice(':', 0)
		if quest not in Enums.Quest: return 'quest desconhecida: %s' % quest
		player.quests[quest] = par.get_slice(':', 1).to_int()
	for par in String(pedido.get('horas', '')).split(',', false):
		var quest := par.get_slice(':', 0)
		if quest not in Enums.Quest: return 'quest desconhecida: %s' % quest
		player.questTimes[quest] = ScriptRes.now() - par.get_slice(':', 1).to_int()
	for par in String(pedido.get('itens', '')).split(',', false):
		var item := par.get_slice(':', 0)
		if item not in Enums.Item: return 'item desconhecido: %s' % item
		player.items[Enums.Item[item]] = par.get_slice(':', 1).to_int()
	for par in String(pedido.get('skills', '')).split(',', false):
		var skill := par.get_slice(':', 0)
		if skill not in Enums.Skill: return 'skill desconhecida: %s' % skill
		player.setSkill(Enums.Skill[skill], par.get_slice(':', 1).to_int())
	for par in String(pedido.get('atributos', '')).split(',', false):
		var param := par.get_slice(':', 0)
		if param not in PlayerServer.Param: return 'atributo desconhecido: %s' % param
		player._setParam(PlayerServer.Param[param], par.get_slice(':', 1).to_int())
	return ''

func _par(chave: String, pedido: Dictionary) -> String:
	return '%s=%s' % [chave, pedido[chave]] if pedido[chave] else chave

func _avisou(texto: String) -> void:
	print('[message] ', texto)

func _falhou(titulo: String, motivo: String) -> void:
	falhas.append('%s: %s' % [titulo, motivo])

func _erro(texto: String) -> void:
	print_rich('[color=red]%s[/color]' % texto)
