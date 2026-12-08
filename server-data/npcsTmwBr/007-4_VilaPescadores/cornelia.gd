class_name NPC_Cornelia extends NpcBase

# "res://server-data/npcsTmwBr/007-4_VilaPescadores/cornelia.conf"
# TMW-BR (eAthena), 007-4.gat,21,27 (Vila dos Pescadores), "Cornélia".
# Autor:
#    Diogo_RBG - http://diogorbg.blogspot.com
# Descrição:
#    Uma bondosa e atenciosa dona de casa que irá lhe ajudar de bom grado.
#    Começa a quest da praia (continua com a Joana e o NPC_Pablo):
#    - Tortas de Maçã: leva a cesta de maçãs da prima Joana, espera 5 min e
#      ganha 16 fatias;
#    - Rolo de Macarrão: ganha a "arma" e mata 15 Vermes (180 de exp).
#
# Proposta de modificações em variáveis (do original):
# QUEST_TortaMaca == QUEST_praia - Economia de 1 variável nos NPCs joana e cornelia

func _onTalk():
	setTextVars({'meu': g('minha', 'meu')})
	var praia := getQuest(Quest.praia)
	if praia == 1:
		# _encontre
		dialog('Cornélia: Por favor encontre minha prima Joana. Ela deve estar colhendo maçãs no quintal de sua casa.')
		await select('Não se preocupe. Irei encontrá-la.')
		dialog('Cornélia: Por favor não demore!')
	elif praia == 2:
		# _colhendo
		dialog('Cornélia: Encontrou minha prima?')
		#"Sim... ela está colhendo maçãs próximo a casa de Jack o lenhador.", -;
		await select('Sim... ela está colhendo maçãs no quintal de sua casa.')
		dialog('Cornélia: Estou aliviada... muito obrigada!')
		await _questVermes()
	elif praia == 3:
		await _entregarCesta()
	elif praia == 4 and hasElapsed(getQuestTime(Quest.praia), 5 * MINUTE):
		await _tortaPronta()
	elif praia == 4:
		dialog('Cornélia: A torta ainda está assando... por favor espere alguns minutos.')
	elif praia == 5 or praia == 6:
		# _obrigada
		dialog(
			'Cornélia: Obrigada por me ajudar com a torta. Eu agora só espero que o Pablo goste... Pois este é o meu presente de aniversário de casamento para ele...',
			'Cornélia: Espero que este ano ele capriche no meu presente, pois ano passado fiquei com a impressão de que ele só se lembrou da data em cima da hora...',
		)
		await _questVermes()
	elif praia == 7:
		await _contagemVermes()
	elif praia >= 8 and praia <= 12:
		dialog('Cornélia: Não vejo a hora de ver o presente que o Pablo comprou para mim!')
	elif praia >= 13:
		dialog('Cornélia: Nossa... o meu marido Pablo é tão romântico e dedicado... o presente dele foi uma rosa branca, um simbolo de amor eterno. ')
	else:
		await _inicio()

## A previsão do Oráculo (a parte do Pablo, a partir de 8, é dele).
func _dica() -> String:
	var praia := getQuest(Quest.praia)
	if praia == 0: return 'Você encontrará numa das casas da vila dos pescadores uma mulher que está muito preocupada com a prima dela.'
	if praia <= 7: return 'Você está ajudando numa das casas da vila dos pescadores uma mulher casada com um pescador apaixonado.'
	return ''

func _inicio():
	dialog('Cornélia: Olá {meu} jovem. Você poderia me ajudar?')
	if await select('Mas é claro que sim.', 'Outra hora.') != 0: return
	# _sim
	dialog('Cornélia: Estou muito preocupada com minha prima Joana. Ela saiu para colher umas maçãs e ainda não voltou.')
	if await select('Porque ela foi colher maçãs?', 'Ela deve voltar logo.') != 0: return
	# _pqMacas
	dialog('Cornélia: É que eu precisava de algumas maças para fazer uma deliciosa torta de maças e eu não tinha nenhuma!')
	if await select('E onde você acha que ela foi colher maçãs?', 'Ela deve voltar logo.') != 0: return
	# _onde
	dialog(
		'Cornélia: Ela costumava colher maçãs próxima a casa de Jack o lenhador, pois era lá que costumávamos catar maçãs quando éramos crianças.',
		'Cornélia: Mas acredito que ela deva estar colhendo maçãs em seu próprio quintal.',
	)
	await select('E onde fica a casa dela?')
	dialog(
		'Cornélia: Ela mora em uma casa à beira mar na praia ao norte.',
		'Cornélia: Ela possui um lindo quital gramado e coberto de flores... não será difícil encontrá-la!',
	)
	await select('Não se preocupe. Irei encontrá-la e dizer que você está preocupada com ela.')
	dialog('Cornélia: Muito obrigada!')
	setQuest(Quest.praia, 1)

# --- Tortas de Maçã -------------------------------------------------------

func _entregarCesta():
	dialog('Cornélia: Encontrou minha prima?')
	await select('Sim... e aqui estão as maçãs que ela colheu para você.')
	dialog(
		'Cornélia: Estou aliviada... muito obrigada!',
		'Cornélia: Gostaria de provar a minha deleciosa toda de maçã?',
	)
	await select('Sim. Deve ser deliciosa mesmo, pois todos falam dela.')
	if not hasItem(Item.cestaMacas):
		# _semCesta
		dialog(
			'Cornélia: Mas primeiro eu preciso que você me traga a cesta de maçãs que minha prima mandou para mim.',
			'Cornélia: Você disse que estava com a cesta, mas ela não está aí.',
		)
		return
	dialog(
		'Cornélia: Irei prepará-la agora mesmo!',
		'Cornélia: Só vai levar 5 minutos.',
	)
	delItem(Item.cestaMacas)
	setQuestTime(Quest.praia)
	setQuest(Quest.praia, 4)

func _tortaPronta():
	# as 15 fatias e a da prima
	if not checkItems({}, {Item.tortaMaca: 16}):
		_cheio()
		return
	setQuestTime(Quest.praia, 0)
	dialog(
		'Cornélia: A torta de maçã está pronta!',
		'Cornélia: Fique com estas 15 fatias. A outra vou guardar para minha prima.',
	)
	addItem(Item.tortaMaca, 15)
	setQuest(Quest.praia, 5)
	await select('Sua prima avisou que nao viria hoje.')
	dialog('Cornélia: Neste Caso vou precisar novamente se sua ajuda. Leve esta outra fatia para ela, por favor.')
	addItem(Item.tortaMaca)

func _cheio():
	dialog(
		'Cornélia: Pretendia lhe dar algo, mas parece que seu inventário está cheio.',
		'Cornélia: Volte mais tarde.',
	)

# --- Rolo de Macarrão (matar 15 Vermes) -----------------------------------

func _questVermes():
	var mortos := getQuest(Quest.contaMobs)
	if mortos == 0: await _roloMacarrao()
	elif mortos >= 2: await _contagemVermes()

func _roloMacarrao():
	dialog('Cornélia: Meu marido Pablo me disse que você é guerreiro! É verdade?')
	if await select('Sim. Eu luto contra todo tipo de monstro.', 'Não quero falar sobre isso.') != 0: return
	dialog(
		'Cornélia: Nossa! Você realmente é um guerreiro destemido!',
		'Cornélia: Eu gostaria muito de te ajudar em sua jornada, mas não tenho muito a oferecer.',
	)
	await select('Eu não recusaria ajuda dada de bom grado.')
	if not checkItems({}, {Item.roloMacarrao: 1}):
		_cheio()
		return
	dialog('Cornélia: Neste caso fique com este Rolo de Macarrão. Não é exatamente uma arma, mas servirá para matar alguns Vermes.')
	addItem(Item.roloMacarrao)
	setQuest(Quest.praia, 7)
	await select('Matar Vermes?')
	dialog(
		'Cornélia: Sim. Isto servirá para ajudar em sua evolução.',
		'Cornélia: Mate 15 Vermes com o Rolo de Macarrão que te dei e verá como você se tornará mais forte.',
	)

func _contagemVermes():
	var mortos := getQuest(Quest.contaMobs)
	dialog('Cornélia: E então! Já matou os vermes que te falei?')
	await select('Já matei %d Vermes.' % mortos)
	if mortos < 15:
		dialog('Cornélia: Essa quantia é insuficiente. Você precisa matar pelo menos 15 Vermes se quiser se tornar mais forte.')
		return
	# _completou
	dialog('Cornélia: Parabéns... você matou uma boa quantia de Vermes e deve ter ganhado uma boa experiência por isso.')
	narrator('* Você ganhou 180 pontos de experiência.')
	#player.baseExp += 180
	setQuest(Quest.contaMobs, 0)
	setQuest(Quest.praia, 8)

# OnTimer5000: a Cornélia cantarola (já estava comentado no original).
	#npctalk(any("##6La! La! ##3Ri! ##6La!", "##6La! La! La! ##0- ##6La! ##3Ri! Ri! ##1Ra!", "##3Ri! Ri! Ri! ##1Ra!"))
	#setnpctimer(0)
# OnInit:
	#initnpctimer
