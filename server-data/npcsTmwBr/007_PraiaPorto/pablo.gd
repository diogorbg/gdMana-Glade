class_name NPC_Pablo extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/pablo.conf"
# TMW-BR (eAthena), 007.gat,20,44 (Praia do Porto).
# Autor:
#    Diogo_RBG - http://diogorbg.blogspot.com
# Descrição:
#    Pescador que adora a vida mansa... mas por um descuido ele quase se deu
#    mal! Continua a quest da praia da Cornélia (NPC_Cornelia):
#    - Presente de Casamento: dá a Rosa Branca e ganha um Facão;
#    - Matar Escorpiões: 30 escorpiões, 780 de exp.

func _onTalk():
	var praia := getQuest(Quest.praia)
	if praia == 8:
		await _intro()
		return
	if praia == 9:
		dialog('Pablo o pescador: Eu esqueci completamente meu aniversário de casamento com Cornélia... e agora?')
		await _menuFlor()
		return
	if praia == 10:
		await _trouxeRosa()
		return
	if praia == 11:
		await _premioFacao()
		return
	if praia == 12 and getQuest(Quest.contaMobs) >= 1:
		await _matando()
		return
	if praia == 12:
		await _pabloContente()
		return
	if praia >= 14:
		dialog('Pablo o pescador: Muito obrigado por tudo {player} . Você salvou meu dia.')
		return

	dialog(
		'Pablo o pescador: Vocẽ conhece minha esposa Cornélia? Ela é uma flor de pessoa.',
		'Pablo o pescador: Ela está muito preocupada. Mas, mesmo assim, não quer me falar.',
		'Pablo o pescador: Você pode tentar ajudá-la nesta cabana ao lado? Ela costuma retrubuir bem as pessoas que a ajudam.',
	)

## A previsão do Oráculo (antes de 8, a quest está com a Cornélia).
func _dica() -> String:
	var praia := getQuest(Quest.praia)
	if praia < 8 or praia >= 14: return ''
	if praia <= 9: return 'Você encontrará um pescador em pé sobre o dique da vila dos pescadores que tem a memória fraca.'
	return 'Você está ajudando o pescador de memória fraca.'

func _intro():
	dialog('Pablo o pescador: Você me parece ser o guerreiro que minha esposa Cornélia ajudou... rss... ela te deu mesmo um Rolo de Macarrão como arma?')
	await select('Sim. O mais curioso é que me ajudou muito!')
	dialog('Pablo o pescador: Minha esposa tem um coração puro e admiro isso nela. Não foi a toa que me casei com ela.')
	narrator('De repente Pablo faz uma cara completamente pálida.')
	dialog(
		'Pablo o pescador: Ho meu Deus! Hoje é o nosso aniversário de casamento! Eu o esqueci completamente.',
		'Pablo o pescador: E o que é pior: NÃO TENHO NENHUM PRESENTE!!!',
	)
	await _menuFlor()

func _menuFlor():
	await select('Porque você não dá uma rosa a ela?')
	dialog(
		'Pablo o pescador: É o que vou fazer... mas não posso sair correndo pra comprar uma rosa pra ela.',
		'Pablo o pescador: Ela vai percerber que me esqueci do nosso aniversário de casamento. E ela vai ficar uma fera comigo.',
	)
	setQuest(Quest.praia, 9)
	if await select('Meus pêsames!', 'Eu posso comprar uma rosa para você.') != 1:
		dialog('Pablo o pescador: Sim é meu fim!')
		return
	# _comproFlor
	dialog(
		'Pablo o pescador: Se você fizer isso irá salvar minha pele.',
		'Pablo o pescador: Este dinheiro irá ajudar a comprar uma bela rosa para minha esposa.',
		'Pablo o pescador: Por favor não demore.',
	)
	addItem(Item.gold, 100)
	setQuest(Quest.praia, 10)

func _trouxeRosa():
	dialog('Pablo o pescador: Você trouxe a rosa que te pedi?')
	if await select('Sim. Está na minha mochila.', 'Me esqueci de trazer') != 0:
		dialog('Pablo o pescador: Por favor compre uma rosa com o dinheiro que te dei... estou dependendo de seu favor.')
		return

	# _verificaRosa
	if hasItem(Item.rosaBranca):
		dialog(
			'Pablo o pescador: Você me trouxe uma Rosa Branca representando amor eterno... é a rosa perfeita.',
			'Pablo o pescador: Muito obrigado... você salvou minha pele.',
		)
		delItem(Item.rosaBranca)
		setQuest(Quest.praia, 11)
		await _premioFacao()
		return
	for rosa: Item in [Item.rosaVermelha, Item.rosaVermelhaEscura, Item.rosaRosa, Item.rosaAmarela, Item.rosaPreta, Item.rosaLaranja, Item.rosaAzul]:
		if hasItem(rosa):
			# _rosaErrada
			dialog('Pablo o pescador: Deixe-me ver a rosa que você me trouxe.')
			narrator('Pablo olha sua mochila e fica ainda mais aflito.')
			dialog(
				'Pablo o pescador: Essa não! Você não me trouxe a rosa correta.',
				'Pablo o pescador: Não posso dar uma rosa a minha esposa que não seja a Rosa Branca, pois ela representa amor eterno.',
			)
			return
	dialog(
		'Pablo o pescador: Você não me trouxe nenhuma rosa. Compre uma rosa com o dinheiro que te dei.',
		'Pablo o pescador: Por favor não demore... estou dependendo de seu favor.',
	)

func _premioFacao():
	if not checkItems({}, {Item.facao: 1}):
		dialog(
			'Pablo o pescador: Pretendia lhe dar algo, mas parece que seu inventário está cheio.',
			'Pablo o pescador: Volte mais tarde.',
		)
		return
	dialog(
		"Pablo o pescador: Voltando ao assunto do 'Rolo de Macarrão'...",
		'Pablo o pescador: Definitivamente um Rolo de Macarrão não é uma arma. Este Facão é que é uma arma.',
		'Pablo o pescador: Facão que agora é seu!',
	)
	addItem(Item.facao)
	setQuest(Quest.praia, 12)
	await select('Oba... um Facão!')
	dialog('Pablo o pescador: Como você me salvou de uma fria... o Facão era mínimo que eu poderia fazer por você.')

func _pabloContente():
	dialog(
		'Pablo o pescador: Heheh... assim que eu me encontrar com minha esposa darei a rosa a ela!',
		'Pablo o pescador: E devo tudo a você!',
	)
	# _mate30
	dialog('Pablo o pescador: O que anda fazendo com o Facão que te dei?')
	await select('Matando um monstro aqui e ali.')
	dialog('Pablo o pescador: Porque você não mata Escorpiões? Aposto que iria aumentar e muito sua experiência.')
	await select('Irei matá-los agora mesmo.')

func _matando():
	var mortos := getQuest(Quest.contaMobs)
	dialog('Pablo o pescador: A propósito. Quantos Escopiões você já matou?')
	await select('Já matei %d Escorpiões.' % mortos)
	if mortos < 30:
		dialog('Pablo o pescador: Essa quantia é insuficiente. Você precisa matar pelo menos 30 Escorpiões se quiser aumentar sua experiência.')
		return
	# _matou30
	dialog('Pablo o pescador: Como eu disse. Matar muitos Escorpiões iria ajudar a aumentar sua experiência.')
	narrator('* Você ganhou 780 pontos de experiência.')
	#player.baseExp += 780
	dialog('Pablo o pescador: Agora eu preciso entregar esta rosa para a Cornélia... Com certeza ela vai adorar o presente!')
	setQuest(Quest.contaMobs, 0)
	setQuest(Quest.praia, 13)
