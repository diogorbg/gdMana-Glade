class_name NPC_Pescador extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/pescador.conf"
# TMW-BR (eAthena), 007.gat,131,113 (Praia do Porto).
# Descrição:
#    Pescador da quest Corda Fina (parte da quest do Arco da Floresta: é
#    preciso falar com o Alan primeiro). Ele faz uma corda com 10 raízes,
#    10.000 GP e 30 Troncos Vivos mortos.

func _onTalk():
	setTextVars({'missao': 'Missão: Corda Fina'})
	# Quest Corda Pescador concluída (estado 3) ou ainda sem falar com o Alan.
	if getQuestBit(Quest.questMask1, Mask1.CORDA_PESCADOR) or getQuest(Quest.arcoFloresta) != 1:
		_geral()
		return
	match getQuest(Quest.cordaPescador):
		0: await _introFloresta()
		1: await _florestaCorda4()
		2: _florestaCorda6()
		_: _geral()

func _geral():
	dialog('Pescador: Ehh, parece que hoje o mar não está pra peixe mesmo...')

func _introFloresta():
	dialog('Pescador: É, parece que meu avô estava certo. É inútil jogar as redes quando as viglotas não estão por perto.')
	await select('Viglotas? O que é isso senhor?')
	dialog(
		'Pescador: Viglota é um tipo de pássaro que voa de vez em quando sobre o mar a procura de peixes.',
		'Pescador: Todo o pescador sabe que são as viglotas que determinam os dias de pesca. Sem elas, pescar é ir contra a corrente da natureza. Mas deixando isso de lado, o que você faz aqui?',
	)
	await select('Me disseram que os pescadores dessa região fazem cordas fortes e bem finas.')
	dialog(
		'Pescador: Hahaha! Parece que a fama dos pescadores desta ilha ultrapassam o mar-além meu amigo!',
		'Pescador: Sim! Apesar de parecer história de pescador, nossas linhas para varas são bastante fortes e resistentes. Mas acho que você não quer uma de nossas cordas especiais para pescar não é mesmo?',
	)
	await menu([
		op('Na verdade não, preciso da corda para outra coisa.', [
			'Pescador: Bem, em todo o caso, farei a sua corda...',
		]),
		op('Sim, vou começar a pescar.', [
			'Pescador: Como mentiroso você se sairia um bom pescador. E para a sua informação, só os que tem o selo da Ondina têm permissão para pescar. Mas farei sua corda mesmo assim...',
		]),
	])

	# _florestacorda2
	dialog(
		'Pescador: Basta me trazer 10 raízes de árvores e mais 10.000 GPs pelo serviço deste homem do mar.',
		'Pescador: O que você me diz?',
	)
	if await select('Por mim está bom o bastante.', 'Hum...vou pensar a respeito.') != 0:
		dialog('Pescador: Ok, sem problemas.')
		return
	dialog('Pescador: Então estarei esperando aqui companheiro.')
	_missaoCordaPescador()

func _florestaCorda4():
	dialog('Pescador: Conseguiu as 10 raízes e os 10.000 GPs que te pedi?')
	if await select('Aqui está. 10 raízes e 10.000 GPs', 'Falta pegar ainda.') == 0:
		_checagemFloresta()
		return
	dialog('Pescador: Não estou com pressa, quando tiver tudo, pode falar comigo.')
	_missaoCordaPescador()

func _checagemFloresta():
	if not checkItems({Item.raiz: 10, Item.gold: 10000}):
		dialog('Pescador: Você não trouxe tudo o que pedi. Continue procurando e volte quando tiver 10 raízes e 10.000 GPs em mãos.')
		_missaoCordaPescador()
		return
	if getQuest(Quest.mobsCordaPescador) < 30:
		narrator('É preciso matar pelo menos 130 Troncos Vivos para completar a missão.')
		#_missaoEscudoMadeira() ##fixme: não existe neste script (no original, o callsub falha)
		return
	dialog('Pescador: Então vamos ao trabalho!')
	changeItems({Item.raiz: 10, Item.gold: 10000})
	setQuest(Quest.cordaPescador, 2)
	_florestaCorda6()

func _florestaCorda6():
	if not checkItems({}, {Item.corda: 1}):
		# a quest fica em 2 (pago): a corda sai quando o jogador voltar
		dialog('Pescador: Já tenho tudo para fazer a sua corda, mas você não tem espaço para carregá-la. Abra espaço e volte aqui.')
		return
	narrator(
		'O pescador guarda o dinheiro em um dos bolsos e no outro as raízes.',
		'Ele vai até a parte de trás da sua casa e traz um pote de conteúdo oleoso com um cheiro igual ao de peixe.',
	)
	dialog('Pescador: Está aqui o nosso segredo: óleo dos frutos do mar.')
	narrator(
		'O pescador continua sua tarefa fazendo tranças com as raízes logo depois que elas foram descascadas com uma pequena faca, até formar um tipo de corda fina, mas ao mesmo tempo rústica e que poderia ser facilmente partida.',
		'Tendo deitado a corda em uma tábua de madeira, ele começa agora a passar o óleo, aplicando os segredos dos pescadores em sua tarefa.',
		'Depois de alguns minutos, a corda esta lisa e bastante resistente, o suficiente para ser usada tanto na terra quanto no mar.',
	)
	dialog('Pescador: Prontinho, sua corda está pronta para ser usada. Foi com uma destas que quase consegui pegar a Ossuda, um esqueleto de baleia vivo que mal caberia nesta praia, mas ninguém acreditaria nesta história mesmo... Bem, está ai, faça bom proveito companheiro.')
	addItem(Item.corda)
	_missaoCordaPescadorCompleta()

# --- Missão Corda Pescador ------------------------------------------------

func _missaoCordaPescador():
	if getQuest(Quest.cordaPescador) == 0:
		setQuest(Quest.cordaPescador, 1)
		setQuest(Quest.mobsCordaPescador, 0)
	dialog(
		'{missao}: * Itens: %d/10 Raízes' % countItem(Item.raiz),
		'{missao}: * Monstros: %d/30 Troncos Vivos' % getQuest(Quest.mobsCordaPescador),
		'{missao}: * Recompensa: 9.000 XP',
	)
	# Tronco Vivo: 149 XP, 149x30 ~= 9.000 XP
	# Margem Segurança lvl 39: 9.163 XP

func _missaoCordaPescadorCompleta():
	narrator('* Você ganhou 9.000 pontos de experiência.')
	#message(strcharinfo(0), "Ganhei 9.000 pontos de experiência.")
	#player.baseExp += 9000 # Restrição lvl>=30
	setQuest(Quest.cordaPescador, 0)
	setQuest(Quest.mobsCordaPescador, 0)
	setQuestBit(Quest.questMask1, Mask1.CORDA_PESCADOR)
