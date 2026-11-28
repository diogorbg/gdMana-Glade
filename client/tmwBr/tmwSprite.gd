class_name TmwSprite
extends Node2D
## Desenha um sprite do TMW a partir do XML original (graphics/sprites/*.xml):
## imagesets, ações, direções, quadros com deslocamento e tempo, sequências,
## <end> e <include>. A origem do nó é a posição do ser no mapa (no TMW, o
## centro do tile): o quadro fica centrado em x e com a base nessa altura.

# as divisões inteiras daqui são de propósito (índices dos quadros)
@warning_ignore_start("integer_division")

## XML do sprite (vazio = não desenha nada).
@export_file("*.xml") var xmlPath := '':
	set(value):
		xmlPath = value
		if is_inside_tree():
			_load()
## Variante do sprite (o variant do npcs.xml): nos XML com variants, soma
## variante * variant_offset aos índices dos quadros.
@export var variant := 0:
	set(value):
		variant = value
		if is_inside_tree():
			_load()
## Cores da tinta (canal W do TMW, como no hair.xml), do escuro para o claro.
## Vazio = sem tinta.
@export var dye := PackedColorArray():
	set(value):
		dye = value
		_updateDye()

## Ação atual (stand, walk, sit, dead, attack...).
var action := 'stand'
## Direção atual (down, left, up, right).
var direction := 'down'

const DYE_SHADER := preload("res://client/tmwBr/dye.gdshader")

## Um quadro: o imageset, o índice nele, o deslocamento e o tempo (0 = fica parado).
class Frame:
	var imageset: Imageset
	var index := 0
	var offset := Vector2.ZERO
	var delay := 0.0

class Imageset:
	var texture: Texture2D
	var size := Vector2i.ZERO
	var offset := Vector2.ZERO
	var columns := 1

## ação → direção → {frames: Array[Frame], end: bool}
var _actions: Dictionary[String, Dictionary] = {}
var _frames: Array[Frame] = []
var _end := false
var _index := 0
var _time := 0.0


func _ready() -> void:
	_load()
	_updateDye()


## Troca a ação e a direção. Só recomeça a animação se mudou (ou com [param restart]).
func play(newAction: String, newDirection := direction, restart := false) -> void:
	if newAction == action and newDirection == direction and not restart:
		return
	action = newAction
	direction = newDirection
	_pick()


## Retângulo do quadro atual, nas coordenadas do nó (vazio sem quadro).
func frameRect() -> Rect2:
	if _frames.is_empty():
		return Rect2()
	var frame := _frames[_index]
	var iset := frame.imageset
	var pos := Vector2(-iset.size.x / 2.0, -iset.size.y) + iset.offset + frame.offset
	return Rect2(pos.floor(), iset.size)


func _process(delta: float) -> void:
	if _frames.size() < 2 or _frames[_index].delay <= 0.0:
		return
	_time += delta
	while _time >= _frames[_index].delay:
		_time -= _frames[_index].delay
		if _index + 1 < _frames.size():
			_index += 1
		elif _end:
			_time = 0.0
			break
		else:
			_index = 0
		queue_redraw()


func _draw() -> void:
	if _frames.is_empty():
		return
	var frame := _frames[_index]
	var iset := frame.imageset
	var cell := Vector2i(frame.index % iset.columns, frame.index / iset.columns)
	draw_texture_rect_region(iset.texture, frameRect(), Rect2(cell * iset.size, iset.size))


func _pick() -> void:
	var anims: Dictionary = _actions.get(action, _actions.get('stand', {}))
	var anim: Dictionary = anims.get(direction, anims.get('default', {}))
	_frames.assign(anim.get('frames', []))
	_end = anim.get('end', false)
	_index = 0
	_time = 0.0
	queue_redraw()


func _updateDye() -> void:
	if dye.is_empty():
		material = null
		return
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0])
	gradient.colors = PackedColorArray([Color.BLACK])
	for i in dye.size():
		gradient.add_point(float(i + 1) / dye.size(), dye[i])
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	var shader := ShaderMaterial.new()
	shader.shader = DYE_SHADER
	shader.set_shader_parameter('palette', texture)
	material = shader


func _load() -> void:
	_actions.clear()
	if xmlPath:
		var imagesets: Dictionary[String, Imageset] = {}
		_readFile(xmlPath, imagesets)
	_pick()


## Lê um XML do sprite (e os incluídos). Como no ManaVerse, o primeiro
## imageset e a primeira ação com um nome valem; os repetidos são ignorados.
func _readFile(path: String, imagesets: Dictionary[String, Imageset]) -> void:
	var root := TmxMap.readXml(path)
	if root == null or root.name != 'sprite':
		push_error('TmwSprite: não é um sprite do TMW: %s' % path)
		return
	# os src são relativos à raiz dos dados (a pasta que tem a graphics/)
	var dataRoot := path.left(path.rfind('/graphics/') + 1)
	var variants := root.attrInt('variants')
	var variantOffset := (variant % variants) * root.attrInt('variant_offset') if variants > 0 else 0
	for node in root.children:
		match node.name:
			'imageset':
				var isetName := node.attr('name')
				if imagesets.has(isetName):
					continue
				var iset := Imageset.new()
				var src := node.attr('src').get_slice('|', 0)  # o que vem depois do | é a tinta
				iset.texture = load(dataRoot + src) as Texture2D
				if iset.texture == null:
					push_error('TmwSprite: imagem não encontrada: %s' % (dataRoot + src))
					continue
				iset.size = Vector2i(node.attrInt('width'), node.attrInt('height'))
				iset.offset = Vector2(node.attrInt('offsetX'), node.attrInt('offsetY'))
				iset.columns = maxi(1, iset.texture.get_width() / iset.size.x)
				imagesets[isetName] = iset
			'include':
				_readFile(path.get_base_dir().path_join(node.attr('file')), imagesets)
			'action':
				var actionName := node.attr('name')
				var iset: Imageset = imagesets.get(node.attr('imageset'))
				if _actions.has(actionName) or iset == null:
					continue
				var anims := {}
				for anim in node.children:
					if anim.name == 'animation':
						anims[anim.attr('direction', 'default')] = _readAnimation(anim, iset, variantOffset)
				_actions[actionName] = anims


func _readAnimation(anim: TmxMap.XmlNode, iset: Imageset, variantOffset: int) -> Dictionary:
	var frames: Array[Frame] = []
	var end := false
	for node in anim.children:
		var offset := Vector2(node.attrInt('offsetX'), node.attrInt('offsetY'))
		var delay := node.attrInt('delay') / 1000.0
		match node.name:
			'frame':
				frames.append(_frame(iset, node.attrInt('index') + variantOffset, offset, delay))
			'sequence':
				for i in range(node.attrInt('start'), node.attrInt('end') + 1):
					frames.append(_frame(iset, i + variantOffset, offset, delay))
			'end':
				end = true
	return {'frames': frames, 'end': end}


func _frame(iset: Imageset, index: int, offset: Vector2, delay: float) -> Frame:
	var frame := Frame.new()
	frame.imageset = iset
	frame.index = index
	frame.offset = offset
	frame.delay = delay
	return frame
