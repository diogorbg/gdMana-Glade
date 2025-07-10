extends Npc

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

@export var item: TItem = TItem.gold

func _ready() -> void:
	if not visible: return
	printHead()

	match getq(TQuest.generalNarrator):
		0: travelToArtis()
		1: travelToArgaes()
		_:
			mesqErro(TQuest.generalNarrator, '_ready')
			closeclientdialog()
	close()
	
	#if isDebug():
		# debug commands to skip the tutorial
		#bindatcmd("force-referral", "%s::referralSystem" % player.name)
		#bindatcmd("force-artis", "%s::travelToArtis" % player.name)

	if isDebug():
		travelToArgaes()
		debugDebug('end debug ........')

func travelToArtis(): # Quest state: 0
	narrator(
		# Veja, finalmente nos encontramos.
		tr('Look, we finally meet.'),
		tr('I think that you already understood, you are asleep.'),
		tr('The ship, La Johanne, has left Drasil Island, finally.'),
		tr('Nard and his crew are taking us to the city of Artis.'),
	)
	next()
	narrator(
		# Há muitas coisas sobre as quais você deve estar se perguntando.
		tr('There are a lot of things you must be wondering about.'),
		tr('So, search for answers.'),
		tr('...'),
		tr('Ah, seagulls. We are arriving.'),
		tr('...'),
		tr('Wake-up!')
	)
	await close()
	#rpc('setQuest_1')
	setQuest_1()

@rpc("call_remote")
func setQuest_1():
	itemDelAll(TItem.johanneKey) # jogadores não podem possuir a chave neste momento
	setq(TQuest.generalNarrator, 1)
	setq(TQuest.shipQuests_nard, 6)
	savepoint("001-2-22", 50, 38)
	warp("SavePoint", 0, 0)

func travelToArgaes():
	narrator(
		# Olá de novo!
		tr("Oh, hello again!"),
		tr("I hope you still remember me."),
		tr("Now, this ship is not the most comfortable, don't you agree?"),
		tr("Well, hopefully it won't be too long until you reach your destination."),
		tr("Argaes, in the ancient continent of Ancea..."),
		tr("What could be waiting for you there?")
	)
	next()
	# Special dialog for Legacy accounts # To relate to Doomsday event
	if islegacyaccount():
		narrator(
			# Talvez você já tenha estado naquele continente antes.
			tr("Maybe you already have been on that continent before."),
			tr("Also, don't you think this ship vaguely... familiar?"),
			tr("Well, not like you would be able to remember. Even if you wanted."),
			tr("Ah, sorry. I make too many rhetorical questions, don't I?"),
			tr("I probably should let you rest, it must have been tiring!"),
			tr("But before that, one last question...")
		)
		next()
	# Na verdade... Não seria uma boa hora para acordar?
	narrator(tr("Actually... Wouldn't now be a good time to wake up?"))
	await close()
	#rpc('setQuest_2')
	setQuest_2()

@rpc("call_remote")
func setQuest_2():
	if getq(TQuest.generalNarrator) == 1:
		setq(TQuest.generalNarrator, 2)
		savepoint('008-1-1', 33, 63)
		warp('SavePoint', 0, 0)
		displayBottom(tr('After a tiring, yet fast travel by ship, you arrive at %s.') % tr('Woodlands'))
	else: mesqErro(TQuest.generalNarrator, 'setQuest_2')
