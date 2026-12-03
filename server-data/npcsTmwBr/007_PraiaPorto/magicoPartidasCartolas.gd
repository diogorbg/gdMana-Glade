class_name NPC_CartolaPartidas extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/magico_cartolas.conf"
# TMW-BR (eAthena), 007.gat,52..64,78 (Praia do Porto), "Nº 1" a "Nº 7" e
# "Nº 1#puft" a "Nº 7#puft".
# Autor:
#    Diogo_RBG - http://diogorbg.blogspot.com/ (21/09/2010)
# Descrição:
#    GUARDADO, fora das cenas (ver magicoPartidas.gd).
#    As cartolas do jogo da Cartola Mágica (ver NPC_MirajPartidas). Um
#    script só para as 14: o nó escolhe o número e se é a cartola "puft"
#    (a fumaça que fica no lugar da cartola tirada). Os nós se chamam
#    "cartola<numero>" e "cartola<numero>Puft".

@export_range(1, 7) var numero := 1
@export var puft := false

func _onTalk():
	if puft:
		narrator('...')
		return

	# cartolaSel
	if player.temp.get('CARTOLA_partida', 0) != NPC_MirajPartidas.partida:
		dialog('Miraj, o mágico: Você não pode tirar esta cartola. Não é a sua vez de jogar.')
		return
	if NPC_MirajPartidas.cartola > 7:
		setTextVars({'lider': NPC_MirajPartidas.lider})
		dialog('Miraj, o mágico: Tenha calma! Por decisão do líder a partida ainda não foi iniciada.')
		narrator("Líder da partida: '{lider}'")
		return

	#misceffect(300)
	map.disableNpc('cartola%d' % numero)
	map.enableNpc('cartola%dPuft' % numero)
	dialog('Miraj, o mágico: Abracadabra... simsalabim... coelho apareça apara mim!')
	player.temp['CARTOLA_partida'] = 0
	if NPC_MirajPartidas.cartola == numero: # _vitoria
		player.temp['CARTOLA_numVit'] = player.temp.get('CARTOLA_numVit', 0) + 1
		NPC_MirajPartidas.nomeVencedor = player.playerName
	#initnpctimer

# descobrir o comportamento destas funções
##fixme: o gdMana ainda não tem timer de NPC (initnpctimer/OnTimer): estas funções não são chamadas.

## OnTimer3700 (cartolaSumorar): sai o coelho, se era a cartola sorteada, ou a fumaça.
func _onTimer3700():
	if NPC_MirajPartidas.cartola == numero: NPC_MirajPartidas.ganhador = NPC_MirajPartidas.nomeVencedor
	var x := 50 + 2 * numero
	if NPC_MirajPartidas.cartola == numero: map.monster(x, 78, 1322, 1, Callable(map.getNpc('miraj'), &'_onKill'))
	else: map.monster(x, 78, 1323, 1, Callable(map.getNpc('miraj'), &'_onKill'))

## OnTimer4500
func _onTimer4500():
	#stopnpctimer
	map.disableNpc('cartola%dPuft' % numero)
