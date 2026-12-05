class_name NPC_Bau extends NpcBase

# "res://server-data/npcsTmwBr/007-4_VilaPescadores/bau.conf"
# TMW-BR (eAthena), 007-4.gat,105,28 (Vila dos Pescadores), "Baú".
# Autor:
#    Diogo_RBG - http://diogorbg.blogspot.com
# Descrição:
#    Baú de Achados e Perdidos: um baú onde Camélia guarda coisas que foram
#    perdidas por seus donos (ver NPC_Camelia). Com a chave dela, o jogador
#    encontra a Faca Afiada, a Adaga e o Short de Algodão.

func _onTalk():
	dialog('Baú de Achados e Perdidos: Deseja tentar Abri-lo?')
	if await select('Sim', 'Não') != 0: return

	if not hasItem(Item.chaveBau):
		dialog('Baú de Achados e Perdidos: Parece que você não tem a chave correta para abrir este baú.')
		return
	match getQuest(Quest.bauCamelia):
		2:
			if _abrir('Você o abriu o baú e encontrou uma [Faca Afiada]!', Item.facaAfiada):
				setQuest(Quest.bauCamelia, 3)
		6:
			if _abrir('Você o abriu o baú e encontrou uma [Adaga]!', Item.adaga):
				setQuest(Quest.bauCamelia, 7)
		10:
			if _abrir('Você o abriu o baú e encontrou um [Short de Algodão]!', Item.shortAlgodao):
				setQuestBit(Quest.questMask1, Mask1.CAMELIA_BAU)
				setQuest(Quest.bauCamelia, 0)
		_:
			_vazio()

## Troca a chave pelo item do baú. Devolve se trocou.
func _abrir(texto: String, item: Item) -> bool:
	# O original conferia a Chave do Tesouro (537) no lugar da do baú, e caía no
	# _vazio depois do _lotado (faltava o close).
	if not checkItems({Item.chaveBau: 1}, {item: 1}):
		dialog('Baú de Achados e Perdidos: Você não tem espaço para carregar o que se encontra dentro do baú. Talvez você deva tentar novamente mais tarde.') # _lotado
		return false
	changeItems({Item.chaveBau: 1}, {item: 1})
	dialog('Baú de Achados e Perdidos: ' + texto)
	return true

func _vazio():
	dialog('Baú de Achados e Perdidos: Infelizmente, não há nada no baú.')
