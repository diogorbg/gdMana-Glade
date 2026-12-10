class_name NPC_Mina extends NpcBase

# "res://server-data/npcsTmwBr/007-4_VilaPescadores/_shops.txt"
# TMW-BR (eAthena), 007-4.gat,67,63 (Vila dos Pescadores), shop "Mina", classe 139.
# Descrição:
#    Comerciante de comida: vende os itens da loja 'mina' do shops.tsv, pelo
#    preço do items.tsv, e compra os do jogador.

func _onTalk():
	shop(&'mina')
