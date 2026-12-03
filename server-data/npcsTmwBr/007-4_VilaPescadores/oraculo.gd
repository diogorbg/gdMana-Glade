class_name NPC_Oraculo extends NpcBase

# "res://server-data/npcsTmwBr/007-4_VilaPescadores/oraculo.conf"
# TMW-BR (eAthena), 007-4.gat,101,64 (Vila dos Pescadores), "Oráculo".
# Descrição:
#    Por 300 GP, o Oráculo dá dicas das quests da vila que o jogador ainda
#    não terminou. Se não tiver nenhuma, devolve o dinheiro.

const CUSTO := 300

func _onTalk():
	if not hasItem(Item.gold, CUSTO):
		_semGrana()
		return

	dialog(
		'Oráculo: =) Você deseja que eu diga o seu futuro?',
		'Oráculo: =) Vai lhe custar apenas %dgp.' % CUSTO,
	)
	if await select('Sim! Eu quero!', 'Não! Obrigado!') != 0:
		#emotion(7)
		dialog('Oráculo: =D Sei que, cedo ou tarde, você irá procurar minha consultoria mística.')
		return

	# _pagar
	if not hasItem(Item.gold, CUSTO):
		_semGrana()
		return
	delItem(Item.gold, CUSTO)
	while true:
		# _adivinhar
		var previsoes := _adivinhar()
		# _fim
		#emotion(1)
		dialog('Oráculo: Xþ Huuuuuuuuuuum!')
		#emotion(2)
		narrator('Pufff!')
		#emotion(8)
		dialog('Oráculo: =S Me perdoe! Não tenho mais nenhuma previsão.')
		if previsoes <= 0:
			#emotion(4)
			addItem(Item.gold, CUSTO)
			dialog('Oráculo: =( Aqui está sua grava devolta!')
			return
		dialog('Oráculo: =) Deseja que eu repita o que eu falei? Não cobro nada para repetir.')
		if await select('Sim! Por favor!', 'Não! Obrigado!') != 0: break
	#emotion(10)
	dialog('Oráculo: =D Ok! Espeto ter ajudado.')

## Mostra as previsões e devolve quantas foram.
func _adivinhar() -> int:
	var previsoes := 0
	#emotion(3)
	dialog('Oráculo: =D Bom! Aqui vou eu...')

	var bau := getQuest(Quest.bauCamelia)
	if bau >= 0 and bau <= 10:
		#emotion(7)
		previsoes += 1
		if bau == 0: dialog('Oráculo: A enfermeira da vila dos pescadores vai lhe dar uma chave estranha de baú que contem algumas de suas coisas perdidas.')
		else: dialog('Oráculo: Você encontrou a enfermeira da vila dos pescadores. Ela está procurando suas coisas perdidas.')

	#dialog('Oráculo: Você vai encontrar uma mulher casada em uma das casas da vila dos pescadores. Ela vai estar muito preocupada com a prima dela.')

	var praia := getQuest(Quest.praia)
	if praia >= 0 and praia <= 13: # praia >= 14 → NPC concluído!
		#emotion(7)
		previsoes += 1
		if praia == 0: dialog('Oráculo: Você encontrará numa das casas da vila dos pescadores uma mulher que está muito preocupada com a prima dela.')
		elif praia <= 7: dialog('Oráculo: Você está ajudando numa das casas da vila dos pescadores uma mulher casada com um pescador apaixonado.')
		elif praia <= 9: dialog('Oráculo: Você encontrará um pescador em pé sobre o dique da vila dos pescadores que tem a memória fraca.')
		else: dialog('Oráculo: Você está ajudando o pescador de memória fraca.')

	var gismo := getQuest(Quest.gismoCapitulo)
	if gismo >= 0 and gismo <= 1: # gismoCapitulo >= 2 → NPC concluído!
		#emotion(7)
		previsoes += 1
		if gismo == 0: dialog(g(
			'Oráculo: Você será galanteada exageradamente por um homem na vila dos pescadores que tem informações importantes sobre como encontrar um necromantes.',
			'Oráculo: Você será estorquido por um homem na vila dos pescadores que tem informações importantes sobre como encontrar um necromantes.',
		))
		else: dialog(g(
			'Oráculo: Você está sendo estorquida e galanteada exageradamente por um homem que precisa muita madeira.',
			'Oráculo: Você está sendo estorquido por um homem que precisa muita madeira.',
		))

	#dialog('Oráculo: Você vai encontrar um fazendeiro que está com problemas de praga nas plantações. Cedo ou tarde você topará trabalhar para ele. Pois ele tem um ferramenta que lhe será bem útil.')

	#dialog('Oráculo: Em feira de Bhramir, você vai encontrar um bêbado que tem um gosto estranho por comida. Ele vai querer negociar os petiscos favoritos com você. E, ao meu ver irá lhe pagar razoavelmente bem!')

	##fixme: o PlayerServer ainda não tem habilidades (getskilllv)
	#if player.getSkillLv(1) <= 0: # ainda não sabe fazer emoticons
		##emotion(7)
		#previsoes += 1
		#dialog('Oráculo: Você encontrará uma mulher na vila dos pescadores que gosta de fazer caretas. Ela te ensinará a fazer caretas.')
	#if player.getSkillLv(2) <= 0: # ainda não sabe negociar com outros jogadores
		##emotion(7)
		#previsoes += 1
		#dialog('Oráculo: Você encontrará um comerciante na vila dos pescadores que te ensinará como vocẽ pode comercializar com outros cidadãos.')
	return previsoes

func _semGrana():
	#emotion(9)
	dialog('Oráculo: =P Ja sei que você não tem grana suficiente em seus bolsos para pagar por minha consultoria mística.')
