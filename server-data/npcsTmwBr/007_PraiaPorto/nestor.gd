class_name NPC_Nestor extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/_shops.txt"
# TMW-BR (eAthena), 007.gat,70,36 (Praia do Porto), shop "Nestor", classe 101.
# Descrição:
#    Comerciante: vende os itens abaixo e compra os do jogador. Os do original
#    que o items.tsv não tem ficaram comentados. O Elixir da Sabedoria é do jogo.

const ITENS := {
	Item.bebidaCactus: 50,
	Item.pocaoCactus: 60,
	#1201: 100, # Faca
	Item.facaAfiada: 300,
	Item.adaga: 1000,
	#3223: 500, # Gorro de Sono
	#656: 250, # Chapéu de Servo
	Item.camisaAlgodao: 1000,
	Item.camisaCouro: 8000,
	#603: -1, # Escudo de Couro
	Item.faixaAlgodao: 3000,
	Item.botasAlgodao: -1,
	Item.elixirSabedoria: -1,
}

func _onTalk():
	shop(ITENS)
