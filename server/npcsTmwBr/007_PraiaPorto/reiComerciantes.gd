class_name NPC_ReiComerciantes extends NpcBase

# "res://server/npcsTmwBr/007_PraiaPorto/rei_comerciantes.conf"
# TMW-BR (eAthena), Praia do Porto (o original não tem a linha do NPC).
# Autor:
#    Adson Renato (19/11/2010)
# Descrição:
#    Raul, o Rei dos Comerciantes, troca óculos de sol por folhas, pérolas,
#    cristais e dinheiro.
#
# O original não estava pronto (comentado no _import.txt: "Não está pronto
# ainda"), e o porte segue os mesmos caminhos:
#   - nenhum caminho põe a quest em 1, então o _retorno só é alcançado pelo
#     _rever e pelo _insuf1;
#   - o "5 Cristal" do texto é o item 699 (Tinta Verde Escura) no script;
#   - o item dos óculos não existe ("getitem XXXX").

const OCULOS_PEDIDO: Dictionary[Item, int] = {
	Item.ervaAlizarina: 30,
	Item.ervaCobalto: 30,
	Item.ervaGamboge: 30,
	Item.tintaVerdeEscura: 5, # o "Cristal" do texto
	Item.perola: 5,
	Item.bolsaMoedas: 1, # "algo para guardar meu dinheiro"
	Item.gold: 100000,
}

func _onTalk():
	match getQuest(Quest.oculos):
		4:
			dialog('Rei Dos Comerciantes: Não estou mais para papo.')
			return
		2:
			await _cheio1()
			return
		3:
			await _insuf1()
			return

	dialog('Rei Dos Comerciantes: Olá jovem...')
	# No original, o menu tinha um ";" no lugar da "," e só a primeira opção valia.
	match await select('Esse personagem é estranho é melhor afastar me...', 'Hmm o que voce faz aqui?'):
		0: await _inicia()
		1: dialog('Rei Dos Comerciantes: Ah jovem! Eu Sou o grande Raul Rei Dos Comerciantes!')

func _inicia():
	dialog(
		'{player}: Hmm para mim parece ser um bandido...',
		'Rei Dos Comerciantes: AHAHAHA! Eu?! um ladrão? só nos momentos vagos...',
		'{player}: Eu sabia! Vou ja denuncia-lo',
		'Rei Dos Comerciantes: Não não por favor! Eu posso lhe propor um grande negocio em troca do seu silencio!',
	)
	if await select('Qual tipo de negocio?', 'Não sou da sua laia') != 0: return
	dialog(
		'Rei Dos Comerciantes: Hmm Eu tenho estes oculos muito fashion importado...esta muito na moda!',
		'{player}: E você trocara esses Oculos em que? Precisa de algo na sua estadia aqui?',
		'Rei Dos Comerciantes: Ah! Sim isso iria ajudar me muito! Eu preciso de 30 folhas de alizarina, 30 folhas de cobalto, 30 folhas de gamboge, 5 Cristal, 5 Pérola ',
		'Rei Dos Comerciantes: Um pouco pó de enxofre e 100k...tbm quero algo para guarda meu dinheiro!',
		'{player}: Ok..vou providenciar xD !',
	)

func _retorno():
	dialog('Rei Dos Comerciantes: Voce ja tem o que lhe pedi?')
	match await select('Sim, pode conferir', 'Eu quero rever os itens', 'Desisto'):
		0: await _ver()
		1: await _rever()

func _ver():
	if not checkItems(OCULOS_PEDIDO):
		dialog('Rei Dos Comerciantes: Você não estar comprindo como o seu dever no trato...')
		setQuest(Quest.oculos, 3)
		return
	dialog(
		'Rei Dos Comerciantes: Excelente! vejo que você é de grande confiança!',
		'Rei Dos Comerciantes: fiquem a pesar estes dias, cheguei a uma conclusão estou arrependido e juro munca mais roubar ...',
	)
	await next() # segura a leitura antes de tirar os itens
	changeItems(OCULOS_PEDIDO)
	dialog('Rei Dos Comerciantes: Pronto! Aqui estar como combinado ')
	##fixme: o gdMana ainda não tem limite de inventário (@inventorylist_count)
	#if inventarioCheio:
		#_cheio()
		#return
	#addItem(XXXX) ##fixme: o item dos óculos não existe no original

func _cheio():
	setQuest(Quest.oculos, 2)
	dialog('Rei Dos Comerciantes: Seu inventário está cheio! Vá se livrar de algumas items é volte o quanto antes para terminar nosso trato.')

func _cheio1():
	#if inventarioCheio:
		#_cheio()
		#return
	dialog('Rei Dos Comerciantes: Agora sim... Trato feito.')
	#addItem(XXXX) ##fixme: o item dos óculos não existe no original
	setQuest(Quest.oculos, 4)

func _rever():
	dialog(
		'Rei Dos Comerciantes: Ah! Sim isso iria ajudar me muito! Eu preciso de 30 folhas de alizarina, 30 folhas de cobalto, 30 folhas de gamboge, 5 Cristal, 5 Pérola ',
		'Rei Dos Comerciantes: 100k...tbm quero algo para guarda meu dinheiro!',
	)
	await _retorno()

func _insuf1():
	dialog(
		'Raul: Lembre-se, Eu preciso de 30 folhas de alizarina, 30 folhas de cobalto, 30 folhas de gamboge, 5 Cristal, 5 Pérola, 100.000 GP e algo para guarda o dinheiro.',
		'Raul: Conseguiu o que eu pedi?',
	)
	if await select('Sim.', 'Não.') == 0: await _ver()
