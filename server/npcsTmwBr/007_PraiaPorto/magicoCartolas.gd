class_name NPC_Cartola extends NpcBase

# "res://server/npcsTmwBr/007_PraiaPorto/magico_cartolas.conf"
# TMW-BR (eAthena), 007.gat,56..60,78 (Praia do Porto), "Nº 1" a "Nº 3".
# Autor:
#    Diogo_RBG - http://diogorbg.blogspot.com/ (21/09/2010)
# Descrição:
#    As 3 cartolas da Cartola Mágica simples (ver NPC_Miraj, magico.gd). O
#    jogo é de cada jogador (player.temp['CARTOLA']): todos veem as mesmas
#    cartolas, mas o coelho de cada um está na cartola sorteada para ele.
#    As cartolas do jogo de partidas estão em magicoPartidasCartolas.gd.

@export_range(1, 3) var numero := 1

func _onTalk():
	if player.temp.get('CARTOLA_premio', false):
		dialog('Miraj, o mágico: Você já achou o coelho! Venha pegar o seu prêmio comigo.')
		return
	var coelho: int = player.temp.get('CARTOLA', 0)
	if coelho == 0:
		dialog('Miraj, o mágico: Ei! Não mexa nas minhas cartolas. Para jogar, me entregue um [Bilhete Mágico] primeiro.')
		return

	#misceffect(300)
	player.temp['CARTOLA'] = 0
	dialog('Miraj, o mágico: Abracadabra... simsalabim... coelho apareça para mim!')
	if coelho == numero:
		# _vitoria
		player.temp['CARTOLA_numVit'] = player.temp.get('CARTOLA_numVit', 0) + 1
		player.temp['CARTOLA_premio'] = true
		#monster("007", x, 78, "", 1322, 1, "Mágico::_onKill") # o Coelho
		narrator('Você tira a cartola e... um coelho pula lá de dentro!')
		dialog('Miraj, o mágico: Parabéns! Venha falar comigo para receber o grande prêmio. \\o/')
	else:
		#monster("007", x, 78, "", 1323, 1, "Mágico::_onKill") # o Rato
		narrator('Você tira a cartola e... só sai um rato. O coelho estava na cartola Nº %d.' % coelho)
		dialog('Miraj, o mágico: Que pena! Quem sabe da próxima vez. =)')
