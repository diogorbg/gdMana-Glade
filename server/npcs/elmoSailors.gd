class_name NPC_Elmo extends NpcBase

# "res://server/npcs/elmoSailors.txt"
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

func _onTalk() -> void:
	#deltimer("Elmo#sailors::OnSlow")
	#setcamnpc()
	setTextVars({
		'Elmo': tr('Elmo'),
		'MagicArpan': tr('Magic Arpan')
	})
	dialog(
		# {Elmo}: Coitadinho. Felizmente, fomos mais atentos que os tubarões nestas águas. Onde será que esta trágica jornada começou? Aliás, você viu o logotipo naquela jangada?
		tr("{Elmo}: Poor thing. Fortunately we were more attentive than the sharks in these waters. I wonder where this tragic journey started. By the way, did you see the logo on that raft?"),
		tr("{MagicArpan}: Yeye, it's the logo of the Legion of Aemil in Esperia! I wonder what this yoiis was doing so far away from the coast."),
		tr("{Elmo}: I wonder too..."),
		tr("{MagicArpan}: Did you hear about all those missing people last month? Maybe this is the yoiis from Esperia who got a secret diplomatic mission from the Legion of Aemil!"),
		tr("{Elmo}: Makes sense. Do you think we should inform the capt'n about it?"),
		tr("{MagicArpan}: Yeye."),
		tr("{Elmo}: Alright, I'm going to his room. Keep watch, not that our new friend turns out to be a foe after all..."),
		tr("{MagicArpan}: I will yaying do."),
		tr("{Elmo}: Oh, and give our friend - or foe - some clothes, that shabby rags are in even worse condition than ours."),
		tr("{MagicArpan}: Yayayaya, it's the first time someone is dressed worse than us!"),
		tr("{Elmo}: Hehe... Ok, I'm going to inform the capt'n up there."),
		tr("{MagicArpan}: I'll bring everything that is needed, don't worry."),
		tr("{Elmo}: Oh, look who is waking up!"),
	)
	await close()
	#restorecam()
	#adddefaultskills()
	#delQuest(TQuest.generalNarrator)
	#addtimer(45000,"Magic Arpan::OnSlow")
	#warp( "000-2-1", 50, 38)
	#savepoint ("000-2-1", 50, 38)
	player.percentHeal(100, 100)

func onSlow():
	npcTalk3(tr("(Click on us to continue the introduction.)"))
	displayBottom(tr("Click on the NPCs (Non-Player Characters) around you to continue the introduction."))
	#addtimer(60000,"Elmo#sailors::OnSlow")
	await close()

# descobrir o comportamento destas funções
func npcTalk3(msg): dialog(msg)
func displayBottom(msg): dialog(msg)
