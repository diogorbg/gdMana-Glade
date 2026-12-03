class_name NPC_Igor extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/igor.conf"
# TMW-BR (eAthena), 007.gat,82,52 (Praia do Porto).
# Descrição:
#    Igor, o guia de caça: registra o jogador como caçador, para ele ganhar
#    Pontos de Monstro (trocados por prêmios com a Verônica).

func _onTalk():
	if getQuest(Quest.mpQuest) == 0:
		await _registro()
		return
	dialog('Igor (Guia de Caça): Você tem %d Pontos de Monstro. Estes pontos foram adquiridos ao matar monstros.' % getQuest(Quest.mobPt))

func _registro():
	dialog('Igor (Guia de Caça): Oh meu, você não parece ser registrado como um caçador participante. Você gostaria de se registrar?')
	await menuLoop([
		op('Sim, quero me registrar', _registra).exit(),
		op('Não no momento', ['Igor (Guia de Caça): Muito bem, você não sabe o que está perdendo.']).exit(),
		op('Mais informações por favor', [
			'Igor (Guia de Caça): Aqui no The Mana World BR, existem algumas vantagens quando você vence seus inimigos.',
			'Igor (Guia de Caça): Por exemplo, os Pontos de Monstro. Cada monstro que você matar tem uma certa quantidade de pontos que serão adicionados à sua conta.',
			'Igor (Guia de Caça): Quanto mais pontos você tiver, mais itens poderão ser trocados por estes pontos.',
			'Igor (Guia de Caça): Você vai se registrar, não vai?',
		]),
	])

func _registra():
	dialog(
		'Igor (Guia de Caça): Dê me um segundo para olhar a sua ficha.',
		'Igor (Guia de Caça): Bem, pacere que você é qualificado!',
		'Igor (Guia de Caça): Seja bem vindo ao mundo da caçada!',
	)
	setQuest(Quest.mpQuest, 1)
