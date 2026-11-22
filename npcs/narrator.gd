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
			print('error')
			#mesqErro(TQuest.generalNarrator, '_ready')
			#closeclientdialog()
	await close()
	
	#if isDebug():
		# debug commands to skip the tutorial
		#bindatcmd("force-referral", "%s::referralSystem" % player.name)
		#bindatcmd("force-artis", "%s::travelToArtis" % player.name)

	debugDebug('start debug ......')
	await travelToArgaes()
	debugDebug('end debug ........')

func travelToArtis(): # Quest state: 0
	dialog(
		# Veja, finalmente nos encontramos.
		tr('[Narrator]: Look, we finally meet.'),
		tr('[Narrator]: I think that you already understood, you are asleep.'),
		tr('[Narrator]: The ship, La Johanne, has left Drasil Island, finally.'),
		tr('[Narrator]: Nard and his crew are taking us to the city of Artis.'),
	)
	dialog(
		# Há muitas coisas sobre as quais você deve estar se perguntando.
		tr('[Narrator]: There are a lot of things you must be wondering about.'),
		tr('[Narrator]: So, search for answers.'),
		tr('[Narrator]: ...'),
		tr('[Narrator]: Ah, seagulls. We are arriving.'),
		tr('[Narrator]: ...'),
		tr('[Narrator]: Wake-up!')
	)
	await close()
	#rpc('setQuest_1')
	setQuest_1()

@rpc("call_remote")
func setQuest_1():
	#itemDelAll(TItem.johanneKey) # jogadores não podem possuir a chave neste momento
	setQuest(Quest.generalNarrator, 1)
	setQuest(Quest.shipQuests_nard, 6)
	#savepoint("001-2-22", 50, 38)
	#warp("SavePoint", 0, 0)

func travelToArgaes():
	dialog(
		# Olá de novo!
		tr("[Narrator]: Oh, hello again!"),
		tr("[Narrator]: I hope you still remember me."),
		tr("[Narrator]: Now, this ship is not the most comfortable, don't you agree?"),
		tr("[Narrator]: Well, hopefully it won't be too long until you reach your destination."),
		tr("[Narrator]: Argaes, in the ancient continent of Ancea..."),
		tr("[Narrator]: What could be waiting for you there?")
	)
	await next()
	# Special dialog for Legacy accounts # To relate to Doomsday event
	if isLegacyAccount():
		dialog(
			# Talvez você já tenha estado naquele continente antes.
			tr("[Narrator]: Maybe you already have been on that continent before."),
			tr("[Narrator]: Also, don't you think this ship vaguely... familiar?"),
			tr("[Narrator]: Well, not like you would be able to remember. Even if you wanted."),
			tr("[Narrator]: Ah, sorry. I make too many rhetorical questions, don't I?"),
			tr("[Narrator]: I probably should let you rest, it must have been tiring!"),
			tr("[Narrator]: But before that, one last question...")
		)
		await next()
	# Na verdade... Não seria uma boa hora para acordar?
	dialog(tr("[Narrator]: Actually... Wouldn't now be a good time to wake up?"))
	await close()
	#rpc('setQuest_2')
	setQuest_2()

@rpc("call_remote")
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
