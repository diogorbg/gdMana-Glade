class_name NPC_WarpControlado extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/warp_controlado.conf"
# TMW-BR (eAthena), 007.gat,23,93 (Praia do Porto), "#paraNavio1" (invisível, área 0x2).
# Descrição:
#    Warp controlado da fortaleza para a cabine do capitão Mirc: guarda de
#    qual porto o jogador embarcou.

# O original não tem OnTouch: o corpo roda no toque (área 1x5 na cena). Ele
# não era carregado (o _import.txt do 007 não tem o warp_controlado.conf), e a
# área cobre o warp paraCaptao: por isso o nó começa desligado na cena.
func _onTouch():
	setQuest(Quest.porto, 2)
	##fixme: o mapa navio-1 ainda não está no servidor
	#player.warp("navio-1", 21, 24)
