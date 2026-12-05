class_name NPC_Miraj extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/magico.conf"
# TMW-BR (eAthena), 007.gat,58,75 (Praia do Porto), "Miraj".
# Autor:
#    Diogo_RBG - http://diogorbg.blogspot.com/ (21/09/2010)
# Descrição:
#    A Cartola Mágica, versão simples: o jogador entrega um Bilhete Mágico ao
#    Miraj, que esconde um coelho numa das 3 cartolas (NPC_Cartola,
#    magicoCartolas.gd, nos nós "cartola1" a "cartola3"). Quem tira a cartola
#    do coelho fala com o Miraj e ganha o grande prêmio.
#    O jogo de partidas do original (líder, convites, palavra mágica, até 7
#    cartolas) está guardado em magicoPartidas.gd (NPC_MirajPartidas).

# O jogo é de cada jogador, em player.temp (as @vars: somem ao sair do jogo):
#   'CARTOLA'        0 = sem jogo; 1 a 3 = a cartola do coelho
#   'CARTOLA_premio' true depois de achar o coelho, até pegar o prêmio
#   'CARTOLA_numVit' quantas vezes achou o coelho
#   'bilheteVerme'   a quest do bilhete que o Verme comeu (ver _deGraca)

## Quantas cartolas há na mesa.
const NUM_CARTOLAS := 3
## O grande prêmio de quem acha o coelho.
const PREMIO := Item.orelhasLebre

var showIntro := true

func _onTalk():
	if player.temp.get('CARTOLA_premio', false):
		await _entregarPremio()
		return
	if player.temp.get('CARTOLA', 0) != 0:
		dialog(
			'Miraj, o mágico: O coelho já está escondido numa das cartolas!',
			'Miraj, o mágico: Escolha uma delas... e boa sorte. =)',
		)
		return

	if showIntro:
		dialog(
			'Miraj, o mágico: Abracadabra... simsalabim... coelho apareça para mim!',
			'...'
		)
		narrator('Miraj bate na cartola.')
		dialog('Miraj, o mágico: Vamos... saia daí! aff!!!')
		showIntro = false
	await _menu()

func _menu():
	dialog('Miraj, o mágico: Quer ver um truque de mágica?')
	await menuLoop([
		op('Quero jogar! (entregar um Bilhete Mágico)', _jogar).exit(),
		op('Comprar Bilhete Mágico.', _comprarBilhete),
		op('Informações sobre o jogo.', _info),
		op('Sair').exit(),
	])

# --- Jogar ----------------------------------------------------------------

## Recebe o bilhete e esconde o coelho. Devolve true se o jogo começou.
func _jogar() -> bool:
	if not hasItem(Item.bilheteMagico):
		await _semBilhete()
		return false

	delItem(Item.bilheteMagico)
	player.temp['CARTOLA'] = rand(1, NUM_CARTOLAS)
	dialog('Miraj, o mágico: Obrigado! Agora preste atenção...')
	narrator('Miraj tira um coelho da manga, faz um gesto rápido e... o coelho some!')
	dialog(
		'Miraj, o mágico: O coelho está escondido numa destas %d cartolas.' % NUM_CARTOLAS,
		'Miraj, o mágico: Você só tem uma chance. Escolha bem!',
	)
	return true

func _semBilhete():
	dialog(
		'Miraj, o mágico: Para jogar é necessário um [Bilhete Mágico]. E vejo que você não tem nenhum.',
		'Miraj, o mágico: Por favor compre um bilhete primeiro.',
	)
	await menu([
		'Foi mal... esqueci do bilhete!',
		'É mesmo, o bilhete! Vou comprar um.',
		op('Mas como você sabe que eu não tenho bilhete?', [
			'Miraj, o mágico: Ham? Como assim eu sei?! Esqueceu que sou mágico? ;D'
		]),
	])
	#await select('Ops! Tinha me esquecido deste detalhe.', 'Heheh... é véro!', 'Oo')

func _entregarPremio():
	dialog('Miraj, o mágico: Parabéns! Você achou o meu coelho!')
	if not checkItems({}, {PREMIO: 1}):
		# o prêmio fica guardado até o jogador voltar com espaço
		dialog(
			'Miraj, o mágico: Mas como vou te dar o grande prêmio se não tem espaço nem em seus bolsos?',
			'Miraj, o mágico: Abra espaço e volte para buscá-lo. =)',
		)
		return
	dialog('Miraj, o mágico: E como prometido, aqui está o grande prêmio. =)')
	await next()
	player.temp['CARTOLA_premio'] = false
	addItem(PREMIO)
	narrator('Você recebeu [Orelhas de Lebre].')
	npcTalk("'{player}' achou o coelho da cartola!")

# --- Comprar bilhete ------------------------------------------------------

func _comprarBilhete():
	dialog(
		'Miraj, o mágico: Um bilhete mágico custa apenas 500 GP. Quantos você gostaria de comprar?',
	)
	var quantos := await select('Apenas 1 (500 GP)', 'Apenas 2 (1.000 GP)', 'Apenas 3 (1.500 GP)', 'Nenhum') + 1
	if quantos < 1 or quantos > 3: return

	if not hasItem(Item.gold, 500 * quantos):
		# _semGrana
		dialog(
			'Miraj, o mágico: Você não tem grana o suficiente para comprar os bilhetes.',
			'Miraj, o mágico: Ops... ou eu estaria enganado!',
		)
		narrator('Ao dizer estas palavras, Miraj, tira uma moeda de sua orelha.')
		dialog('Miraj, o mágico: Mas esta moeda não vale... ela é minha. XD')
		return
	if not checkItems({Item.gold: 500 * quantos}, {Item.bilheteMagico: quantos}):
		# _semEspaco
		dialog(
			'Miraj, o mágico: Como você quer comprar um bilhete se não tem espaço nem em seus bolsos?',
			'Miraj, o mágico: Você quer que eu faça mágica?!',
		)
		return
	changeItems({Item.gold: 500 * quantos}, {Item.bilheteMagico: quantos})
	dialog('Miraj, o mágico: Aqui estão os seus bilhetes.')

# --- Informações ----------------------------------------------------------

func _info():
	dialog('Miraj, o mágico: A Cartola Mágica é um jogo de sorte: ache o coelho e ganhe o grande prêmio. =)')
	await menuLoop([
		op('Legal, mas como que se joga?', [
			'Miraj, o mágico: É simples! Me entregue um [Bilhete Mágico] e eu escondo o meu coelho numa das %d cartolas.' % NUM_CARTOLAS,
			'Miraj, o mágico: Depois é só escolher uma cartola e tirá-la. Você tem uma chance só!',
			'Miraj, o mágico: Se dela surgir o coelho, venha falar comigo para receber o grande prêmio. \\o/',
			'Miraj, o mágico: Se não... bom, sempre dá para tentar de novo com outro bilhete.',
		]),
		op('Onde consigo um Bilhete Mágico?', _ondeBilhete),
		op('Quantas vezes já achei o coelho?', _quantasGanhei),
		op('Voltar').exit(),
	])

func _ondeBilhete():
	dialog('Miraj, o mágico: O Bilhete Mágico pode ser comprado comigo. Eu ainda tenho alguns para vender.')
	if await select('=) Ok... compro um depois', '=( Achei que ia conseguir um de graça!') == 1:
		await _deGraca()

func _quantasGanhei():
	dialog('Miraj, o mágico: Não sei de outros dias, mas hoje você já achou o coelho %d vez(es).' % player.temp.get('CARTOLA_numVit', 0))

# --- Quest do Bilhete Mágico ----------------------------------------------

## O bilhete que um Verme comeu: 'bilheteVerme' é 1 depois desta conversa e
## 2 quando o jogador já o encontrou (no script do monstro).
func _deGraca():
	match player.temp.get('bilheteVerme', 0):
		1:
			dialog(
				'Miraj, o mágico: Como eu disse. Você pode tentar recuperar o bilhete que perdi. Ele foi carregado pelo vento e devorado por um Verme.',
				'Miraj, o mágico: Se você puder recuperá-lo poderá ficar com ele.',
			)
			return
		2:
			dialog('Miraj, o mágico: Me parece que você já conseguiu encontrar um bilhete hoje... se quiser usá-lo é só falar comigo.')
			return
	dialog(
		'Miraj, o mágico: Eu perdi um bilhete não faz muito tempo... me descuidei por um segundo e um vento forte o levou para bem longe daqui.',
		'Miraj, o mágico: Se você puder recuperá-lo poderá ficar com ele.',
	)
	await select('É só me dizer pra que lado ele foi.')
	dialog('Miraj, o mágico: Isso é fácil de responder: Ele foi pra dentro!')
	await select('Pra dentro onde?', 'Pra dentro de uma casa?')
	dialog(
		'Miraj, o mágico: Pra dentro do estômago de um Verme. Ele o devorou sem pensar duas vezes.',
		'Miraj, o mágico: Eu desisti de ir atrás deste bilhete justamente por isso!',
		'Miraj, o mágico: Mas me entregando este bilhete limpinho não tem problema nenhum. =)',
	)
	if player.temp.get('bilheteVerme', 0) == 0: player.temp['bilheteVerme'] = 1
