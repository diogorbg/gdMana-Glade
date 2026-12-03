class_name NPC_Sailors extends NpcBase

# "res://server-data/npcs/sailors.txt"
# Evol scripts.
# Authors:
#    4144
#    Qwerty Dragon
#    Reid
#    Vasily_Makarov
#    Jesusalva
# Description:
#    Starting script of Evol Online.
# Descrição:
#    Script inicial do Evol Online.

func _onTalk():
	#checkclientversion;
	# .@lang = requestlang(); if (.@lang >= 0 && .@lang <= MAX_LANG) Lang = .@lang;
	var lang := await requestLang()
	if lang: player.lang = lang

	narrator(
		# Você está em uma jangada, à deriva no mar.
		l("You are on a raft, adrift in the sea."),
		# Com fome, sede e sono como seus únicos companheiros, você tem a perturbadora percepção de que não consegue se lembrar de nada de sua vida ou identidade passadas.
		l("With hunger, thirst, and sleep as your only companions, you have the disturbing realization that you can't remember anything of your former life or identity."),
		l("All of a sudden, you hear voices from above."),
		l("Your body aches, even your hair hurts, and the bright daylight is painful."),
		l("But still, you open your eyes and see a large ship before you!"),
		l("Aboard stand sailors trying to communicate with you."),
	)
	# Os next() daqui seguram a câmera (setcamnpc/restorecam) até o jogador ler.
	await next()

	#setcamnpc("Sailors", -64, -32)
	setTextVars({'KralogVoice': l("Kralog Voice")})
	dialog(l("{KralogVoice}: Hey Frenchy!"))
	await next()
	#setcamnpc("Sailors", 0, -32)
	setTextVars({'HumanVoice': l("Human Voice")})
	dialog(l("{HumanVoice}: Nah, clearly from the East..."))
	await next()
	#setcamnpc("Sailors", 144, -80)
	setTextVars({'TritanVoice': l("Tritan Voice")})
	dialog(l("{TritanVoice}: What are you guys saying ? It's a Yoiis!"))
	await next()
	#setcamnpc()
	setTextVars({'RaijinVoice': l("Raijin Voice")})
	dialog(
		l("{RaijinVoice}: From the East? As in... Ancea?"),
		l("{RaijinVoice}: Hey you! Can you hear us? Are you okay?"),
	)
	await next()
	#restorecam()

	#asklanguage(LANG_ON_SEA)

	# Players coming from TMW Legacy didn't got a chance to do this yet.
	# So allow them now.
	#if (islegacyaccount()) {
		# Rebirth system
		#if (getlegacylevetr() > 90)
			#REBIRTH=1;

		# Race selection
		#BarberChangeRace()
	#}

	#setcamnpc()
	setTextVars({'Sailors': name}) # mesn; sem nome = nome do próprio NPC
	# Ah, ainda vivo? Que alívio!
	dialog(l("{Sailors}: Oh, still alive? What a relive!"))
	await next()
	#setcamnpc("Sailors", 144, -80)
	dialog(l("{Sailors}: This castaway needs help, on to the rescue!"))
	await next()
	#restorecam()

	narrator(
		# Os marinheiros o levam a bordo de seu navio.
		l("The sailors take you aboard their ship."),
		l("Click on the NPCs (Non-Player Characters) around you to continue the introduction."),
	)
	await close()

	#addtimer(15000,"Elmo#sailors::OnSlow")
	#warp("000-0-0", 26, 28)
