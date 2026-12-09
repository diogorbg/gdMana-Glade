class_name NPC_LadyGaba extends NpcBase

# "res://server-data/npcsTmwBr/007-4_VilaPescadores/_shops.txt"
# TMW-BR (eAthena), 007-4.gat,29,62 (Vila dos Pescadores), shop "Lady Gaba", classe 301.
# Descrição:
#    Comerciante de roupas: vende os itens abaixo e compra os do jogador.

const ITENS := {
	Item.camisaAlgodao: 2500,
	Item.shortAlgodao: 2500,
	Item.saiaAlgodao: 5000,
	Item.faixaAlgodao: 5000,
	Item.botasAlgodao: 5000,
	Item.luvasAlgodao: 10000,
	Item.camiseta: 15000,
	Item.chapeuDeserto: 50000,
	Item.sueterGolaAlta: 60000,
	Item.sueterDecoteV: 70000,
	Item.tunicaSeda: 80000,
	Item.miniSaiaAlgodao: 90000,
	Item.calcaAlgodao: 100000,
	Item.veuNoiva: 50000,
	Item.vestidoBranco: 200000,
	Item.cartolaCetim: 100000,
}

func _onTalk():
	shop(ITENS)
