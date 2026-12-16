@abstract
class_name TmwBeing
extends Node2D
## O desenho de um ser do mapa (TmwNpc, TmwMob, TmwOtherPlayer e TmwFloorItem):
## o que eles têm em comum é o nome, que aparece com o mouse em cima, o
## destaque, a marca de seleção embaixo do pé e a área do mouse. O estado
## (quem ele é, a seleção) fica no [member model], que cada um cria no _init. A
## origem é o centro do tile (onde o ser anda), e o pé fica um pouco abaixo
## ([method foot]).
##
## A área usa o picking de física da Godot (o ser liga o
## [member Viewport.physics_object_picking] da viewport dele): ela só diz se o
## mouse está em cima ([member GladeBeing.hovered]). Quem decide o que o clique faz é a
## cena, que pergunta isso ao ser.

## Camada de física da área do mouse (a 32).
const PICK_LAYER := 1 << 31
const HOVER := Color(1.25, 1.25, 1.25)
## Tamanho da marca de seleção (uma elipse em volta do pé), em pixels.
const MARK_SIZE := Vector2(15, 7)
## Quanto o ser leva para aparecer ou sumir, em segundos (ver [method fadeIn]).
const FADE_TIME := 0.4

## O ser como a lógica o vê.
var model: GladeBeing
## O nome mostrado (o do [member model]).
var displayName: String:
	get:
		return model.displayName
	set(value):
		model.displayName = value

var _label: Label
## A fala sobre a cabeça (ver [method say]).
var _speech: TmwSpeech
## O emote sobre a cabeça (ver [method emote]).
var _emote: TmwEmote
var _area: Area2D
## Os efeitos de partículas do ser (o particlefx dos XML; ver _addEffects).
var _effects: Array[TmwParticles] = []
## O retângulo dos sprites (ver _setupBeing).
var _rect := Rect2()
## De 0 (sumido) a 1 (inteiro): os sprites no padrão do fantasma, e o resto
## (nome, fala, efeitos) desbotado. Ver [method fadeIn].
var fade := 1.0:
	set(value):
		fade = value
		_applyFade()
## Está sumindo ([method fadeOut]): já não é do jogo, nem recebe o mouse.
var leaving := false
var _fadeTween: Tween
## Nunca usada: sem ela, a Godot vaza os scripts ao sair (docs/cenas-de-teste.md,
## "Vazamento na saída").
@warning_ignore("unused_private_class_variable")
var _leakGuard: TmwMob


## O centro do corpo (dos sprites), em coordenadas globais: é para onde o
## jogador aponta o mouse. Sem sprite, a origem.
func bodyCenter() -> Vector2:
	return to_global(_rect.get_center())


## Onde o ser toca o chão, em relação à origem: a base dos sprites
## ([constant TmwSprite.FOOT_Y] abaixo). Fica ali a marca de seleção e o nome,
## e o espelho 3D põe o ser de pé nesse ponto.
func foot() -> Vector2:
	return Vector2(0, TmwSprite.FOOT_Y)


## Põe o nome e a área do mouse do tamanho de [param rect] (o retângulo dos
## sprites, em volta da origem). Chame no _ready, depois de criar os sprites.
func _setupBeing(rect: Rect2) -> void:
	_rect = rect
	model.lookChanged.connect(_refreshLook)
	_label = Label.new()
	_label.visible = false
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override('font_size', 11)
	_label.add_theme_constant_override('outline_size', 3)
	_label.add_theme_color_override('font_outline_color', Color.BLACK)
	_label.size = Vector2(200, 16)
	_label.position = Vector2(-100, 0) + foot()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.z_index = TmwGhost.Z + 1  # o nome não some atrás do cenário
	add_child(_label)
	_refreshLook()

	if not rect.has_area():
		return
	_area = Area2D.new()
	# só para o mouse: o picking só acha áreas com alguma camada, e a área
	# não procura nada (área não empurra corpos)
	_area.collision_layer = PICK_LAYER
	_area.collision_mask = 0
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = rect.size
	shape.position = rect.get_center()
	_area.add_child(shape)
	add_child(_area)
	_area.mouse_entered.connect(_hover.bind(true))
	_area.mouse_exited.connect(_hover.bind(false))
	get_viewport().physics_object_picking = true
	get_viewport().physics_object_picking_first_only = true
	get_viewport().physics_object_picking_sort = true  # o z_index da área desempata
	_updatePickable()


## Os arquivos dos <particlefx> de um <monster> ou <npc>.
static func _readEffects(node: TmxMap.XmlNode) -> Array[String]:
	var files: Array[String] = []
	for child in node.children:
		if child.name == 'particlefx':
			files.append(TmwData.path(child.text.strip_edges()))
	return files


## Cria os efeitos de [param files], por cima dos sprites.
func _addEffects(files: Array) -> void:
	for file: String in files:
		var effect := TmwParticles.create(file)
		if effect:
			add_child(effect)
			_effects.append(effect)


## Fala [param text] sobre a cabeça (o npctalk, ou o chat do outro jogador).
func say(text: String) -> void:
	if not _speech:
		_speech = TmwSpeech.new()
		add_child(_speech)
		_speech.place(_rect.position.y)
	_speech.say(text)


## Mostra o emote [param id] (do emotes.xml) sobre a cabeça.
func emote(id: int) -> void:
	if not _emote:
		_emote = TmwEmote.new()
		add_child(_emote)
		_emote.place(_rect.position.y)
	_emote.showEmote(id)


## Aparece aos poucos, no padrão de pixels do fantasma (docs/cliente-tmwBr.md,
## "Aparecer e sumir"). Chame depois de pô-lo no mapa.
func fadeIn() -> void:
	fade = 0.0
	_fadeTo(1.0)


## Some aos poucos, como o [method fadeIn] ao contrário, e sai da árvore no fim.
func fadeOut() -> void:
	leaving = true
	_updatePickable()
	_fadeTo(0.0).finished.connect(queue_free)


func _fadeTo(value: float) -> Tween:
	if _fadeTween:
		_fadeTween.kill()
	_fadeTween = create_tween()
	_fadeTween.tween_property(self, ^'fade', value, FADE_TIME * absf(value - fade))
	return _fadeTween


## Os sprites (o emote também é um) são procurados a cada passo: a roupa do
## outro jogador pode chegar no meio.
func _applyFade() -> void:
	for sprite: TmwSprite in find_children('', 'TmwSprite', true, false):
		sprite.fade = fade
	for node: CanvasItem in [_label, _speech] + _effects:
		if node:
			node.modulate.a = fade


## A marca de seleção, atrás dos sprites (o _draw do nó vem antes dos filhos).
func _draw() -> void:
	if not model.selected:
		return
	draw_set_transform(foot(), 0.0, MARK_SIZE / MARK_SIZE.x)
	draw_arc(Vector2.ZERO, MARK_SIZE.x, 0.0, TAU, 32, model.markColor, 2.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_updatePickable()
	elif what == NOTIFICATION_EXIT_TREE:
		_hover(false)


## Escondido, não recebe o mouse (a Area2D não olha a visibilidade).
func _updatePickable() -> void:
	if _area:
		_area.input_pickable = is_visible_in_tree() and not leaving
		if not _area.input_pickable:
			_hover(false)


func _hover(on: bool) -> void:
	if on == model.hovered:
		return
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if on else Input.CURSOR_ARROW)
	model.hovered = on


func _refreshLook() -> void:
	modulate = HOVER if model.hovered or model.highlighted else Color.WHITE
	if _label:
		_label.text = model.displayName
		_label.visible = model.hovered or model.highlighted or model.selected
	queue_redraw()
