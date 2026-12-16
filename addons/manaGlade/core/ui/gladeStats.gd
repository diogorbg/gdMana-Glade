class_name GladeStats
extends PanelContainer
## Os atributos e os pontos para gastar (a janela de status do ManaVerse): cada
## atributo com o valor, o botão + e quantos pontos ele custa ("máx." no
## máximo). O + pede o statusUp à sessão dada no [method setup], e a janela só
## muda quando o servidor responde.
##
## Os botões não pegam o foco: as teclas continuam com o jogo.

const Stat = PlayerSession.Stat

var _session: PlayerSession
var _names: Dictionary[Stat, Label] = {}
var _values: Dictionary[Stat, Label] = {}
var _costs: Dictionary[Stat, Label] = {}
var _buttons: Dictionary[Stat, Button] = {}

@onready var _points: Label = %points
@onready var _grid: GridContainer = %grid


## Uma vez, antes do [method PlayerSession.enter].
func setup(session: PlayerSession) -> void:
	_session = session
	session.entered.connect(_refresh)
	session.statusChanged.connect(_refresh.unbind(2))


func _ready() -> void:
	for stat in PlayerSession.PARAMS:
		_names[stat] = _label()
		_grid.add_child(_names[stat])
		_values[stat] = _label(HORIZONTAL_ALIGNMENT_RIGHT)
		_grid.add_child(_values[stat])
		var button := Button.new()
		button.name = Stat.find_key(stat)
		button.text = '+' # NO_TRANSLATE
		button.focus_mode = Control.FOCUS_NONE
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.pressed.connect(_onPressed.bind(stat))
		_buttons[stat] = button
		_grid.add_child(button)
		_costs[stat] = _label()
		_grid.add_child(_costs[stat])


func _label(align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.horizontal_alignment = align
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return label


func _refresh() -> void:
	_points.text = tr('%d points to spend') % _session.getStat(Stat.STATUS_POINT)
	# na ordem do PlayerSession.PARAMS
	var names := [tr('Strength'), tr('Agility'), tr('Vitality'), tr('Intelligence'), tr('Dexterity'), tr('Luck')]
	for i in PlayerSession.PARAMS.size():
		var stat := PlayerSession.PARAMS[i]
		_names[stat].text = names[i]
		_values[stat].text = str(_session.getStat(stat))
		var cost := _session.statusUpCost(stat)
		_costs[stat].text = tr('%d pts') % cost if cost > 0 else tr('max.')
		_buttons[stat].disabled = not _session.canStatusUp(stat)


func _onPressed(stat: Stat) -> void:
	if _session:
		_session.statusUp(stat)
