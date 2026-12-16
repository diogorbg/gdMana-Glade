class_name GladeDeathNotice
extends PanelContainer
## O aviso de morte, no meio da tela (o OkDialog do ManaVerse): uma frase
## sorteada e o botão Reviver, que fica com o foco (o Enter e o A do controle
## apertam). Aparece e some pela sessão dada no [method setup].

@onready var _phrase: Label = %phrase
@onready var _revive: Button = %revive


## Uma vez, antes do [method PlayerSession.enter].
func setup(session: PlayerSession) -> void:
	session.died.connect(_onDied)
	session.respawned.connect(hide)
	_revive.pressed.connect(session.respawn)


func _onDied() -> void:
	# algumas do deadmessages.xml do ManaVerse
	_phrase.text = [
		tr('You are dead.'),
		tr('We regret to inform you that your character was killed in battle.'),
		tr('You are not that alive anymore.'),
		tr('Game Over!'),
		tr('Insert coin to continue.'),
		tr("You're not dead yet. You're just resting."),
	].pick_random()
	show()
	_revive.grab_focus()
