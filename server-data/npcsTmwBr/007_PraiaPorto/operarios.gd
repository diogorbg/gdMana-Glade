class_name NPC_Operario extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/operarios.conf"
# TMW-BR (eAthena), 007.gat,162,65 (Praia do Porto), "Operário".
# Descrição:
#    Operário que bloqueia uma área em desenvolvimento. Os desenvolvedores
#    (função global "menuDev") podem passar por ele. Os outros dois operários
#    do original (007.gat,109,20 e 79,19) já estavam comentados.

func _onTalk():
	#callfunc("menuDev") # define @warp e @dev
	#if @warp:
		#await _passagem()
		#return
	#if @dev: return

	dialog('Operário: Área em desenvolvimento.')
	narrator('Para mais informações acompanhe a sessão de desenvolvimento em nosso fórum www.themanaworld.com.br')

## Passagem dos desenvolvedores (o _warp do original).
func _passagem():
	match await select('Subir', 'Descer', 'Esquerda', 'Direita'):
		0: player.warp("007", 160, 63)
		1: player.warp("007", 154, 70)
		2: player.warp("007", 153, 59)
		3: player.warp("007", 157, 72)
