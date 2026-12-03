class_name NPC_Animadora extends NpcBase

# "res://server-data/npcsTmwBr/007_PraiaPorto/animadora.conf"
# TMW-BR (eAthena), 007.gat,62,48 (Praia do Porto).
# Descrição:
#    A Animadora ensina a habilidade de emoticons (skill 1). O original
#    guarda o texto em inglês do TMW nos comentários @en.

const EMOTE_SKILL := 1

func _onInit():
	#initnpctimer
	pass

# OnTimer3000: a cada 3 s, uma careta qualquer.
	#emotion(rand(0, 11))
	#setnpctimer(0)

func _onTalk():
	##fixme: o PlayerServer ainda não tem habilidades (getskilllv/setskill)
	#if player.getSkillLv(EMOTE_SKILL) > 0:
		#_jaTem()
		#return

	# en: "Yes how can I help you?"
	dialog('Animadora: Sim... como eu posso te ajudar?')
	# en: "What are those emotions above your head?" / "Nothing I guess"
	if await select('Como você faz estas caretas sobre sua cabeça?', 'Em nada... eu acho.') != 0: return

	dialog(
		# en: "They are called emotes, I use them to express how I am feeling"
		'Animadora: Eles são chamados de emoticons, eu os uso para expressar como estou me sentindo.',
		# en: "I can teach you to do them too"
		'Animadora: Eu posso ensiná-%s a fazê-los também!' % g('la', 'lo'),
	)
	# en: "Ok sure" / "Why would I need to that"
	if await select('Seria ótimo!', 'Porque que vou precisar disso.') != 0: return

	#player.setSkill(EMOTE_SKILL, 1)
	dialog(
		# en: "All you have to do is press alt and a number"
		'Animadora: Tudo que você precisa fazer é pressionar Alt e um número.',
		# en: "The number determines what emotion will be showned"
		'Animadora: O número determina qual emoticon será mostrado.',
		# en: "Some clients will also show a emote shortcut-bar with the F12 button"
		'Animadora: Alguns até poderão ver uma barra de emoticons precionando a tecla F12.',
	)

func _jaTem():
	#player.setSkill(EMOTE_SKILL, 1) # volta a habilidade para 1 (acho que não tem problema).
	# en: "The entertainment life is a hard life..." *sigh*
	dialog('Animadora: A vida do entretenimento é uma vida dura...  *sigh*')
