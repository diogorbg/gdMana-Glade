class_name TmwWholeMap
extends TmwMinimap
## O mapa inteiro, grande, no centro da tela, enquanto uma das teclas está segurada. O
## resto é como no [TmwMinimap]: a imagem, o ponto do jogador e o clique.

## A tecla foi só tocada (o TmwClient mostra ou esconde o mini mapa).
signal tapped

## Segurar a tecla por mais que isso, em ms, abre o mapa.
const HOLD := 300
## A distância mínima até as beiradas da tela, em pixels.
const MARGIN := 24.0

## Quando a tecla desceu (-1 = solta).
var _keyAt := -1


func _ready() -> void:
	hide()
	get_viewport().size_changed.connect(_fit)


func refresh() -> void:
	super()
	_fit()


## A tecla que só mostra o mapa desceu ou subiu: abre na hora, sem o toque.
func hold(pressed: bool) -> void:
	if not pressed:
		_release()
	elif _texture:
		show()


## A tecla que também tem o toque desceu ou subiu.
func setKey(pressed: bool) -> void:
	if pressed:
		_keyAt = Time.get_ticks_msec()
		return
	if _keyAt >= 0 and not visible:
		tapped.emit()
	_release()


func _release() -> void:
	_keyAt = -1
	hide()


func _notification(what: int) -> void:
	# fora da janela, o soltar da tecla não chega
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release()


func _process(delta: float) -> void:
	if _keyAt >= 0 and not visible and _texture and Time.get_ticks_msec() - _keyAt >= HOLD:
		show()
	super(delta)


## O maior zoom inteiro que cabe na tela (os pixels ficam todos iguais); o mapa
## maior que ela encolhe.
func _fit() -> void:
	if not _texture:
		return
	var screen := get_viewport_rect().size
	var room := (screen - Vector2.ONE * 2 * MARGIN) / _texture.get_size()
	_zoom = minf(room.x, room.y)
	if _zoom >= 1.0:
		_zoom = floorf(_zoom)
	texture_filter = TEXTURE_FILTER_PARENT_NODE if _zoom >= 1.0 else TEXTURE_FILTER_LINEAR
	size = _imageSize()
	position = ((screen - size) / 2).round()
	queue_redraw()
