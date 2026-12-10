class_name NPC_Lady extends NpcBase

# "res://server-data/npcsTmwBr/007-4_VilaPescadores/_shops.txt"
# TMW-BR (eAthena), 007-4.gat,29,62 (Vila dos Pescadores), shop "Lady", classe 301.
# Descrição:
#    Comerciante de roupas: vende os itens da loja 'lady' do shops.tsv e
#    compra os do jogador.

func _onTalk():
	shop(&'lady')
