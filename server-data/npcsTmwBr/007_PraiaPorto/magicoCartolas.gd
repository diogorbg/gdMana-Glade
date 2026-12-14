class_name NPC_Cartola extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/magico_cartolas.conf"
# TMW-BR (eAthena), 007.gat,56..60,78 (Praia do Porto), "Nº 1" a "Nº 3" e
# "Nº 1#puft" a "Nº 3#puft".
# Autor:
#    Diogo_RBG - http://diogorbg.blogspot.com/ (21/09/2010)
# Descrição:
#    As 3 cartolas da Cartola Mágica simples (ver NPC_Miraj, magico.gd). O
#    jogo é de cada jogador (player.temp['CARTOLA']): todos veem as mesmas
#    cartolas, mas o coelho de cada um está na cartola sorteada para ele.
#    Tirar a cartola não abre a caixa: o Miraj fala sobre a cabeça e, depois,
#    o coelho (ou um rato) pula dela, para a batalha. Enquanto isso, no lugar
#    da cartola fica a "puft" (a fumaça, nos nós "cartola1Puft" a
#    "cartola3Puft"), e ninguém a tira; depois, a cartola volta para a mesa.
#    As cartolas do jogo de partidas estão em magicoPartidasCartolas.gd.

const MIRAJ := 'miraj'
const COELHO := 1322
const RATO := 1323
## Do tirar a cartola até o bicho pular dela (o OnTimer3700 do original).
const ESPERA_MS := 3700
## Do tirar a cartola até a fumaça sair e a cartola voltar (o OnTimer4500).
const FUMACA_MS := 4500

@export_range(1, 3) var numero := 1
@export var puft := false

func _onTalk():
	if puft: return
	if player.temp.get('CARTOLA_premio', false):
		npcTalk('{player}, você já achou o coelho! Venha pegar o seu prêmio comigo.', MIRAJ)
		return
	var coelho: int = player.temp.get('CARTOLA', 0)
	if coelho == 0:
		npcTalk('Ei! Não mexa nas minhas cartolas. Para jogar, me entregue um Bilhete Mágico primeiro.', MIRAJ)
		return

	#misceffect(300)
	_fumaca()
	player.temp['CARTOLA'] = 0
	if coelho == numero:
		# _vitoria
		player.temp['CARTOLA_numVit'] = player.temp.get('CARTOLA_numVit', 0) + 1
		player.temp['CARTOLA_premio'] = true
	npcTalk('Abracadabra... simsalabim... coelho apareça para mim!', MIRAJ)
	# sem await: a conversa acaba aqui, e o jogador fica livre até o bicho pular
	@warning_ignore("missing_await")
	_soltar(coelho)

## Troca a cartola pela fumaça. A volta é um timer que chama o mapa, e não um
## sleep: com ele, a cartola sumiria de vez se o jogador saísse do jogo.
func _fumaca():
	var cartola := 'cartola%d' % numero
	map.disableNpc(cartola)
	map.enableNpc(cartola + 'Puft')
	var timer := (Engine.get_main_loop() as SceneTree).create_timer(FUMACA_MS / 1000.0)
	timer.timeout.connect(map.disableNpc.bind(cartola + 'Puft'))
	timer.timeout.connect(map.enableNpc.bind(cartola))

## O cartolaSumorar: o bicho pula da cartola. O anterior dela some antes,
## para não acumularem.
func _soltar(coelho: int):
	await sleep(ESPERA_MS)
	# o tile desta cartola (no original, o getarg da cartolaSumorar)
	var x := 54 + 2 * numero
	map.killMonster(_onSolto)
	map.monster(x, 78, COELHO if coelho == numero else RATO, 1, _onSolto)
	if coelho == numero:
		npcTalk('Parabéns, {player}! Venha falar comigo para receber o grande prêmio. \\o/', MIRAJ)
	else:
		npcTalk('Que pena, {player}! Era só um rato. O coelho estava na cartola Nº %d.' % coelho, MIRAJ)

## O evento dos bichos desta cartola (o Mágico::_onKill do original): não faz
## nada; serve para o killMonster achá-los.
func _onSolto(_mob: Mob):
	pass
