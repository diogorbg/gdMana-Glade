class_name NPC_WarpControlado extends NpcBase

# "res://server/npcsTmwBr/007_PraiaPorto/warp_controlado.conf"
# TMW-BR (eAthena), 007.gat,23,93 (Praia do Porto), "#paraNavio1" (invisível, área 0x2).
# Descrição:
#    Warp controlado da fortaleza para a cabine do capitão Mirc: guarda de
#    qual porto o jogador embarcou.

# descobrir o comportamento destas funções
##fixme: o gdMana ainda não tem gatilho de área (OnTouch): ninguém chama o _onTouch().
func _onTouch():
	setQuest(Quest.porto, 2)
	#warp("navio-1", 21, 24)
