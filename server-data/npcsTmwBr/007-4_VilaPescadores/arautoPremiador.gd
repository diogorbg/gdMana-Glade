class_name NPC_ArautoPremiador extends NpcBase

# "res://server-data/npcsTmwBr/007-4_VilaPescadores/ArautoPremiador.conf"
# TMW-BR (eAthena), 007-4.gat,63,57 (Vila dos Pescadores), "Arauto Premidador".
# Autor:
#    Lunovox (pela assinatura em arte ASCII do original)
# Descrição:
#    Entrega os prêmios dos eventos: um GM (com o Boné GM) deixa um item para
#    um jogador, pelo nome, em uma das 10 vagas, e o jogador retira aqui.
#    Foi apagado do TMW-BR depois de 16/06/2012.

const VAZIO := '[VAZIO]'
const VAGAS := 10

# As vagas, as mesmas para todos (as variáveis $ArautoPremidador_* do
# original, que eram salvas). O índice 0 não é usado, como no original.
##fixme: o gdMana ainda não salva variáveis do servidor ($var): os prêmios somem ao reiniciar.
static var destinatarios: Array[String] = []
static var itens: Array[int] = []
static var quantidades: Array[int] = []
static var contPremios := 0

func _onInit():
	if destinatarios.is_empty():
		destinatarios.resize(VAGAS + 1)
		destinatarios.fill(VAZIO)
		itens.resize(VAGAS + 1)
		quantidades.resize(VAGAS + 1)

func _onTalk():
	_onInit() # o original arrumava as vagas a cada conversa
	if hasItem(Item.boneGm):
		dialog(g('Arauto Premiador: =0 Olá! My Lady![br]Em que posso ajudar?', 'Arauto Premiador: =0 Olá! My Lord![br]Em que posso ajudar?'))
		await _menuGM()
		return
	if contPremios <= 0:
		_semNomes()
		return

	dialog(
		g('Arauto Premiador: ;) Olá! Cidadã!', 'Arauto Premiador: =0 Olá! Cidadão!'),
		'Arauto Premiador: =) Eu estou entregando os prêmios aos vencedores dos eventos passados.',
		'Arauto Premiador: =| Normalmente os GMs me fazer entregar os premios por uma semana. Depois disso ele recolhem os premios que não foram entregues.',
		'Arauto Premiador: =o Por acaso seu nome está na lista de ganhadores abaixo?',
	)
	await _premiosDisponiveis()

func _semNomes():
	dialog('Arauto Premiador: XD Terminei de entregar todos os premios e estou de folga.')

## As 10 vagas e a última opção. O índice escolhido é o da vaga menos 1.
func _lista(ultima: String) -> int:
	var opcoes := []
	for i in range(1, VAGAS + 1):
		opcoes.append('Nº%02d → %s (ID%d x %dui)' % [i, destinatarios[i], itens[i], quantidades[i]])
	opcoes.append(ultima)
	return await menu(opcoes)

func _premiosDisponiveis():
	while true:
		if contPremios <= 0:
			_semNomes()
			return
		var escolha := await _lista('Ok! Ja vi sua lista!') # o "[LISTA]" do original
		if escolha >= VAGAS:
			# _despedePlayer
			if hasItem(Item.boneGm):
				await _menuGM()
				return
			dialog('Arauto Premiador: =( Ok! Então desculpe por encomodar!')
			return
		await _testFake(escolha + 1)

func _testFake(vaga: int):
	var dest := destinatarios[vaga]
	if dest == '' or dest == VAZIO:
		# _isEmpty
		destinatarios[vaga] = VAZIO
		dialog('Arauto Premiador: =O Nao tem nenhum nome aeee! ')
		return
	if player.playerName != dest:
		if hasItem(Item.boneGm):
			_delNome(vaga)
			return
		# _isFake
		dialog(
			'Arauto Premiador: >=þ Vc não pode pegar o que é de outra pessoa!',
			'Arauto Premiador: =| Se esse for seu nome preenchido incorretamente. Então entre em contato com algum GM atravez de...',
		)
		narrator(' * Comando de Ajuda → @wgm <explicação>[br] * Acesso ao Fórum → forums.themanaworld.com.br')
		return
	#npctalk("##0XD "+strcharinfo(0)+" recebeu o prêmio de ##3"+qtd+"##0 unidade(s) de '##3ID"+id+"##0'!")
	_entregar(vaga)

# --- Menu do GM -----------------------------------------------------------

func _menuGM():
	await menuLoop([
		op(' → Quero que entregue um premio a alguem!', _selSpace.bind(true)),
		op(' → Quero que devoltar o premio com você!', _selSpace.bind(false)),
		op('Depois!', ['Arauto Premiador: =) Espero ter ajudado!']).exit(), # _despedeGM
	])

## Escolhe a vaga: `adicionar` = pôr um prêmio numa vaga vazia; senão, tirar.
func _selSpace(adicionar: bool):
	while true:
		if adicionar: dialog('Arauto Premiador: =) Ok! Selecione um espaço vazio para adicionar seu item!')
		else: dialog('Arauto Premiador: =( Ok! Selecione um premio para remover desta lista!')
		var escolha := await _lista('Depois!') # o "[LISTA]" do original
		if escolha >= VAGAS: return
		var vaga := escolha + 1
		var vazia := destinatarios[vaga] == VAZIO
		if adicionar and not vazia:
			# _erroFull
			setTextVars({'dono': destinatarios[vaga]})
			dialog("Arauto Premiador: =( Esse espaço está ocupado com o item que pertence a '{dono}'!")
		elif not adicionar and vazia:
			# _erroEmpty
			dialog('Arauto Premiador: =O Não existe forma de retirar um premio de um espaço vazio.')
		elif adicionar:
			_addNome(vaga)
			return
		else:
			_delNome(vaga)
			return

func _addNome(vaga: int):
	dialog('Arauto Premiador: =) Digite o nome da pessoa que receberá o premio! Lembrando que deve diferenciar maiúsculas, minúsculas e segurar o botão SHIFT quando for por um espaço entre as palavras do nome e os sobrenomes!')
	##fixme: o gdMana ainda não tem caixa de texto (input): sem ele, cai sempre no _erroAdd.
	#input(@NomeDigitado$)
	var nome := ''
	if nome == '':
		_erroAdd(vaga)
		return
	destinatarios[vaga] = nome

	dialog('Arauto Premiador: =) Digite o número ID do item que deverá premiar! Lembrando que deve possuir o item que está premiando em seu investário.')
	#input(@ItemID)
	var id := 0
	if id <= 0 or countItem(id as Item) <= 0:
		_erroAdd(vaga)
		return
	itens[vaga] = id

	dialog("Arauto Premiador: =) Digite a quantia do item que deseja premiar! Lembrando que você possui apenas '%d' unidade do item 'ID:%d'." % [countItem(id as Item), id])
	#input(@ItemQtd)
	var qtd := 0
	if qtd <= 0 or qtd > countItem(id as Item):
		_erroAdd(vaga)
		return
	quantidades[vaga] = qtd

	contPremios += 1
	delItem(id as Item, qtd)
	#npctalk("##0XD "+strcharinfo(0)+" adiconou o premio de '##3"+$ArautoPremidador_Dest$[@menu]+"##0'!")

func _erroAdd(vaga: int):
	destinatarios[vaga] = VAZIO
	itens[vaga] = 0
	quantidades[vaga] = 0
	dialog('Arauto Premiador: =( Vc digitou errado!')

func _delNome(vaga: int):
	#npctalk("##0=( "+strcharinfo(0)+" removeu o seu prêmio de '##3"+$ArautoPremidador_ItemID[@menu]+"##0'!")
	_entregar(vaga)

## Dá o prêmio da vaga a quem fala e a esvazia. Sem espaço, o prêmio fica.
func _entregar(vaga: int):
	if not checkItems({}, {itens[vaga] as Item: quantidades[vaga]}):
		dialog('Arauto Premiador: =( Você não tem espaço para carregar este prêmio! Abra espaço e volte para buscá-lo.')
		return
	addItem(itens[vaga] as Item, quantidades[vaga])
	_limpar(vaga)

func _limpar(vaga: int):
	destinatarios[vaga] = VAZIO
	itens[vaga] = 0
	quantidades[vaga] = 0
	contPremios -= 1
