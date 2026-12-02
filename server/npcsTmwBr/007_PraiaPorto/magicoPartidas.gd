class_name NPC_MirajPartidas extends NpcBase

# "res://server/npcsTmwBr/007_PraiaPorto/magico.conf"
# TMW-BR (eAthena), 007.gat,58,75 (Praia do Porto), "Miraj".
# Autor:
#    Diogo_RBG - http://diogorbg.blogspot.com/ (21/09/2010)
# Descrição:
#    A Cartola Mágica é um jogo interativo onde todos podem participar, seja
#    como jogador ou espectador. Durante uma partida, vence aquele que tirar
#    a cartola do coelho. Aqui está o mágico; as cartolas são o
#    NPC_CartolaPartidas (magicoPartidasCartolas.gd), nos nós "cartola1" a
#    "cartola7" e "cartola1Puft" a "cartola7Puft".
#
# GUARDADO: o porte fiel do jogo de partidas (líder, convites, palavra
# mágica, até 7 cartolas). Não está em nenhuma cena: o Miraj da Praia do
# Porto agora é a versão simples do magico.gd (NPC_Miraj).

# Estado da partida, o mesmo para todos (as variáveis $@CARTOLA* do original:
# do servidor e não salvas). As do jogador ficam em player.temp
# ('CARTOLA_partida', 'CARTOLA_numVit' e 'bilheteVerme', as @vars).

## 0 = sem partida, 9 = reservada (o líder ainda responde às perguntas),
## 10 + n = n jogadores esperando, 1 a 7 = em jogo (a cartola sorteada).
static var cartola := 0
## Id da partida ($@CARTOLA_partida): o jogador participa se o dele é igual.
static var partida := 0
static var lider := ''
static var senha := ''
## Quem ganhou, para o Miraj anunciar ($@CARTOLA_ganhador$).
static var ganhador := ''
## Quem tirou a cartola certa, até o coelho aparecer ($@CARTOLA_charNome$).
static var nomeVencedor := ''

func _onInit():
	#initnpctimer
	#stopnpctimer
	_zerarTodos(0)
	ganhador = ''

# O cronômetro da partida (4 min), ligado no _novaPartida.
# descobrir o comportamento destas funções
##fixme: o gdMana ainda não tem timer de NPC (initnpctimer/OnTimer): estas funções não são chamadas.
func _onTimer120000():
	#npctalk("Tempo se esgotando... mais 2 min de jogo.")
	pass

func _onTimer180000():
	#npctalk("Tempo se esgotando... mais 1 min de jogo.")
	pass

func _onTimer210000():
	#npctalk("Tempo se esgotando... mais 30s de jogo.")
	pass

func _onTimer240000():
	#stopnpctimer
	cartola = 0
	#npctalk("Partida finalizada.")

func _onTalk():
	if ganhador != '':
		#npctalk("'"+$@CARTOLA_ganhador$+"' ganhou a partida!!!")
		ganhador = ''
		#setnpctimer(230000)

	dialog('Miraj, o mágico: Abracadabra... simsalabim... coelho apareça apara mim!')
	narrator('...', 'Miraj bate na cartola.')
	dialog('Miraj, o mágico: Vamos... saia daí! aff!!!')
	await _menu()

## Atualiza o {lider} das falas (é nome de jogador: o setTextVars escapa).
func _textoLider():
	setTextVars({'lider': lider})

func _minhaPartida() -> int:
	return player.temp.get('CARTOLA_partida', 0)

## O menu é recalculado a cada volta (o "goto _menu" do original): o estado
## da partida é de todos e pode mudar enquanto o jogador conversa.
func _menu():
	while true:
		var primeira := _primeiraOpcao()
		match await select(
			['Criar nova partida.', 'Participar do jogo.', 'Opções do jogo.'][primeira],
			# O menu do GM (com o Boné GM) tem a opção a mais.
			opIf(hasItem(Item.boneGm), 'Opções de GM'),
			'Comprar Bilhete Mágico.',
			'Informações sobre o jogo.',
			'Sair',
		):
			0: if not await _fazerPrimeira(primeira): return
			1: if not await _opcoesGM(): return
			2: if not await _comprarBilhete(): return
			3: if not await _info(): return
			_: return

## A primeira opção do menu: 0 = sem partida (criar), 1 = partida de outros
## (participar), 2 = a minha partida ou sou o líder (opções).
func _primeiraOpcao() -> int:
	if cartola == 0: return 0
	if partida == _minhaPartida() or lider == player.playerName: return 2
	return 1

func _fazerPrimeira(primeira: int) -> bool:
	match primeira:
		0: return await _novaPartida()
		1: return _participarPartida()
	return await _opcoesPartida()

# Daqui para baixo, as funções que podem voltar ao menu devolvem true para
# isso (o "goto _menu" do original) e false para encerrar.

# --- Criar nova partida ---------------------------------------------------

func _novaPartida() -> bool:
	if not hasItem(Item.bilheteMagico): return await _semBilhete()
	if cartola != 0: return await _jogoAndamento()

	delItem(Item.bilheteMagico)
	cartola = 9 # partida reservada
	partida += 1 # id da partida
	lider = player.playerName # líder da partida
	_zerarTodos(0)
	#setnpctimer(0)
	#startnpctimer

	dialog(
		'Miraj, o mágico: Você acaba de criar uma nova partida.',
		'Miraj, o mágico: Antes de seguir com o jogo vou precisar que você responda a duas perguntas.',
		'Miraj, o mágico: Você pode criar uma PALAVRA MÁGICA e com isso impedir que qualquer jogador participe do jogo.',
		'Miraj, o mágico: Qual a PALAVRA MÁGICA escolhida?',
	)
	narrator('Deixe em branco para não existir uma palavra mágica.')
	##fixme: o gdMana ainda não tem caixa de texto (input)
	#input($@CARTOLA_senha$)
	senha = ''
	dialog(
		'Miraj, o mágico: Você pode PARTICIPAR da partida tirando uma cartola ou pode simplesmente gerenciá-la.',
		'Miraj, o mágico: Qual a sua escolha?',
	)
	var participar := await select('Quero participar.', 'Quero apenas gerenciar.') != 1
	cartola = 10
	if participar: _subParticiparPartida()

	# _continuacao
	map.killMonster(_onKill)
	#npctalk("'"+strcharinfo(0)+"' iniciou uma nova partida.")
	dialog('Miraj, o mágico: Agora é por sua conta. Convide jogadores para participarem desta partida.')
	return false

func _semBilhete() -> bool:
	dialog(
		'Miraj, o mágico: Infelizmente, para criar uma nova partida é necessário um [Bilhete Mágico]. E vejo que você não tem nenhum.',
		'Miraj, o mágico: Por favor compre um bilhete primeiro.',
	)
	if await select('Foi mal... esqueci do bilhete!', 'É mesmo, o bilhete! Vou comprar um.', 'Mas como você sabe que eu não tenho bilhete?') == 2:
		# _souMagico
		dialog(
			'Miraj, o mágico: Ham? Como assim eu sei?! Esqueceu que sou mágico?',
			'Miraj, o mágico: ;D',
		)
		await select('Ops! Tinha me esquecido deste detalhe.', 'Heheh... é véro!', 'Oo')
	return true

func _jogoAndamento() -> bool:
	_textoLider()
	dialog(
		"Miraj, o mágico: Não posso criar uma nova partida. Pois a partida de '{lider}' está em andamento.",
		'Miraj, o mágico: Eles ainda estão jogando.' if cartola < 9 else 'Miraj, o mágico: Eles ainda não iniciaram o jogo.',
	)
	if await select('Verifique de novo. Quero criar uma nova partida.', 'Ok... vou esperar mais um pouco.') == 0:
		return await _novaPartida()
	return false

# --- Participar da partida ------------------------------------------------

func _participarPartida() -> bool:
	_textoLider()
	if partida == _minhaPartida():
		dialog(
			'Miraj, o mágico: Você já está participando desta partida. Aguarde até que o líder dê início à partida.',
			"Miraj, o mágico: Líder da partida: '{lider}'",
		)
		return false
	if cartola <= 7:
		dialog('Miraj, o mágico: A partida já foi iniciada. Aguarde a próxima.')
		return false
	if cartola == 9:
		dialog('Miraj, o mágico: Aguarde enquanto o líder cria a partida.')
		return false
	if cartola >= 17:
		dialog('Miraj, o mágico: O número máximo de jogadores foi atingido. Aguarde a próxima partida.')
		return false
	if not _digitarSenha(): return false
	_subParticiparPartida()
	dialog(
		'Miraj, o mágico: Você está participando do jogo. Aguarde até que o líder dê início à partida.',
		"Miraj, o mágico: Líder da partida: '{lider}'",
	)
	#message($@CARTOLA_lider$, "* '" +strcharinfo(0)+ "' está participando do jogo.")
	return false

## _subDigitarSenha: devolve se o jogador acertou (ou se não há palavra mágica).
func _digitarSenha() -> bool:
	if senha == '': return true
	dialog('Miraj, o mágico: Para participar deste jogo você deve dizer a PALAVRA MÁGICA:')
	##fixme: o gdMana ainda não tem caixa de texto (input). O original pedia de novo enquanto a resposta errada não fosse vazia.
	#input(@senha$)
	var tentativa := ''
	if tentativa == senha: return true
	_textoLider()
	dialog('Miraj, o mágico: Você realmente não conhece a PALAVRA MÁGICA. Peça ela ao líder da partida.')
	narrator("Líder da partida: '{lider}'")
	return false

func _subParticiparPartida():
	if cartola < 10 or cartola >= 17: return
	cartola += 1
	player.temp['CARTOLA_partida'] = partida
	_zerarTodos(cartola - 10)

# --- Opções da partida ----------------------------------------------------

func _opcoesPartida() -> bool:
	if lider != player.playerName:
		_textoLider()
		dialog(
			'Miraj, o mágico: Só posso de dar algumas informações sobre esta partida:',
			"Miraj, o mágico: Líder da partida: '{lider}'",
		)
		return false
	while true:
		dialog('Miraj, o mágico: Escolha uma opção:')
		match await select(
			'Iniciar partida (minimo 3 jogadores)',
			'Definir Palavra mágica',
			'Participar do jogo',
			'Finalizar partida',
			'Sair',
		):
			0:
				if _iniciaPartida(): return false
			1:
				# _opcaoPalavraMagica
				dialog(
					'Miraj, o mágico: Você pode criar uma PALAVRA MÁGICA e com isso impedir que qualquer jogador participe do jogo.',
					'Miraj, o mágico: Qual a PALAVRA MÁGICA escolhida?',
				)
				narrator('Deixe em branco para não existir uma palavra mágica.')
				#input($@CARTOLA_senha$) ##fixme: o gdMana ainda não tem caixa de texto (input)
				return false
			2:
				# _opcaoParticipaJogo
				if partida == _minhaPartida():
					dialog('Miraj, o mágico: Você já está participando desta partida. Convide mais jogadores e dê início ao jogo.')
					continue
				_subParticiparPartida()
				dialog('Miraj, o mágico: Você está participando do jogo. Convide mais jogadores e dê início ao jogo.')
				return false
			3:
				_finalizarPartida()
				return false
			_:
				return false
	return false

## _opcaoIniciaPartida: sorteia a cartola. Devolve false se faltam jogadores.
func _iniciaPartida() -> bool:
	if cartola < 13:
		dialog('Miraj, o mágico: Não é possível iniciar a partida a menos que 3 jogadores estajam participando.')
		narrator('Número de jogadores: %d' % (cartola - 10))
		return false
	cartola = rand(cartola - 10) + 1
	return true

func _finalizarPartida():
	#stopnpctimer
	cartola = 0
	#npctalk("Partida finalizada.")

func _opcoesGM() -> bool:
	_textoLider()
	dialog(
		'Opções de GM: Um GM tem privilégios sobre as funções do NPC Mágico... use com seriedade.',
		'Opções de GM: Partida em andamento: %d' % int(cartola != 0),
		"Opções de GM: Líder da partida: '{lider}'",
	)
	match await select('Criar nova partida', 'Iniciar partida (minimo 3 jogadores)', 'Finalizar partida', 'Voltar'):
		0:
			# _opcaoGMCriarPartida
			dialog(
				'Opções de GM > Criar nova partida: Partida em andamento: %d' % int(cartola != 0),
				"Opções de GM > Criar nova partida: Líder da partida: '{lider}'",
				'Opções de GM > Criar nova partida: Deseja realmente Criar uma nova partida?',
			)
			if await select('Não', 'Sim (Cancela a partida atual)') == 0: return await _opcoesGM()
			cartola = 0
			addItem(Item.bilheteMagico)
			return await _novaPartida()
		1:
			if _iniciaPartida(): return false
			return await _opcoesPartida()
		2:
			_finalizarPartida()
			return false
		3:
			return true
	return false

# --- Comprar bilhete ------------------------------------------------------

func _comprarBilhete() -> bool:
	dialog(
		'Miraj, o mágico: Um bilhete mágico custa apenas 500 GP.',
		'Miraj, o mágico: Quantos você gostaria de comprar?',
	)
	var quantos := await select('Apenas 1 (500 GP)', 'Apenas 2 (1.000 GP)', 'Apenas 3 (1.500 GP)', 'Nenhum') + 1
	if quantos < 1 or quantos > 3: return true

	if not hasItem(Item.gold, 500 * quantos):
		# _semGrana
		dialog(
			'Miraj, o mágico: Você não tem grana o suficiente para comprar os bilhetes.',
			'Miraj, o mágico: Ops... ou eu estaria enganado!',
		)
		narrator('Ao dizer estas palavras, Miraj, tira uma moeda de sua orelha.')
		dialog('Miraj, o mágico: Mas esta moeda não vale... ela é minha. XD')
		return false
	##fixme: o gdMana ainda não tem limite de inventário (@inventorylist_count)
	#if inventarioCheio:
		#dialog(
			#'Miraj, o mágico: Como você quer comprar um bilhete se não tem espaço nem em seus bolsos?',
			#'Miraj, o mágico: Você quer que eu faça mágica?!',
		#)
		#return false

	dialog('Miraj, o mágico: Aqui estão os seus bilhetes.')
	changeItems({Item.gold: 500 * quantos}, {Item.bilheteMagico: quantos})
	return true

# --- Informações ----------------------------------------------------------

func _info() -> bool:
	dialog(
		'Miraj, o mágico: A Cartola Mágica é um jogo onde todos podem participar. Seja como jogador ou expectador.',
		'Miraj, o mágico: Durante o jogo, vence aquele que tirar a cartola sorteada, então, fique de olho no coelho. =)',
	)
	await menuLoop([
		op('Legal, mas como que se joga?', [ # _comoJogar
			'Miraj, o mágico: Primeiro você deve criar uma partida ou esperar que o líder de uma te convide.',
			"Miraj, o mágico: Se você receber o convite de um líder peça para 'Participar do jogo' aqui comigo.",
			"Miraj, o mágico: Pode ser que o líder crie uma partida particular. Neste caso você só poderá participar do jogo se puder dizer a 'palavra mágica', que só o líder poderá te informar.",
			'Miraj, o mágico: Ao participar do jogo irá aparecer mais uma cartola no jogo. Isso indica que um novo jogador está participando do jogo. (Não significa que você deverá tirar esta cartola... escolha a que quiser).',
			'Miraj, o mágico: Assim que 7 jogadores aceitarem participar do jogo, ou por decisão do líder, o jogo será iniciado.',
			'Miraj, o mágico: Até lá você deverá aguardar pacientemente. =).',
			'Miraj, o mágico: E finalmente, quando o jogo for iniciado, você escolherá uma cartola.',
			'Miraj, o mágico: Se dela surgir um coelho é porque você tem muita sorte... e que também acaba de ganhar o jogo. \\o/',
		]),
		op('Eu posso criar uma partida?', [ # _comoCriarPartida
			'Miraj, o mágico: Sim... você pode criar uma nova partida.',
			'Miraj, o mágico: E o bom de se criar uma partida é que você será o LÍDER dela.',
			"Miraj, o mágico: Se este for o seu desejo peça para 'Criar nova partida' aqui comigo.",
			'Miraj, o mágico: Para criar uma partida será necessário um [Bilhete Mágico]. Se você não tiver nenhum basta comprá-lo aqui comigo.',
			'Miraj, o mágico: Este bilhete será cobrado no momento em que você me pedir para criar uma nova partida.',
			'Miraj, o mágico: Após a criação da partida irei lhe fazer duas perguntas:',
			'Miraj, o mágico: * Primeiro, precisarei saber se você irá usar uma palavra mágica ou se prefere deixar livre para que qualquer jogador participe.',
			'Miraj, o mágico: * Em seguida, saber se você gostaria de participar do jogo, ou simplesmente prefere apenas gerenciá-lo.',
			'Miraj, o mágico: Criada a partida, você deverá convidar jogadores para participarem dela. O número mínimo de jogadores é 3 e o máximo é 7.',
			'Miraj, o mágico: É seu dever iniciar a partida... e não demore muito a fazer isso, porque você terá apenas 3 minutos para iniciar a partida e mais 2 minutos para jogar. Estourado este tempo, qualquer jogador poderá interferir criando uma nova partida.',
			'Miraj, o mágico: Antes de iniciar a partida oriente os jogadores a escolherem suas cartolas ficando próximo a elas, ou que cada um tire a sua cartola só depois que outro tirar. Isso pode ser muito interessante para a dinâmica do jogo.',
			'Miraj, o mágico: Boa sorte. =)',
		]),
		op('Onde consigo um Bilhete Mágico?', _ondeBilhete),
		op('Quantas partidas já ganhei?', _quantasGanhei),
		op('Voltar').exit(),
	])
	return true

func _ondeBilhete():
	dialog('Miraj, o mágico: O Bilhete Mágico pode ser comprado comigo. Eu ainda tenho alguns para vender.')
	if await select('=) Ok... compro um depois', '=( Achei que ia conseguir um de graça!') == 1:
		await _deGraca()

func _quantasGanhei():
	dialog('Miraj, o mágico: Não sei de outros dias, mas hoje você já ganhou: %d partidas.' % player.temp.get('CARTOLA_numVit', 0))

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

# --- Cartolas -------------------------------------------------------------

## Esconde as cartolas "puft" e mostra só as `n` primeiras cartolas (uma por
## jogador na partida).
func _zerarTodos(n: int):
	for i in range(1, 8):
		map.disableNpc('cartola%dPuft' % i)
		if i <= n: map.enableNpc('cartola%d' % i)
		else: map.disableNpc('cartola%d' % i)

## _onKill: o evento dos monstros que saem das cartolas (não faz nada; serve
## para o killMonster achá-los).
func _onKill(_mob: Mob):
	pass
