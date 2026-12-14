class_name NPC_Nestor extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/_shops.txt"
# TMW-BR (eAthena), 007.gat,70,36 (Praia do Porto), shop "Nestor", classe 101.
# Descrição:
#    Comerciante: vende os itens da loja 'nestor' do shops.tsv e compra os do
#    jogador. O Elixir da Sabedoria é do jogo.

func _onTalk():
	shop(&'nestor')
