class_name NPC_Narrator extends NpcBase

# "res://server-data/npcs/narrator.txt"
# Evol scripts.
# Moubootaur Legends scripts.
# Author:
#    Reid
#    Jesusalva
# Description:
#    Narrator explain to the player that he is dreaming.
# Descrição:
#    O narrador explica ao jogador que ele está sonhando.
# Variable:
#    Q    General_Narrator
# Values:
#    0    PC is in the game introduction.
#    1    PC arrived Artis.
#    2    PC arrived in Argaes.

func _onTalk() -> void:
	#printHead()

	match getQuest(Quest.generalNarrator):
		0: await travelToArtis()
		1: await travelToArgaes()
		_:
			questStateError(Quest.generalNarrator, '_onTalk')
			await close() # as viagens já terminam com close() (S_LAST_CLOSE)
	#closeclientdialog()

	#if isDebug():
		# debug commands to skip the tutorial
		#bindatcmd("force-referral", "%s::referralSystem" % player.name)
		#bindatcmd("force-artis", "%s::travelToArtis" % player.name)

func travelToArtis(): # Quest state: 0
	narrator(
		# Veja, finalmente nos encontramos.
		l('Look, we finally meet.'),
		l('I think that you already understood, you are asleep.'),
		l('The ship, La Johanne, has left Drasil Island, finally.'),
		l('Nard and his crew are taking us to the city of Artis.'),
	)

	# Legacy accounts are excluded
	# Only one referral per vault account
	#.@refVault = bitwise_get(getvaultvar(REFERRAL_PROG), 0x00FFFFFF, 0);
	#if (!islegacyaccount() && .@refVault < 1) referralSystem()

	narrator(
		# Há muitas coisas sobre as quais você deve estar se perguntando.
		l('There are a lot of things you must be wondering about.'),
		l('So, search for answers.'),
		l('...'),
		l('Ah, seagulls. We are arriving.'),
		l('...'),
		l('Wake-up!')
	)
	await close() # espera a leitura antes do warp
	setQuest_1()

func setQuest_1():
	#delItemAll(Item.johanneKey) # jogadores não podem possuir a chave neste momento
	setQuest(Quest.generalNarrator, 1)
	setQuest(Quest.shipQuests_nard, 6)
	player.savePoint('001-2-22', 50, 38)
	#warp("SavePoint", 0, 0) # o mapa 001-2-22 não está no servidor

func travelToArgaes():
	narrator(
		# Olá de novo!
		l("Oh, hello again!"),
		l("I hope you still remember me."),
		l("Now, this ship is not the most comfortable, don't you agree?"),
		l("Well, hopefully it won't be too long until you reach your destination."),
		l("Argaes, in the ancient continent of Ancea..."),
		l("What could be waiting for you there?")
	)
	# Special dialog for Legacy accounts # To relate to Doomsday event
	if isLegacyAccount():
		narrator(
			# Talvez você já tenha estado naquele continente antes.
			l("Maybe you already have been on that continent before."),
			l("Also, don't you think this ship vaguely... familiar?"),
			l("Well, not like you would be able to remember. Even if you wanted."),
			l("Ah, sorry. I make too many rhetorical questions, don't I?"),
			l("I probably should let you rest, it must have been tiring!"),
			l("But before that, one last question...")
		)
	# Na verdade... Não seria uma boa hora para acordar?
	narrator(l("Actually... Wouldn't now be a good time to wake up?"))
	await close()
	setQuest_2()

func setQuest_2():
	if getQuest(Quest.generalNarrator) == 1:
		setQuest(Quest.generalNarrator, 2)
		player.savePoint('008-1-1', 33, 63)
		#warp('SavePoint', 0, 0) # o mapa 008-1-1 não está no servidor
		setTextVars({'Woodlands': l('Woodlands')})
		displayBottom(l('After a tiring, yet fast travel by ship, you arrive at {Woodlands}.'))
	#else: questStateError(Quest.generalNarrator, 'setQuest_2')

# descobrir o comportamento destas funções
func displayBottom(mes): dialog(mes)
func isLegacyAccount():
	var _true = true
	return _true
