class_name NPC_Nestor extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/_shops.txt"
# TMW-BR (eAthena), 007.gat,70,36 (Praia do Porto), shop "Nestor", classe 101.
# Descrição:
#    Comerciante: vende os itens da loja 'nestor' do shops.tsv e compra os do
#    jogador. O Elixir da Sabedoria é do jogo. Faltam no items.tsv os do
#    original: 1201 Faca (100), 3223 Gorro de Sono (500), 656 Chapéu de Servo
#    (250) e 603 Escudo de Couro (-1).

func _onTalk():
	shop(&'nestor')
