class_name TmwPlayerPanel
extends PanelContainer
## O outro jogador selecionado, no lugar da [TmwMobPanel]: o nome, se ele está
## ignorado ou calado (o [GladePlayerMemory]) e o botão "..." com o que dá para
## fazer com ele.

## Conversar em particular com o [param playerName].
signal whisperAsked(playerName: String)

enum Choice { WHISPER, MUTE, IGNORE }

@onready var _name: Label = %name
@onready var _menu: MenuButton = %menu
@onready var _state: Label = %state

var _control: TmwControl
var _memory: GladePlayerMemory


func _ready() -> void:
	hide()
	_menu.get_popup().id_pressed.connect(_onChoice)


## Uma vez, antes do [method PlayerSession.enter].
func setup(control: TmwControl, memory: GladePlayerMemory) -> void:
	_control = control
	_memory = memory
	control.selectionChanged.connect(_refresh)
	memory.changed.connect(_refresh.unbind(1))


## O nome do jogador selecionado, ou ''.
func _selectedName() -> String:
	var other := _control.selected as TmwOtherPlayer if is_instance_valid(_control.selected) else null
	return other.playerName if other else ''


func _refresh() -> void:
	var playerName := _selectedName()
	visible = playerName != ''
	if not visible:
		_menu.get_popup().hide()
		return
	var ignored := _memory.isIgnored(playerName)
	var muted := _memory.isMuted(playerName)
	_name.text = playerName
	_state.visible = ignored or muted
	_state.text = tr('Ignored') if ignored else tr('Muted until you leave the game')
	var popup := _menu.get_popup()
	popup.clear()
	popup.add_item(tr('Whisper'), Choice.WHISPER)
	popup.add_item(tr('Unmute') if muted else tr('Mute'), Choice.MUTE)
	popup.add_item(tr('Stop ignoring') if ignored else tr('Ignore'), Choice.IGNORE)
	# as respostas dele não apareceriam
	popup.set_item_disabled(popup.get_item_index(Choice.WHISPER), ignored or muted)
	popup.set_item_disabled(popup.get_item_index(Choice.MUTE), ignored)
	popup.set_item_tooltip(popup.get_item_index(Choice.MUTE), tr('Hide what this player says until you leave the game'))
	popup.set_item_tooltip(popup.get_item_index(Choice.IGNORE), tr('Always hide what this player says. To undo it, select the player with Shift + click'))


func _onChoice(choice: Choice) -> void:
	var playerName := _selectedName()
	if not playerName:
		return
	match choice:
		Choice.WHISPER: whisperAsked.emit(playerName)
		Choice.MUTE: _memory.setMuted(playerName, not _memory.isMuted(playerName))
		Choice.IGNORE: _memory.setIgnored(playerName, not _memory.isIgnored(playerName))
