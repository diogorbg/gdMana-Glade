extends Npc

# Evol scripts.
# Authors:
#    Ablu
#    Qwerty Dragon
# Description:
#    Introduction scene where two sailors talk about how the player was found on his raft.
#    Elmo will handle dialogs between both NPCs.
# Descrição:
#    Cena de introdução onde dois marinheiros conversam sobre como o jogador foi encontrado em sua jangada.
#    Elmo cuidará dos diálogos entre os dois NPCs.

func _ready() -> void:
	if not visible: return
	printHead()

	# debug
	onSlow()
	onTalk()

func onTalk() -> void:
	var Elmo = tr('Elmo')
	var MagicArpan = tr('Magic Arpan')

	#deltimer("Elmo#sailors::OnSlow")
	#setcamnpc()
	mesName(Elmo)
	# Coitadinho. Felizmente, fomos mais atentos que os tubarões nestas águas. Onde será que esta trágica jornada começou? Aliás, você viu o logotipo naquela jangada?
	mesq(tr("Poor thing. Fortunately we were more attentive than the sharks in these waters. I wonder where this tragic journey started. By the way, did you see the logo on that raft?"))
	next()
	mesName(MagicArpan)
	mesq(tr("Yeye, it's the logo of the Legion of Aemil in Esperia! I wonder what this yoiis was doing so far away from the coast."))
	next()
	mesName(Elmo)
	mesq(tr("I wonder too..."))
	next()
	mesName(MagicArpan)
	mesq(tr("Did you hear about all those missing people last month? Maybe this is the yoiis from Esperia who got a secret diplomatic mission from the Legion of Aemil!"))
	next()
	mesName(Elmo)
	mesq(tr("Makes sense. Do you think we should inform the capt'n about it?"))
	next()
	mesName(MagicArpan)
	mesq(tr("Yeye."))
	next()
	mesName(Elmo)
	mesq(tr("Alright, I'm going to his room. Keep watch, not that our new friend turns out to be a foe after all..."))
	next()
	mesName(MagicArpan)
	mesq(tr("I will yaying do."))
	next()
	mesName(Elmo)
	mesq(tr("Oh, and give our friend - or foe - some clothes, that shabby rags are in even worse condition than ours."))
	next()
	mesName(MagicArpan)
	mesq(tr("Yayayaya, it's the first time someone is dressed worse than us!"))
	next()
	mesName(Elmo)
	mesq(tr("Hehe... Ok, I'm going to inform the capt'n up there."))
	next()
	mesName(MagicArpan)
	mesq(tr("I'll bring everything that is needed, don't worry."))
	next()
	mesName(Elmo)
	mesq(tr("Oh, look who is waking up!"))
	await close()

	#restorecam()
	#adddefaultskills()
	delq(TQuest.generalNarrator)
	#addtimer(45000,"Magic Arpan::OnSlow")
	warp( "000-2-1", 50, 38)
	savepoint ("000-2-1", 50, 38)
	#percentheatr(100, 100)

func onSlow():
	npcTalk3(tr("(Click on us to continue the introduction.)"))
	displayBottom(tr("Click on the NPCs (Non-Player Characters) around you to continue the introduction."))
	#addtimer(60000,"Elmo#sailors::OnSlow")
	close()
