class_name TmwMinimap
extends Control
## O mini mapa: um pedaço de tamanho fixo (o do nó) do mapa em tons de cinza, que
## rola com o jogador. O clique anda até o lugar. A imagem é a dos dados
## (graphics/minimaps/) ou, sem ela, a do [method TmxMap.renderMinimap]. Ver
## docs/cliente-tmwBr.md, "Interface". O mapa inteiro é o [TmwWholeMap].

## Onde ficam as imagens dos dados (o do ManaVerse), para o mapa sem a
## propriedade minimap.
const FILE := 'graphics/minimaps/%s.png'
const BACKGROUND := Color(0, 0, 0, 0.6)
const BORDER := Color(0, 0, 0, 0.8)
const PLAYER := Color(1, 0.85, 0.2)

var _map: TmxMap
var _player: TmwPlayer
var _control: TmwControl
var _texture: Texture2D
## A posição do jogador no último desenho.
var _drawnAt := Vector2.INF
## Quantos pixels da tela tem cada um da imagem.
var _zoom := 1.0

## .tmx → imagem montada, para voltar a um mapa não montar de novo.
static var _rendered: Dictionary[String, Texture2D] = {}


## Uma vez, antes do [method PlayerSession.enter].
func setup(map: TmxMap, player: TmwPlayer, control: TmwControl) -> void:
	_map = map
	_player = player
	_control = control


## O [TmxMap] trocou de mapa.
func refresh() -> void:
	_texture = _textureOf(_map)
	queue_redraw()


func _process(_delta: float) -> void:
	if _texture and is_visible_in_tree() and _player.position != _drawnAt:
		queue_redraw()


## O tile no ponto [param point] do mini mapa (pode ser fora do mapa).
func cellAt(point: Vector2) -> Vector2i:
	return Vector2i(((point - _origin()) / _pixelsPerTile()).floor())


## O ponto do mini mapa em que fica o [param pos] (coordenadas do mapa).
func pointOf(pos: Vector2) -> Vector2:
	return _origin() + _toImage(pos)


func _gui_input(event: InputEvent) -> void:
	if event is not InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if not _texture or not _control.isFree():
		return
	var cell := cellAt(event.position)
	if _map.grid().has(cell):
		_control.cancel()
		_control.walkTo(cell)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	if _texture:
		_drawnAt = _player.position
		var origin := _origin()
		var shown := Rect2(origin, _imageSize()).intersection(Rect2(Vector2.ZERO, size))
		draw_texture_rect_region(_texture, shown, Rect2((shown.position - origin) / _zoom, shown.size / _zoom))
		var point := pointOf(_drawnAt)
		var radius := 2.5 * maxf(_zoom, 1.0)
		draw_circle(point, radius + 1.0, Color.BLACK)
		draw_circle(point, radius, PLAYER)
	draw_rect(Rect2(Vector2.ZERO, size), BORDER, false, 2.0)


## Onde fica o canto da imagem: o jogador no centro, sem passar das beiradas do
## mapa. O mapa menor que o mini mapa fica parado, no centro.
func _origin() -> Vector2:
	var image := _imageSize()
	var origin := (size / 2 - _toImage(_player.position)).clamp(size - image, Vector2.ZERO)
	for axis in 2:
		if image[axis] <= size[axis]:
			origin[axis] = (size[axis] - image[axis]) / 2
	return origin.round()


func _toImage(pos: Vector2) -> Vector2:
	return pos / Vector2(_map.tileSize) * _pixelsPerTile()


## O tamanho da imagem na tela.
func _imageSize() -> Vector2:
	return _texture.get_size() * _zoom


## A imagem dos dados pode ter outra escala.
func _pixelsPerTile() -> Vector2:
	return _imageSize() / Vector2(_map.mapSize)


static func _textureOf(map: TmxMap) -> Texture2D:
	for file: String in [map.properties.get('minimap', ''), FILE % map.tmxPath.get_file().get_basename()]:
		var texture := TmwData.texture(TmwData.path(file)) if file else null
		if texture:
			return texture
	if not _rendered.has(map.tmxPath):
		var image := map.renderMinimap()
		_rendered[map.tmxPath] = ImageTexture.create_from_image(image) if image else null
	return _rendered[map.tmxPath]
