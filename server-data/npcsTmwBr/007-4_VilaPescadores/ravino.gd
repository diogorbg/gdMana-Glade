class_name NPC_Ravino extends NpcBase

# "res://server-data/npcsTmwBr/007-4_VilaPescadores/_shops.txt"
# TMW-BR (eAthena), 007-4.gat,57,62 (Vila dos Pescadores), shop "Ravino", classe 147.
# Descrição:
#    Comerciante de armas: vende os itens abaixo e compra os do jogador.

const ITENS := {
	Item.adaga: 10000,
	Item.facaAfiada: 7000,
	Item.rockKnife: 3000000,
	Item.facao: 17000,
	Item.cuteloAfiado: 25000,
	Item.espadaAprendiz: 13000,
	Item.espadaCavaleiroLider: 50000,
	Item.bastaoMadeira: 20000,
}

func _onTalk():
	shop(ITENS)
