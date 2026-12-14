class_name ITEM_ElixirSabedoria extends NpcBase

# Mana Glade (TMW-BR), sem original.
# Description:
#    Elixir of Wisdom: stores experience that doubles the experience from
#    monsters until it runs out.
# Descrição:
#    O Elixir da Sabedoria guarda exp, que dobra a dos monstros até acabar. Quem
#    o chama na morte do monstro é a recompensa do db (docs/combate.md,
#    "Recompensa").

## A variável do jogador com a exp guardada (declarada pelo db).
const EXP_VAR := 'expSabedoria'
## A exp que cada elixir guarda.
const EXP_POR_ELIXIR := 1000

func _onUse():
	var guardada: int = player.getVar(EXP_VAR)
	if guardada > 0:
		# O elixir ainda guarda %s de exp. Quer tomar mais um?
		narrator(l("The elixir still holds %s experience. Do you want to drink another one?") % formatNumber(guardada))
		if not await askYesNo(): return
	if not delItem(Item.elixirSabedoria): return
	player.setVar(EXP_VAR, guardada + EXP_POR_ELIXIR)
	# Você se sente mais sábia/sábio: a experiência dos monstros dobra por mais %s pontos.
	narrator(lg("You feel wiser: the experience from monsters is doubled for %s more points.") % formatNumber(guardada + EXP_POR_ELIXIR))

## A exp [param ganho] de um monstro morto, mais a guardada que couber.
func _onExp(ganho: int):
	var guardada: int = player.getVar(EXP_VAR)
	var extra := mini(ganho, guardada)
	player.setVar(EXP_VAR, guardada - extra)
	player.getExp(ganho + extra)
	if extra == guardada:
		# O Elixir da Sabedoria acabou.
		player.message(l("The Elixir of Wisdom has worn off."))
