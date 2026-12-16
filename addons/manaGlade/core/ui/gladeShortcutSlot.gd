class_name GladeShortcutSlot
extends Button
## Um espaço da barra de atalhos ([GladeShortcuts]): o ícone (ou, sem ele, a
## palavra da magia), a tecla, a quantidade, a recarga (a sombra, que encolhe de baixo
## para cima) e a barra do efeito. O que mostrar é a barra que decide; daqui
## saem o clique, o arrastar e o soltar.

## Soltaram aqui um atalho arrastado (ver [method isDrag]).
signal dropped(data: Dictionary)
## O botão direito, ou o atalho arrastado para fora da barra: ele sai.
signal removed

## A chave do atalho nos dados do arrastar, e a do espaço de onde ele saiu.
const DRAG := 'shortcut'
const DRAG_FROM := 'shortcutFrom'

## O que este espaço entrega ao ser arrastado ({} = nada).
var dragData: Dictionary = {}
## Os números do item que mudam com o jogador, para a dica (a barra troca).
var fieldsOf := func(_item: int) -> Dictionary: return {}

@onready var _key: Label = %key
@onready var _amount: Label = %amount
@onready var _recharge: ColorRect = %recharge
@onready var _effectBack: ColorRect = %effectBack
@onready var _effect: ColorRect = %effect

## Arrastando a partir daqui (para saber, no fim, se caiu fora).
var _dragging := false


## O que o inventário entrega ao arrastar o [param item].
static func itemDrag(item: int) -> Dictionary:
	return {DRAG: {item = item}}


## O que a janela de skills entrega ao arrastar a magia [param word].
static func spellDrag(word: String) -> Dictionary:
	return {DRAG: {spell = word}}


static func isDrag(data: Variant) -> bool:
	return data is Dictionary and data.get(DRAG) is Dictionary


## O que acompanha o mouse ao arrastar: o ícone ou o texto.
static func dragPreview(image: Texture2D, label: String) -> Control:
	if image:
		var picture := TextureRect.new()
		picture.texture = image
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.size = Vector2(32, 32)
		return picture
	var text := Label.new()
	text.text = label
	return text


func setKey(text: String) -> void:
	_key.text = text


## [param label] é o texto sem ícone (a palavra da magia); [param amount], o que vai no
## canto ('' = nada). Indisponível, o ícone fica apagado.
func display(image: Texture2D, label: String, amount: String, available: bool) -> void:
	icon = image
	text = '' if image else label
	_amount.text = amount
	var shade := Color.WHITE if available else Color(0.4, 0.4, 0.4)
	for state in ['icon_normal_color', 'icon_hover_color', 'icon_pressed_color', 'icon_focus_color', 'font_color', 'font_hover_color']:
		add_theme_color_override(state, shade)


## O que falta da recarga e do efeito, de 0 a 1 (0 = esconde).
func setTimes(recharge: float, effect: float) -> void:
	_recharge.visible = recharge > 0.0
	_recharge.anchor_top = 1.0 - recharge
	_effectBack.visible = effect > 0.0
	_effect.anchor_right = effect


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		accept_event()
		removed.emit()


## No espaço com um item, a dica dele.
func _make_custom_tooltip(_text: String) -> Object:
	var item: int = dragData.get(DRAG, {}).get('item', 0)
	return GladeItemTip.create(item, tr('Right-click or drag out: remove'), fieldsOf.call(item)) if item else null


func _get_drag_data(_at: Vector2) -> Variant:
	if dragData.is_empty():
		return null
	_dragging = true
	set_drag_preview(dragPreview(icon, text))
	return dragData


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return isDrag(data)


func _drop_data(_at: Vector2, data: Variant) -> void:
	dropped.emit(data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _dragging:
		_dragging = false
		if not get_viewport().gui_is_drag_successful():
			removed.emit()
