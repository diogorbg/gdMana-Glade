class_name NPC_Eliana extends NpcBase

# "res://server/npcsTmwBr/007_PraiaPorto/eliana.conf"
# TMW-BR (eAthena), 007.gat,152,89 (Praia do Porto).
# Autor:
#    tmw.org
# Descrição:
#    Eliana é uma simpática moça que irá curar suas feridas caso você não
#    tenha um nível superior a 10.

func _onTalk():
	##fixme: o PlayerServer ainda não tem nível (BaseLevel)
	#if player.baseLevel > 10:
		#_semCura()
		#return

	dialog(any(
		'Eliana: Você não parece muito bem, deixe-me tratar suas feridas.',
		'Eliana: Eu vou fazer um rápido trabalho com suas feridas.',
		'Eliana: Precisa ser curado?',
		'Eliana: As vezes você só precisa enfrentar uma batalha.',
	))
	dialog(any(
		'Eliana: Aqui vai!',
		'Eliana: Não doeu nada, não foi?',
		'Eliana: Você deve ser mais cuidadoso.',
		'Eliana: Muito melhor, não é mesmo?!',
	))
	#message(strcharinfo(0), any('Ai!', 'Eu não gosto de injeção. Ui!', 'Ai! Ai! Ai! Ai! Ai! ', 'Vai dueeeeeeeeer.... O.o!'))
	player.heal(10000, 10000)

func _semCura():
	dialog(
		'Eliana: Sinto muito, mas a menos que você seja jovem e em necessidade, eu não posso ajudá-lo. E seu nível já é superior a dez.',
		'Eliana: Com tantas pessoas se ferindo a todo momento, eu realmente não tenho tempo para ajudá-lo.',
		'Eliana: Você pode obter algum descanso em uma pousada aqui perto.',
	)
