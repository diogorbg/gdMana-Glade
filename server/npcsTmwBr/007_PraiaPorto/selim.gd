class_name NPC_Selim extends NpcBase

# "res://server/npcsTmwBr/007_PraiaPorto/selim.conf"
# TMW-BR (eAthena), 007.gat,103,87 (Praia do Porto).
# Autor:
#    Traduzido e adaptado por alastrim
# Descrição:
#    Selim pinta roupas de graça: o jogador traz a roupa sem cor e a tinta.
#    As cores seguem a ordem das tintas (Item.tintaVermelha + cor) e das
#    roupas tingidas (a vermelha + cor), como no item_db do TMW-BR.

const CORES := ['vermelha', 'verde', 'azul escura', 'amarela', 'azul clara', 'rosa', 'preta', 'laranja', 'roxa', 'verde escura']
const CORES_MENU := ['Vermelha', 'Verde', 'Azul Escura', 'Amarela', 'Azul Clara', 'Rosa', 'Preta', 'Laranja', 'Roxa', 'Verde Escura']

## [texto da opção, nome no texto, roupa sem cor, roupa vermelha (a primeira cor)]
## Os L_skirt e L_miniskirt do original (item 771, que não existe) não estavam no menu.
const ROUPAS := [
	['Camisa de Algodão', 'Camisa de Algodão', Item.camisaAlgodao, Item.camisaVermelhaAlgodao],
	['Suéter com decote em V', 'Suéter com decote em V', Item.sueterDecoteV, Item.sueterVermelhoDecoteV],
	['Suéter de Gola Alta', 'Suéter de Gola Alta', Item.sueterGolaAlta, Item.sueterVermelhoGolaAlta],
	['Short de algodão', 'Short de Algodão', Item.shortAlgodao, Item.shortVermelhoAlgodao],
	['Calça de Algodão', 'Calça de Algodão', Item.calcaAlgodao, Item.calcaVermelhaAlgodao],
	['Camiseta ', 'Camiseta', Item.camiseta, Item.camisetaVermelha],
	['Camiseta Curta', 'Camiseta Curta', Item.camisetaCurta, Item.camisetaCurtaVermelha],
	['Túnica de Seda', 'Túnica de Seda', Item.tunicaSeda, Item.tunicaVermelhaSeda],
	['Faixa Tradicional', 'Faixa Tradicional', Item.faixaAlgodao, Item.faixaTradicionalVermelha],
	['Chapéu do Deserto', 'Chapéu do Deserto', Item.chapeuDeserto, Item.chapeuDesertoVermelho],
	['Botas de Algodão', 'Bota de Algodão', Item.botasAlgodao, Item.botasVermelhasAlgodao],
	['Luvas de Algodão', 'Luva de Algodão', Item.luvasAlgodao, Item.luvasVermelhasAlgodao],
	['Saia', 'Saia', Item.saiaAlgodao, Item.saiaVermelhaAlgodao],
	['Minisaia', 'Minisaia', Item.miniSaiaAlgodao, Item.miniSaiaVermelhaAlgodao],
	['Orelhas de Lebre', 'Orelhas de Lebre', Item.orelhasLebre, Item.orelhasVermelhasLebre],
]

## Como a escolha da cor terminou.
enum Fim { PRONTO, OUTRA_ROUPA, SAIR }

func _onTalk():
	if getQuest(Quest.tinta) > 0 or getQuestBit(Quest.questMask1, Mask1.SABETINTA):
		dialog('Selim: Bem %s de volta! Quer pintar alguma roupa?' % g('vinda', 'vindo'))
		if await select('Sim, claro.', 'Hoje não.') == 0: await _escolheRoupa()
		return
	dialog('Selim: Olá, gostaria de pintar alguma roupa?')
	if await select('Sim, claro. Mas onde consigo tintura de roupa?', 'Hoje não.') == 0: _explicaTinta()

## L_clothes_choice
func _escolheRoupa():
	var opcoes := []
	for roupa: Array in ROUPAS: opcoes.append(roupa[0])
	opcoes.append('Hoje não, obrigado.')
	while true:
		var i := await menuArray(opcoes)
		if i < 0 or i >= ROUPAS.size(): return
		var roupa: Array = ROUPAS[i]
		if not hasItem(roupa[2]):
			_naoTem(roupa[1])
			continue
		if await _escolheCor(roupa) != Fim.OUTRA_ROUPA: return

## L_colour: devolve se pintou, se o jogador quer outra roupa ou se saiu.
func _escolheCor(roupa: Array) -> Fim:
	var nome: String = roupa[1]
	var semCor: Item = roupa[2]
	while true:
		dialog('Selim: Excelente! Agora só falta escolher a cor.')
		var cor := await menuArray(CORES_MENU)
		if cor < 0: return Fim.SAIR
		var tinta := (Item.tintaVermelha + cor) as Item
		if hasItem(tinta):
			# L_finish
			if not hasItem(semCor):
				_naoTem(nome)
				return Fim.OUTRA_ROUPA
			changeItems({tinta: 1, semCor: 1}, {((roupa[3] as int) + cor) as Item: 1})
			dialog('Selim: Aqui está! %s %s... agora é só usar!' % [nome, CORES[cor]])
			return Fim.PRONTO
		# L_no_dye
		dialog('Selim: Hmmm... %s? Eu até poderia pintar esta peça de roupa, mas primeiro você tem que me trazer uma tinta %s .' % [nome, CORES[cor]])
		match await select(
			'Me desculpe, eu queria uma outra cor.',
			'Na verdade eu queria pintar um item diferente.',
			'Onde mesmo eu posso conseguir tinta?',
			'Deixa pra lá.',
		):
			0: continue
			1: return Fim.OUTRA_ROUPA
			2:
				_explicaTinta()
				return Fim.SAIR
			_: return Fim.SAIR
	return Fim.SAIR

## L_havenone (o original voltava ao menu das roupas)
func _naoTem(nome: String):
	dialog(
		'Selim: Você não tem %s sem cor? Que pena.' % nome,
		'Selim: Você gostaria de pintar alguma outra coisa?',
	)

## L_explain_dye
func _explicaTinta():
	dialog(
		'Selim: Bem... Tintura de roupa é bem cara. E como eu não cobro nada para pintar, eu não posso te oferecer tintas de graça.',
		'Selim: Mas muitos alquimistas sabem criar tintas. Talvez você encontre algum por aí.',
	)
	if getQuest(Quest.tinta) == 0: setQuest(Quest.tinta, 1)
