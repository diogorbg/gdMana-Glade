class_name NPC_Ravino extends NpcBase

# "res://server-data/npcsTmwBr/007-4_VilaPescadores/_shops.txt"
# TMW-BR (eAthena), 007-4.gat,57,62 (Vila dos Pescadores), shop "Ravino", classe 147.
# Descrição:
#    Comerciante de armas: vende os itens da loja 'ravino' do shops.tsv e
#    compra os do jogador.

func _onTalk():
	shop(&'ravino')
