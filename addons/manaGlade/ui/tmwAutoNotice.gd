class_name TmwAutoNotice
extends PanelContainer
## O automático ligado (atacando e pegando os itens, ou só pegando), ao lado da TmwMobPanel.
## É à parte dela porque, pegando os itens, não há monstro selecionado.

## A distância até a janela do monstro, em pixels.
const GAP := 4.0

@onready var _mode: Label = %mode

var _control: TmwControl
var _mobPanel: TmwMobPanel


func _ready() -> void:
	hide()


## Uma vez, antes do [method PlayerSession.enter].
func setup(control: TmwControl, mobPanel: TmwMobPanel) -> void:
	_control = control
	_mobPanel = mobPanel
	control.selectionChanged.connect(_refresh)
	mobPanel.item_rect_changed.connect(_place)
	_place()


func _place() -> void:
	position = _mobPanel.position + Vector2(_mobPanel.size.x + GAP, 0)


func _refresh() -> void:
	visible = _control.auto != TmwControl.Auto.NONE
	_mode.text = tr('Auto: picking up items') if _control.auto == TmwControl.Auto.TAKE else tr('Auto: attack and loot')
