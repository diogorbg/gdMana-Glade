class_name NPC_Placas extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/placas.conf"
# TMW-BR (eAthena), Praia do Porto, três NPCs "[?]".
# Descrição:
#    Placas do hospital e dos hotéis. Um script só para as três: o nó escolhe
#    qual é pela `placa`.

enum Placa {
	HOSPITAL, # 007.gat,62,30
	HOTEL_CABANA, # 007.gat,103,62
	HOTEL_CASA_GRANDE, # 007.gat,136,79
}

@export var placa := Placa.HOSPITAL

func _onTalk():
	match placa:
		Placa.HOSPITAL:
			dialog('Hospital do Porto: * Atendimento 24 Hs.')
		Placa.HOTEL_CABANA:
			dialog(
				'Hotel Cabana: * Hotel 4 estrelas.',
				'Hotel Cabana: * A melhor comida caseira da região.',
			)
		Placa.HOTEL_CASA_GRANDE:
			dialog(
				'Hotel Casa Grande: * Hotel 5 estrelas.',
				'Hotel Casa Grande: * Servimos café da manhã na cama e almoço.',
			)
