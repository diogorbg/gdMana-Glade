class_name NPC_Camelia extends NpcBase

# "res://server-data/npcsTmwBr/007-4_VilaPescadores/camelia.conf"
# TMW-BR (eAthena), 007-4.gat,97,26 (Vila dos Pescadores, hospital), "Camélia".
# Autor:
#    Diogo_RBG - http://diogorbg.blogspot.com
# Descrição:
#    Camélia, a enfermeira: a primeira NPC do jogador, que acorda no hospital
#    sem memória. Ela procura as coisas perdidas dele e dá a chave do baú
#    (NPC_Bau) três vezes, com esperas de 3 min, 10 min e 1 hora. Também
#    cura (de graça até o nível 10, depois por 500 GP).
#
# O "Debug-Camelia" do original (resetar a quest, pular 1 minuto) ficou de
# fora: a linha do NPC estava comentada.
#
# Os rótulos do original são nós do flow(): `goto _x` virou `return _x`.

func _onTalk():
	setTextVars({
		'meu': g('minha', 'meu'),
		'o': g('a', 'o'),
		'um': g('uma', 'um'),
		'you': 'VOCÊ',
		'camelia': 'Enfermeira Camélia',
	})
	await flow(_entrada)

## A previsão do Oráculo. No fim, o baú volta a bauCamelia para 0: quem diz
## que acabou é o bit.
func _dica() -> String:
	if getQuestBit(Quest.questMask1, Mask1.CAMELIA_BAU): return ''
	if getQuest(Quest.bauCamelia) == 0:
		return 'A enfermeira da vila dos pescadores vai lhe dar uma chave estranha de baú que contem algumas de suas coisas perdidas.'
	return 'Você encontrou a enfermeira da vila dos pescadores. Ela está procurando suas coisas perdidas.'

## Os `goto` do começo do original, pelo estado da quest.
func _entrada():
	if getQuestBit(Quest.questMask1, Mask1.CAMELIA_BAU): return _menuFim
	match getQuest(Quest.bauCamelia):
		0: return _inicio
		1: return _procuraEquipamento
		2, 6, 10: return _abraBau
		3: return _abriuBau
		5: return _procuraEquipamento2
		7: return _devolveFaca
		9: if hasElapsed(getQuestTime(Quest.bauCamelia), HOUR): return _chave3
	dialog('{camelia}: Olá, {meu} jovem. O que posso fazer por você?')
	if await select('Você poderia me curar?', 'Nada. Obrigad{o}.') == 0: return _curar

# --- Início de conversa... fala como você foi encontrado ------------------

func _inicio():
	dialog('{camelia}: Olá, {meu} jovem, que bom que acordou! Já estava ficando preocupada: você dormiu por mais de 24 horas!')
	# A cura fica fora do menu(): ele ignora o retorno, e o _curar pode devolver _temPagar.
	var _op = await menu([
		op('E como eu vim parar aqui?', '{camelia}: Você não se lembra?!'),
		op('Ai... minha cabeça ainda dói.', '{camelia}: Com razão!'),
		'Você poderia me curar?',
	])
	if _op == 2: return _curar
	dialog('{camelia}: Você foi encontrad{o}, gravemente ferid{o}, por pescadores da região e trazid{o} para cá, pois precisava de cuidados médicos.')
	return _explicacao

# As respostas opcionais (opOnce) não podem depender umas das outras: o
# jogador pode pular qualquer uma.
func _explicacao():
	dialog('{camelia}: Você é muito forte, sabia?! Teve muita sorte de sobreviver.')
	await menuLoop([
		opOnce('Não consigo me lembrar de nada!', [
			'{you}: Só lembro que estava caçando e... PAAAM!!! Mais nada!',
			'{camelia}: Hmm... são sintomas claros de amnésia.',
		]),
		opOnce('De onde eu vim?',
			'{camelia}: Nunca vi você por aqui. Deve ser {um} aventureir{o} de outras terras.'),
		op('Qual é o meu nome?', '{camelia}: Era exatamente o que eu ia te perguntar!').exit(),
	])
	dialog('{camelia}: Vamos fazer assim: enquanto você não se lembrar do seu nome verdadeiro, vou te chamar de "{player}".')
	await menuLoop([
		opOnce('Gostei do nome!', [
			'{camelia}: Que bom! Foi o primeiro que encontrei neste livro de nomes.',
			'{camelia}: Senão, eu ia te chamar de "paciente %d".' % rand(3333, 9999),
		]),
		opOnce('Onde estão minhas coisas?',
			'{camelia}: Você chegou aqui só com a roupa do corpo e uma faca... mais nada.'),
		opOnce('O que será que aconteceu comigo?',
			'{camelia}: Acho que te saquearam. Ninguém sai por aí só com roupas de algodão e uma faca!'),
		op('Preciso descobrir quem eu sou.', [
			'{camelia}: Não sei nada do seu passado, mas talvez alguma coisa te ajude a lembrar.',
			'{camelia}: Vou pedir aos pescadores que te trouxeram para procurar suas coisas onde te encontraram.',
			'{camelia}: Enquanto isso, vá dar uma volta lá fora. Caminhar faz bem! Volte daqui a pouco.',
		]).exit(),
	])
	setQuest(Quest.bauCamelia, 1)
	setQuestTime(Quest.bauCamelia)

# --- Ganha a chave para abrir o baú e pegar a Faca Afiada -----------------

func _procuraEquipamento():
	dialog('{camelia}: Olá, {meu} jovem, que bom que voltou!')
	match await select('Você encontrou algo meu?', 'Você poderia me curar novamente?', 'Só passei para cumprimentar...'):
		0: return _calcular1
		1: return _curar
	dialog('{camelia}: Ok! Então, tchau!')

func _calcular1():
	if _aindaNao(3 * MINUTE, '{camelia}: Eu prometo.'): return
	# _chave1
	dialog('{camelia}: Eu falei com os pescadores, mas eles disseram que não encontraram muita coisa no local. Só esta [Faca Afiada].')
	if await select('Posso ver a faca?', 'A faca não me interessa.') != 0: return
	# _ganhaChave1
	dialog(
		'{camelia}: Claro, eu guardei ela no meu baú.',
		'{camelia}: Você poderia pegar esta chave e abrir o meu baú, por favor?',
	)
	await select('Sim, pode deixar que eu abro.')
	_darChave(2)

# --- Deixa ficar com a Faca Afiada ----------------------------------------

func _abraBau():
	dialog('{camelia}: Abra o baú com a chave que te dei, por favor!')

func _abriuBau():
	dialog('{camelia}: Você encontrou a faca, {meu} jovem?')
	if await select('Sim, mas acho que ela não é minha.', 'Sim, é essa mesma!') == 1:
		# _mentiraFaca
		dialog('{camelia}: Que bom que encontrou parte do seu equipamento.')
		setQuest(Quest.bauCamelia, 4)
	else:
		# _verdadeFaca
		dialog(
			'{camelia}: Não é?! Vou comentar isso com os pescadores.',
			'{camelia}: Por enquanto, fique com ela, já que não tem dono.',
		)
		setQuest(Quest.bauCamelia, 5)
		setQuestTime(Quest.bauCamelia)
	return _continuacao2

# --- Ganha a chave do baú para pegar a Adaga ------------------------------

func _procuraEquipamento2():
	dialog('{camelia}: Olá, {meu} jovem, que bom que voltou!')
	return _continuacao2

func _continuacao2():
	match await select('Você encontrou mais alguma coisa?', 'Você poderia me curar?', 'Te vejo depois...'):
		0: return _calcular2
		1: return _curar

func _calcular2():
	if _aindaNao(10 * MINUTE, '{camelia}: Volte mais tarde.'): return
	# _chave2
	dialog('{camelia}: Um pescador encontrou algo perto de onde você foi encontrad{o}.')
	if await select('Posso ver o que foi encontrado?', 'Depois eu passo aqui para ver...') != 0:
		dialog('{camelia}: Ok! Então, até logo.')
		return
	# _ganhaChave2
	dialog(
		'{camelia}: Sim, você pode.',
		'{camelia}: E aqui está a chave. Você já sabe o que fazer...',
	)
	_darChave(6)

# --- Pede a Faca Afiada de volta ------------------------------------------

func _devolveFaca():
	dialog('{camelia}: Então... você encontrou o que procurava no baú?')
	await select('Sim... eu me lembro desta adaga!')
	dialog('{camelia}: Por acaso você ainda está com a [Faca Afiada] que te dei?')
	match await select('Sim. E quero devolver.', 'Não. Eu já a vendi.', 'Você poderia me curar?'):
		0:
			# _devolver
			if not hasItem(Item.facaAfiada):
				# _semFaca
				dialog('{camelia}: Eu acho que você perdeu a faca que te dei.')
				await select('Sim! Me perdoe. Eu não tive a intenção!')
				dialog('{camelia}: Tudo bem!')
				return
			dialog(
				'{camelia}: Você me surpreende! Nem precisei pedir que devolvesse aquela faca.',
				'{camelia}: Vou continuar a perguntar sobre o seu equipamento. Pode ter certeza disso.',
			)
			delItem(Item.facaAfiada)
			setQuestTime(Quest.bauCamelia)
			setQuest(Quest.bauCamelia, 9)
		1:
			# _vendeu
			dialog('{camelia}: Desta vez você me decepcionou. Como pôde vender algo que não era seu?')
			setQuest(Quest.bauCamelia, 8)
		2:
			return _curar

# --- Ganha a chave do baú para pegar o Short de Algodão -------------------

func _chave3():
	dialog('{camelia}: Eu tenho duas notícias para você: uma boa e uma não tão boa.')
	await select('Comece pela notícia boa.', 'Comece pela notícia não tão boa.')
	dialog(
		'{camelia}: Vou começar pela não tão boa:',
		'{camelia}: Os pescadores voltaram aqui e me avisaram que não encontraram mais nada.',
		'{camelia}: Não há mais esperança de encontrar o resto do seu equipamento.',
	)
	await select('E a notícia boa?')
	dialog(
		'{camelia}: A notícia boa é que eles foram solidários e te mandaram um presente.',
		'{camelia}: Pegue a chave do meu baú e descubra o que tem lá.',
	)
	if _darChave(10): setQuestTime(Quest.bauCamelia, 0)

## Dá a chave do baú e passa a quest para `estado`. Devolve se deu.
func _darChave(estado: int) -> bool:
	if not checkItems({}, {Item.chaveBau: 1}):
		dialog('{camelia}: Você não tem espaço para a minha chave. Volte mais tarde.') # _lotado
		return false
	addItem(Item.chaveBau)
	setQuest(Quest.bauCamelia, estado)
	return true

## Se `espera` ainda não passou desde a hora da quest, avisa quantos minutos
## faltam (arredondado para cima, como no original) e devolve true.
func _aindaNao(espera: int, fecho: String) -> bool:
	if hasElapsed(getQuestTime(Quest.bauCamelia), espera): return false
	var minutos := floori(timeLeft(getQuestTime(Quest.bauCamelia), espera) / float(MINUTE)) + 1
	dialog(
		'{camelia}: Tenha calma, eu ainda vou falar com os pescadores daqui a %d %s.' % [minutos, 'minuto' if minutos == 1 else 'minutos'],
		fecho,
	)
	return true

# --- Cura e funções diversas ----------------------------------------------

func _curar():
	if player.baseLevel > 10: return _temPagar
	dialog(
		'{camelia}: Você realmente não me parece bem.',
		'{camelia}: Mas esta agulhada vai resolver!',
	)
	await next() # segura a leitura antes da injeção
	# O original sorteava com rand(3): o quarto grito nunca saía.
	#message(strcharinfo(0), any('Ai!', 'Eu não gosto de injeção. Ui!', 'Ai! Ai! Ai! Ai! Ai! '))
	player.percentHeal(100, 0)

func _temPagar():
	dialog(
		'{camelia}: Sim, eu posso. Mas você também terá que me ajudar.',
		'{camelia}: Esta injeção é cara, e existem outras pessoas mais necessitadas.',
		'{camelia}: Mas eu poderia te curar por 500 GP.',
	)
	if await select('Tudo bem... eu pago.', 'Não mesmo!') != 0: return
	# _pagarOk
	if not hasItem(Item.gold, 500):
		dialog('{camelia}: Você não tem dinheiro suficiente para pagar pela injeção.')
		return
	delItem(Item.gold, 500)
	dialog('{camelia}: Tudo bem, então. Vou aplicar a injeção.')
	await next() # segura a leitura antes da injeção
	#message(strcharinfo(0), any('Ai!', 'Eu não gosto de injeção. Ui!', 'Ai! Ai! Ai! Ai! Ai! ', 'Vai dueeeeeeeeer.... O.o!'))
	player.percentHeal(100, 0)

func _menuFim():
	dialog('{camelia}: Olá, {meu} jovem. O que posso fazer por você?')
	match await select('Você poderia me curar?', 'Você descobriu mais alguma coisa sobre mim?', 'Nada. Obrigado.'):
		0:
			return _curar
		1:
			# _sobreVoce
			dialog(
				'{camelia}: Infelizmente, você é um completo mistério para todos nós. Ninguém nesta vila te conhece ou sabe de onde você veio.',
				'{camelia}: Eu te aconselho a explorar o máximo que puder, conversar com as pessoas, conhecer novas cidades... Talvez essa seja a chave para recuperar a sua memória.',
			)
			if getQuestBit(Quest.questMask1, Mask1.MONGE): return
			dialog('{camelia}: Hmm... Outra dica é pedir conselhos ao monge. Ele é um senhor muito sábio, que fica meditando nos arredores da Ilha Fortaleza. Ele vive falando de autoconhecimento... talvez possa te ajudar.')
