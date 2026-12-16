class_name GladeOptions
extends PanelContainer
## A janela de opções (o F9, a Setup do ManaVerse): hoje, o tamanho do conteúdo
## de cada parte da interface. Só guarda e avisa: quem aplica é o cliente. As
## opções valem para todos os personagens.
##   options.scaleChanged.connect(_onScaleChanged)
##   options.savePath = 'user://options.cfg'
##   options.restore()
##
## Nada pega o foco: as teclas continuam com o jogo.

signal scaleChanged(part: Part, factor: float)

## INTERFACE é o que fica sempre na tela (as barras do jogador, o monstro
## selecionado e os botões do alto), e WINDOWS, o que abre e a dica de item.
enum Part { INTERFACE, WINDOWS, SHORTCUTS, CHAT, DIALOG }

const SCALE_MIN := 0.6
const SCALE_MAX := 2.0
const SCALE_STEP := 0.1
const SECTION := 'scale'
## As chaves do arquivo.
const KEYS: Dictionary[Part, String] = {Part.INTERFACE: 'interface', Part.WINDOWS: 'windows',
		Part.SHORTCUTS: 'shortcuts', Part.CHAT: 'chat', Part.DIALOG: 'dialog'}

## Onde fica salvo ('' = não salva).
var savePath := ''

@onready var _sliders: Dictionary[Part, HSlider] = {Part.INTERFACE: %interface, Part.WINDOWS: %windows,
		Part.SHORTCUTS: %shortcuts, Part.CHAT: %chat, Part.DIALOG: %dialog}

## O que já foi avisado pelo scaleChanged.
var _scales: Dictionary[Part, float] = {}
var _dragging := false


func _ready() -> void:
	for part in _sliders:
		var slider := _sliders[part]
		_scales[part] = 1.0
		slider.min_value = SCALE_MIN
		slider.max_value = SCALE_MAX
		slider.step = SCALE_STEP
		slider.value = 1.0
		slider.value_changed.connect(_onValueChanged.bind(part))
		slider.drag_started.connect(func() -> void: _dragging = true)
		slider.drag_ended.connect(_onDragEnded.bind(part).unbind(1))
		_showValue(part)
	(%reset as Button).pressed.connect(reset)
	(%close as Button).pressed.connect(hide)


func scaleOf(part: Part) -> float:
	return _scales[part]


func setScale(part: Part, factor: float) -> void:
	_sliders[part].value = factor


## Todos os tamanhos voltam ao normal.
func reset() -> void:
	for part in _sliders:
		setScale(part, 1.0)


func _onValueChanged(_value: float, part: Part) -> void:
	_showValue(part)
	# esta janela muda junto com as outras: no meio do arrastar, a barra
	# sairia de baixo do mouse
	if _dragging and part == Part.WINDOWS:
		return
	_apply(part)
	if not _dragging:
		_save()


func _onDragEnded(part: Part) -> void:
	_dragging = false
	_apply(part)
	_save()


func _showValue(part: Part) -> void:
	var slider := _sliders[part]
	(slider.get_parent().get_node('%sValue' % slider.name) as Label).text = '%d%%' % roundi(slider.value * 100)


func _apply(part: Part) -> void:
	var factor := _sliders[part].value
	if is_equal_approx(_scales[part], factor):
		return
	_scales[part] = factor
	scaleChanged.emit(part, factor)


# --- Salvar -----------------------------------------------------------------

func restore() -> void:
	if not savePath or not FileAccess.file_exists(savePath):
		return
	var file := ConfigFile.new()
	var err := file.load(savePath)
	if err:
		push_warning('GladeOptions: não consegui ler %s (%s).' % [savePath, error_string(err)])
		return
	for part in _sliders:
		var saved: Variant = file.get_value(SECTION, KEYS[part], 1.0)
		if saved is float or saved is int:
			_sliders[part].set_value_no_signal(saved)
			_showValue(part)
			_apply(part)


func _save() -> void:
	if not savePath:
		return
	var file := ConfigFile.new()
	for part in _scales:
		file.set_value(SECTION, KEYS[part], _scales[part])
	var err := file.save(savePath)
	if err:
		push_warning('GladeOptions: não consegui salvar %s (%s).' % [savePath, error_string(err)])
