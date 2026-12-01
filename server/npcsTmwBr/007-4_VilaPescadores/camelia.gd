class_name NPC_Camelia extends NpcBase

# "res://server/npcsTmwBr/007-4_VilaPescadores/camelia.conf"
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
		'you': 'VOCÊ',
		'cameliaEnfermeira': 'Enfermeira Camélia'
	})
	await flow(_entrada)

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
	dialog('{cameliaEnfermeira}: Olá {meu} jovem. O que posso fazer por você?')
	if await select('Você poderia me curar?', 'Nada. Obrigado.') == 0: return _curar

# --- Início de conversa... fala como você foi encontrado ------------------

func _inicio():
	dialog('{cameliaEnfermeira}: Olá {meu} jovem, que bom que acordou! Já estava ficando preocupada, pois já fazia mais de 24 horas que você estava em um sono profundo...')
	var _op = await menu([
		op('E como eu vim parar aqui?', '{cameliaEnfermeira}: Você não se lembra?!'),
		op('Ai... minha cabeça ainda doi.', '{cameliaEnfermeira}: Com razão!'),
		op('Você poderia me curar?', _curar),
	])
	if _op != 2:
		dialog('Você foi encontrado, gravemente ferido, por pescadores da região e trazido para cá, pois precisava de cuidados médicos.')
		return _explicacao

func _explicacao():
	dialog('{cameliaEnfermeira}: Você é muito forte sabia?! E teve muita sorte de ter sobrevivido.')
	await menuLoop([
		opOnce('Não consigo me lembrar!', [
			'{you}: Só lembro de estar caçando e... PAAAM!!! Mais nada!',
			'{cameliaEnfermeira}: Estes são claramente sintomas de aminésia.'
		]),
		opOnce('De onde eu vim?',
			'{cameliaEnfermeira}: Não me lembro de ter visto você antes. Deve ser um aventureiro de outras terras.'),
		op('Qual é o meu nome?', '{cameliaEnfermeira}: Era axatamente o que iria te perguntar!').exit(),
	])
	dialog(
		'{cameliaEnfermeira}: Vamos fazer assim. Enquanto você não se lembrar do seu nome verdadeiro eu vou te chamar de "{player}".',
	)
	await menuLoop([
		opOnce('Gostei do nome!', [
			'{cameliaEnfermeira}: Que bom! Foi o primeiro que li neste catálogo.',
			'{cameliaEnfermeira}: Se não fosse ele, eu provavelmente te chamaria de "paciente %d".' % rand(9999)
		]),
		opOnce('O que será que aconteceu?',
			'{cameliaEnfermeira}: Provavelmente você foi saqueado, pois é pouco provável alguém ir caçar com roupas de algodão e uma faca!'),
		opOnce('Onde estão minhas coisas?',
			'{cameliaEnfermeira}: Você foi trazido para este hospital apenas com a roupa do corpo e uma faca... mais nada.'),
		op('Preciso saber do meu passado.', [
			'{cameliaEnfermeira}: Não sei sobre o seu passado, mas talvez alguma coisa te faça recuperar a memória.',
			'{cameliaEnfermeira}: Vou pedir aos pescadores que te trouxeram para procurar seus pertences.',
			'{cameliaEnfermeira}: Agora vá lá fora. Caminhar faz bem!'
		]).exit()
	])
	setQuest(Quest.bauCamelia, 1)
	setQuestTime(Quest.bauCamelia)

# --- Ganha a chave para abrir o baú e pegar a Faca Afiada -----------------

func _procuraEquipamento():
	dialog('{cameliaEnfermeira}: Olá {meu} jovem, que bom que voltou!')
	match await select('Você encontrou algo meu?', 'Você poderia me curar novamente?', 'Só passei para cumprimentar...'):
		0: return _calcular1
		1: return _curar
	dialog('{cameliaEnfermeira}: Ok! Então, tchau!')

func _calcular1():
	var espera := 3 * MINUTE
	if not hasElapsed(getQuestTime(Quest.bauCamelia), espera):
		dialog(
			'{cameliaEnfermeira}: Tenha calma, pois eu ainda irei falar com os pescadores daqui a %d minuto(s).' % _minutosFaltando(espera),
			'{cameliaEnfermeira}: Eu prometo.',
		)
		return
	# _chave1
	dialog('{cameliaEnfermeira}: Eu falei com os pescadores, mas eles disseram que não encontraram muita coisa no local. Só esta [Faca Afiada].')
	if await select('Posso ver a faca?', 'A faca não me interessa.') != 0: return
	# _ganhaChave1
	dialog(
		'{cameliaEnfermeira}: Claro, eu guardei ela em meu baú.',
		'{cameliaEnfermeira}: Você poderia pegar esta chave e abrir meu baú, por favor?',
	)
	await select('Sim, pode deixar que eu abro.')
	_darChave(2)

# --- Deixa ficar com a Faca Afiada ----------------------------------------

func _abraBau():
	dialog('{cameliaEnfermeira}: Abra o baú com a chave que te dei, por favor!')

func _abriuBau():
	dialog('{cameliaEnfermeira}: Você encontrou a faca, {meu} jovem?')
	if await select('Sim, mas acho que ela não é minha.', 'Sim, é essa mesma!') == 1:
		# _mentiraFaca
		dialog('{cameliaEnfermeira}: Que bom que encontrou parte de seu equipamento.')
		setQuest(Quest.bauCamelia, 4)
	else:
		# _verdadeFaca
		dialog(
			'{cameliaEnfermeira}: Não é! Vou comentar isso com os pescadores.',
			'{cameliaEnfermeira}: Por enquanto fique com ela, já que não tem dono.',
		)
		setQuest(Quest.bauCamelia, 5)
		setQuestTime(Quest.bauCamelia)
	return _continuacao2

# --- Ganha a chave do baú para pegar a Adaga ------------------------------

func _procuraEquipamento2():
	dialog('{cameliaEnfermeira}: Olá {meu} jovem, que bom que voltou!')
	return _continuacao2

func _continuacao2():
	match await select('Você encontrou mais alguma coisa?', 'Você poderia me curar?', 'Te vejo depois...'):
		0: return _calcular2
		1: return _curar

func _calcular2():
	var espera := 10 * MINUTE
	if not hasElapsed(getQuestTime(Quest.bauCamelia), espera):
		dialog(
			'{cameliaEnfermeira}: Tenha calma, pois eu ainda irei falar com os pescadores daqui a %d minutos.' % _minutosFaltando(espera),
			'{cameliaEnfermeira}: Volte mais tarde.',
		)
		return
	# _chave2
	dialog('{cameliaEnfermeira}: Um pescador encontrou algo perto de onde você foi encontrado.')
	if await select('Posso ver o que foi encontrado?', 'Depois eu passo aqui para ver...') != 0:
		dialog('{cameliaEnfermeira}: Ok! Então até logo.')
		return
	# _ganhaChave2
	dialog(
		'{cameliaEnfermeira}: Sim, você pode.',
		'{cameliaEnfermeira}: E aqui está a chave. Você já sabe o que fazer...',
	)
	_darChave(6)

# --- Pede a Faca Afiada de volta ------------------------------------------

func _devolveFaca():
	dialog('{cameliaEnfermeira}: Então... você encontrou o que procurava no baú?')
	await select('Sim.. eu me lembro dessa Adaga.')
	dialog('{cameliaEnfermeira}: Por acaso você ainda está com a [Faca Afiada] que te dei?')
	match await select('Sim. E quero devolver.', 'Não. Eu já a vendi.', 'Você poderia me curar?'):
		0:
			# _devolver
			if not hasItem(Item.facaAfiada):
				# _semFaca
				dialog('{cameliaEnfermeira}: Eu acho que você perdeu a faca que te dei.')
				await select('Sim! Me perdoe. Eu não tive a intenção!')
				dialog('{cameliaEnfermeira}: Tudo bem!')
				return
			dialog(
				'{cameliaEnfermeira}: Você me surpreende! Nem precisei pedir que devolvesse aquela faca.',
				'{cameliaEnfermeira}: Vou continuar a perguntar sobre seu equipamento. Tenha a certeza disso.',
			)
			delItem(Item.facaAfiada)
			setQuestTime(Quest.bauCamelia)
			setQuest(Quest.bauCamelia, 9)
		1:
			# _vendeu
			dialog('{cameliaEnfermeira}: Desta vez você me decepcionou. Como pode vender algo que não era seu?')
			setQuest(Quest.bauCamelia, 8)
		2:
			return _curar

# --- Ganha a chave do baú para pegar o Short de Algodão -------------------

func _chave3():
	dialog('{cameliaEnfermeira}: Eu tenho duas notícias para você. Uma boa e uma não tão boa.')
	await select('Começe pela notícia boa.', 'Começe pela notícia não tão boa.')
	dialog(
		'{cameliaEnfermeira}: Vou começar pela não tão boa:',
		'{cameliaEnfermeira}: Os pescadores voltaram aqui e me avisaram que mais nada foi encontrado.',
		'{cameliaEnfermeira}: Sem esperanças de encontrar o resto do seu equipamento.',
	)
	await select('E a notícia boa.')
	dialog(
		'{cameliaEnfermeira}: A notícia boa é que eles foram solidários e lhe mandaram um presente.',
		'{cameliaEnfermeira}: Pegue a chave de meu baú e descubra o que tem lá.',
	)
	if _darChave(10): setQuestTime(Quest.bauCamelia, 0)

## Dá a chave do baú e passa a quest para `estado`. Devolve se deu.
func _darChave(estado: int) -> bool:
	##fixme: o gdMana ainda não tem limite de inventário (@inventorylist_count)
	#if inventarioCheio and not hasItem(Item.chaveBau):
		#dialog('{cameliaEnfermeira}: Você não tem espaço para minha chave. Volte mais tarde.') # _lotado
		#return false
	addItem(Item.chaveBau)
	setQuest(Quest.bauCamelia, estado)
	return true

## Minutos até passar `espera` desde a hora da quest (arredondado para cima, como no original).
func _minutosFaltando(espera: int) -> int:
	return floori(timeLeft(getQuestTime(Quest.bauCamelia), espera) / float(MINUTE)) + 1

# --- Cura e funções diversas ----------------------------------------------

func _curar():
	if player.baseLevel > 10: return _temPagar
	dialog(
		'{cameliaEnfermeira}: Você realmente não me pacere bem.',
		'{cameliaEnfermeira}: Mas essa agulhada vai resolver!',
	)
	await next() # segura a leitura antes da injeção
	# O original sorteava com rand(3): o quarto grito nunca saía.
	#message(strcharinfo(0), any('Ai!', 'Eu não gosto de injeção. Ui!', 'Ai! Ai! Ai! Ai! Ai! '))
	player.percentHeal(100, 0)

func _temPagar():
	dialog(
		'{cameliaEnfermeira}: Sim, eu posso. Mas você terá que me ajudar também.',
		'{cameliaEnfermeira}: Esta injeção é cara e exitem outras pessoas mais necessitadas.',
		'{cameliaEnfermeira}: Mas eu poderia te curar por 500 GP.',
	)
	if await select('Tudo bem... eu pago.', 'Não mesmo!') != 0: return
	# _pagarOk
	if not hasItem(Item.gold, 500):
		dialog('{cameliaEnfermeira}: Você não tem dinheiro o suficiente para pagar pela injeção.')
		return
	delItem(Item.gold, 500)
	dialog('{cameliaEnfermeira}: Tudo bem então. Vou aplicar a injeção.')
	await next() # segura a leitura antes da injeção
	#message(strcharinfo(0), any('Ai!', 'Eu não gosto de injeção. Ui!', 'Ai! Ai! Ai! Ai! Ai! ', 'Vai dueeeeeeeeer.... O.o!'))
	player.percentHeal(100, 0)

func _menuFim():
	dialog('{cameliaEnfermeira}: Olá {meu} jovem. O que posso fazer por você?')
	match await select('Você poderia me curar?', 'Você descobriu mais alguma coisa sobre mim?', 'Nada. Obrigado.'):
		0:
			return _curar
		1:
			# _sobreVoce
			dialog(
				'{cameliaEnfermeira}: Infelizmente, você é um completo mistério para todos nós. Nenhuma pessoa desta vila te conhece ou sabe de onde você veio.',
				'{cameliaEnfermeira}: Eu te aconselho a explorar o máximo que puder, conversar com as pessoas, conhecer novas cidades... Talvez esta seja a chave para recuperar sua memória perdida.',
			)
			if getQuestBit(Quest.questMask1, Mask1.MONGE): return
			dialog('{cameliaEnfermeira}: Hmm... Uma outra dica é pedir alguns conselhos para o monge... ele é um senhor muito sábio que fica meditando nos arredores da ilha de fortaleza. Ele vive falando sobre auto-conhecimento... talvez ele possa te ajudar.')
