class_name NPC_Cacador extends NpcBase

# Mana GlaDe, sem original.
# Description:
#    Breno, an old hunter who rests on the beach. He tells the player which
#    monsters hold the experience and gold taken at each death (Revanche). He
#    only informs: to get it back, the player must defeat the monster.
# Descrição:
#    Breno, um velho caçador que descansa na praia. Diz ao jogador que
#    monstros guardam a exp e o gold de cada morte (Revanche, docs/combate.md,
#    "A revanche"). Ele só informa: para recuperar, é preciso vencer o monstro.
#    O texto: server-data/pages/revanches.*.md.

func _onTalk():
	var pendentes := Revanche.pendentes(player)
	if pendentes.is_empty():
		dialog(
			# Breno: Nenhum monstro guarda nada seu. Continue assim!
			l("Breno: No monster is holding anything of yours. Keep it up!"),
			# Breno: Se um dia um deles derrubar você, venha me ver. Eu sei reconhecer quem anda com as coisas dos outros.
			l("Breno: If one of them ever takes you down, come and see me. I can tell who is carrying other people's things."),
		)
		return
	# Breno: Andei seguindo rastros por aí. Veja quem está com o que é seu.
	dialog(l("Breno: I have been following tracks out there. See who has what is yours."))
	# Monstro, Exp, GP
	await page('revanches', {'revanches': mdTable([l("Monster"), l("Exp"), 'GP'], _linhas(pendentes))})

## Uma linha por espécie, da que guarda mais exp para a que guarda menos.
func _linhas(pendentes: Dictionary) -> Array:
	var chaves := pendentes.keys()
	chaves.sort_custom(func(a: int, b: int) -> bool: return pendentes[a] > pendentes[b])
	var linhas := []
	for chave: int in chaves:
		var nome := Registry.getMob(absi(chave)).name
		# %s em fúria
		linhas.append([l("Furious %s") % nome if chave < 0 else nome, formatNumber(pendentes[chave][0]), formatNumber(pendentes[chave][1])])
	return linhas
