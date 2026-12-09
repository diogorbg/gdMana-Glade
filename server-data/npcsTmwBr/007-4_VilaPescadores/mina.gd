class_name NPC_Mina extends NpcBase

# "res://server-data/npcsTmwBr/007-4_VilaPescadores/_shops.txt"
# TMW-BR (eAthena), 007-4.gat,67,63 (Vila dos Pescadores), shop "Mina", classe 139.
# Descrição:
#    Comerciante de comida: vende os itens abaixo, pelo preço do items.tsv, e
#    compra os do jogador.

const ITENS := {
	Item.queijo: -1,
	Item.castanhaPara: -1,
	Item.amendoim: -1,
	Item.castanhaCaju: -1,
	Item.cerveja: -1,
	Item.coxaFrango: -1,
	Item.file: -1,
}

func _onTalk():
	shop(ITENS)
