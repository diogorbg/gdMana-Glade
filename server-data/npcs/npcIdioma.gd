class_name NPC_Idioma extends NpcBase

# NPC de testes da tradução por jogador: l(), lg() e requestLang() (cenários
# "Idioma" do testeGodette). As traduções estão em server-data/locale/pt_BR.po.

func _onTalk() -> void:
	setTextVars({'Npc': name})
	dialog(
		# {Npc}: Olá, {player}!
		l("{Npc}: Hello, {player}!"),
		# um texto só: o inglês é o mesmo, a tradução muda pelo gênero
		lg("{Npc}: You look tired."),
		# dois textos: o feminino primeiro
		lg("{Npc}: Welcome, madam!", "{Npc}: Welcome, sir!"),
	)
	var lang := await requestLang()
	if not lang:
		dialog(l("{Npc}: I don't know your language."))
	elif lang == player.lang:
		dialog(l("{Npc}: We already speak the same language."))
	else:
		dialog(l("{Npc}: Do you want me to speak your language?"))
		if await askYesNo():
			player.lang = lang
			dialog(l("{Npc}: Done! Now I speak your language."))
