class_name NPC_Veronica extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/veronica.conf"
# TMW-BR (eAthena), 007.gat,84,53 (Praia do Porto).
# Descrição:
#    Verônica (Premiação): troca os Pontos de Monstro (ver NPC_Igor) por itens
#    sorteados. Cada prêmio custa um ponto a mais que o anterior (tvis).
#    No original, uma fala por prêmio; aqui, mais de um vira uma tabela.

## Prêmios sorteados (o @Items do original; a Poção de Cactus vem duas vezes).
const PREMIOS: Array[Item] = [
	Item.pocaoCactus, Item.pocaoCactus, Item.moedasCassino, Item.balaDecorativa,
	Item.gosmaVerme, Item.doceBengala, Item.ferraoEscorpiao, Item.boloNatal,
	Item.barraChocolate, Item.balinha, Item.shortAlgodao, Item.biscoitoGengibre,
	Item.bolo, Item.doceBengalaNatalino, Item.presenteRosa, Item.presenteAzul,
	Item.ferraoEscorpiaoVermelho, Item.pataInseto, Item.boloCereja, Item.ovoPascoa,
]

func _onTalk():
	if getQuest(Quest.mpQuest) == 0:
		dialog('Verônica (Premiação): Ei, parece que você não registrou-se como um caçador participante ainda! Você pode inscrever-se com Igor.')
		return
	if getQuest(Quest.tvis) == 0: setQuest(Quest.tvis, 1)
	if getQuest(Quest.mobPt) < getQuest(Quest.tvis):
		dialog('Verônica (Premiação): Você não tem Pontos de Monstro o suficiente para uma recompensa. Você terá que matar mais alguns monstros primeiro.')
		return

	dialog('Verônica (Premiação): Bem vindo! Vejo que você tem %d Pontos de Monstro. Você gostaria de trocar seus pontos por quantos destes itens?' % getQuest(Quest.mobPt))

	# SUB_prep_menu: uma opção para cada quantidade que os pontos pagam (até 10).
	var opcoes := []
	var pontos := getQuest(Quest.mobPt)
	var preco := getQuest(Quest.tvis)
	while pontos >= preco and opcoes.size() < 10:
		opcoes.append(str(opcoes.size() + 1))
		pontos -= preco
		preco += 1
	opcoes.append('Não, obrigado.')

	var escolha := await menu(opcoes)
	if escolha == opcoes.size() - 1: return

	var pedidos := escolha + 1
	var recebidos := 0
	var cheio := false
	var premios: Dictionary[Item, int] = {}
	while recebidos < pedidos and getQuest(Quest.mobPt) >= getQuest(Quest.tvis):
		var premio := PREMIOS[rand(PREMIOS.size())]
		if not _darPremio(premio):
			cheio = true
			break
		premios[premio] = premios.get(premio, 0) + 1
		recebidos += 1
	if recebidos == 1:
		narrator('Você ganhou 1 %s!' % getItemName(premios.keys()[0]))
	elif recebidos > 1:
		await pageText('# Seus prêmios\n\n{premios}\n\nRestam **{pontos}** Pontos de Monstro.',
			{'premios': mdItems(premios), 'pontos': getQuest(Quest.mobPt)})
	if cheio:
		dialog('Verônica (Premiação): Seu inventário está cheio! Abra espaço e volte para trocar o resto dos seus pontos.')
	elif recebidos < pedidos:
		narrator('Parece que seus Pontos de Montro eram mais estimados.')

## SUB_give_item: só cobra os pontos se o prêmio couber.
func _darPremio(premio: Item) -> bool:
	if not checkItems({}, {premio: 1}): return false
	addItem(premio)
	setQuest(Quest.mobPt, getQuest(Quest.mobPt) - getQuest(Quest.tvis))
	setQuest(Quest.tvis, getQuest(Quest.tvis) + 1)
	return true
