class_name NPC_Narrator extends NpcRes

# "res://npcs/narrator.txt"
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
			mesqErro(Quest.generalNarrator, '_onTalk')
			await close() # as viagens já terminam com close() (S_LAST_CLOSE)
	#closeclientdialog()

	#if isDebug():
		# debug commands to skip the tutorial
		#bindatcmd("force-referral", "%s::referralSystem" % player.name)
		#bindatcmd("force-artis", "%s::travelToArtis" % player.name)

func travelToArtis(): # Quest state: 0
	await narrator(
		# Veja, finalmente nos encontramos.
		tr('Look, we finally meet.'),
		tr('I think that you already understood, you are asleep.'),
		tr('The ship, La Johanne, has left Drasil Island, finally.'),
		tr('Nard and his crew are taking us to the city of Artis.'),
	)
	await next()

	# Legacy accounts are excluded
	# Only one referral per vault account
	#.@refVault = bitwise_get(getvaultvar(REFERRAL_PROG), 0x00FFFFFF, 0);
	#if (!islegacyaccount() && .@refVault < 1) referralSystem()

	await narrator(
		# Há muitas coisas sobre as quais você deve estar se perguntando.
		tr('There are a lot of things you must be wondering about.'),
		tr('So, search for answers.'),
		tr('...'),
		tr('Ah, seagulls. We are arriving.'),
		tr('...'),
		tr('Wake-up!')
	)
	await close()
	setQuest_1()

func setQuest_1():
	#itemDelAll(TItem.johanneKey) # jogadores não podem possuir a chave neste momento
	setQuest(Quest.generalNarrator, 1)
	setQuest(Quest.shipQuests_nard, 6)
	#savepoint("001-2-22", 50, 38)
	#warp("SavePoint", 0, 0)

func travelToArgaes():
	await narrator(
		# Olá de novo!
		tr("Oh, hello again!"),
		tr("I hope you still remember me."),
		tr("Now, this ship is not the most comfortable, don't you agree?"),
		tr("Well, hopefully it won't be too long until you reach your destination."),
		tr("Argaes, in the ancient continent of Ancea..."),
		tr("What could be waiting for you there?")
	)
	await next()
	# Special dialog for Legacy accounts # To relate to Doomsday event
	if isLegacyAccount():
		await narrator(
			# Talvez você já tenha estado naquele continente antes.
			tr("Maybe you already have been on that continent before."),
			tr("Also, don't you think this ship vaguely... familiar?"),
			tr("Well, not like you would be able to remember. Even if you wanted."),
			tr("Ah, sorry. I make too many rhetorical questions, don't I?"),
			tr("I probably should let you rest, it must have been tiring!"),
			tr("But before that, one last question...")
		)
		await next()
	# Na verdade... Não seria uma boa hora para acordar?
	await narrator(tr("Actually... Wouldn't now be a good time to wake up?"))
	await close()
	setQuest_2()

func setQuest_2():
	if getQuest(Quest.generalNarrator) == 1:
		setQuest(Quest.generalNarrator, 2)
		#savepoint('008-1-1', 33, 63)
		#warp('SavePoint', 0, 0)
		setDialogVar('Woodlands', tr('Woodlands'))
		displayBottom(tr('After a tiring, yet fast travel by ship, you arrive at {Woodlands}.'))
	#else: mesqErro(TQuest.generalNarrator, 'setQuest_2')

# descobrir o comportamento destas funções
func displayBottom(mes): dialog(mes)
func isLegacyAccount():
	var _true = true
	return _true
