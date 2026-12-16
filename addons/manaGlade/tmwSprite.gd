class_name TmwSprite
extends Node2D
## Desenha um sprite do TMW a partir do XML original (graphics/sprites/*.xml):
## imagesets, ações, direções, quadros com deslocamento e tempo, sequências,
## <end> e <include>. A origem do nó é a posição do ser no mapa (o centro do
## tile, onde ele anda): o quadro fica centrado em x e com a base FOOT_Y abaixo
## dela (o pé, na borda de baixo do tile, como no ManaVerse).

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
## Tinta, no formato do hair.xml e do monsters.xml (o que vem depois do | do
## sprite): uma paleta por canal, separadas por ;, com as cores do escuro para
## o claro (ex.: "#8c4b41,da9041,ffffff"). As paletas vão, na ordem, para os
## canais que o imageset pede no src (ex.: "monster-flower.png|R"), como no
## Dye::instantiate do ManaVerse. Vazio = sem tinta.
@export var dye := '':
	set(value):
		dye = value
		_updateDye()

## Ação atual (stand, walk, sit, dead, attack...).
var action := 'stand'
## Direção atual (down, left, up, right).
var direction := 'down'

## Quanto o pé (a base do quadro) fica abaixo da origem: meio tile. No
## ManaVerse, a posição do ser em pixels é o meio da borda de baixo do tile, e
## o quadro tem a base nela; aqui, a origem é o centro do tile (o cellCenter).
const FOOT_Y := 16

const DYE_SHADER := preload("res://addons/manaGlade/dye.gdshader")
## Os canais da tinta, na ordem das linhas das paletas do dye.gdshader.
const DYE_CHANNELS := 'RGYBMCW'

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

## O que sai da leitura de um XML (com os incluídos), guardado para os outros
## sprites iguais: só é lido, ninguém muda.
class Parsed:
	var actions: Dictionary[String, Dictionary] = {}
	var dyeSlots: Array[PackedStringArray] = []

## "xml#variante" → o XML já lido (cada um é lido do disco uma vez só)
static var _parsed: Dictionary[String, Parsed] = {}

## ação → direção → {frames: Array[Frame], end: bool} (compartilhado: não mude)
var _actions: Dictionary[String, Dictionary] = {}
var _frames: Array[Frame] = []
var _end := false
var _index := 0
var _time := 0.0
## A velocidade da animação (2 = o dobro). O play() a ajusta.
var speedScale := 1.0
## Os canais de tinta de cada imageset, como no src: "W", ou já com a paleta
## ("W:#ffffff,000000"). Compartilhado: não mude.
var _dyeSlots: Array[PackedStringArray] = []
var _ghost: TmwGhost
## O material da tinta (null = sem tinta).
var _dyeMaterial: ShaderMaterial
## O ser aparecendo ou sumindo ([method TmwBeing.fadeIn]): a parte dos pixels
## pintados, no padrão do fantasma (1 = todos). A sombra só desbota.
var fade := 1.0:
	set(value):
		fade = value
		_applyFade()


func _ready() -> void:
	_ghost = TmwGhost.new(_paint)
	add_child(_ghost, false, INTERNAL_MODE_BACK)
	_load()


## Troca a ação e a direção. Só recomeça a animação se mudou (ou com [param restart]).
## Com [param length] (em segundos), a animação é esticada ou apertada para
## durar isso (ex.: o golpe, que dura o amotion do servidor, como no ManaVerse);
## sem, ela anda no tempo do XML.
func play(newAction: String, newDirection := direction, restart := false, length := 0.0) -> void:
	if newAction == action and newDirection == direction and not restart:
		return
	action = newAction
	direction = newDirection
	_pick()
	var total := duration()
	speedScale = total / length if length > 0.0 and total > 0.0 else 1.0


## Quanto a animação atual dura no tempo do XML, em segundos (a soma dos
## tempos dos quadros; 0 = quadro parado).
func duration() -> float:
	var total := 0.0
	for frame in _frames:
		total += frame.delay
	return total


## Quantos quadros a animação da ação [param actionName] tem na direção
## [param dir] (sem mudar o que o sprite mostra; ação que não existe = a stand,
## como no play).
func frameCountOf(actionName: String, dir := direction) -> int:
	return _animOf(actionName, dir).get('frames', []).size()


## O tempo do XML de cada quadro da ação [param actionName] na direção
## [param dir], em segundos (0 = o quadro fica parado), sem mudar o que o
## sprite mostra (ação que não existe = a stand, como no play).
func delaysOf(actionName: String, dir := direction) -> PackedFloat32Array:
	var delays := PackedFloat32Array()
	for frame: Frame in _animOf(actionName, dir).get('frames', []):
		delays.append(frame.delay)
	return delays


## Quanto a ação [param actionName] dura no tempo do XML, em segundos (como
## o [method duration], sem mudar o que o sprite mostra).
func durationOf(actionName: String, dir := direction) -> float:
	var total := 0.0
	for delay in delaysOf(actionName, dir):
		total += delay
	return total


## Mostra o quadro [param index] da ação [param newAction] na direção
## [param newDirection] e para nele, para quem anima quadro a quadro (o golpe
## do jogador, que acerta o impacto com o servidor). O índice fica entre o
## primeiro e o último quadro. O play() com outra ação volta a animar.
func showFrame(newAction: String, newDirection: String, index: int) -> void:
	if newAction != action or newDirection != direction:
		action = newAction
		direction = newDirection
		_pick()
	speedScale = 0.0
	if _frames.is_empty():
		return
	index = clampi(index, 0, _frames.size() - 1)
	if index != _index:
		_index = index
		_time = 0.0
		queue_redraw()


## Mostra o mesmo quadro de [param other] (a ação, a direção e o tempo), para
## uma camada que entrou no meio da animação (ex.: a roupa equipada andando)
## não ficar fora de passo com o corpo.
func syncTo(other: TmwSprite) -> void:
	action = other.action
	direction = other.direction
	_pick()
	speedScale = other.speedScale
	if not _frames.is_empty():
		_index = mini(other._index, _frames.size() - 1)
		_time = other._time


## Retângulo do quadro atual, nas coordenadas do nó (vazio sem quadro).
func frameRect() -> Rect2:
	if _frames.is_empty():
		return Rect2()
	var frame := _frames[_index]
	var iset := frame.imageset
	var pos := Vector2(-iset.size.x / 2.0, FOOT_Y - iset.size.y) + iset.offset + frame.offset
	return Rect2(pos.floor(), iset.size)


## Textura do quadro atual (null sem quadro). Com o [method frameRegion], é o
## que o _draw desenha no [method frameRect] (ex.: para copiar o quadro num Sprite3D).
func frameTexture() -> Texture2D:
	return null if _frames.is_empty() else _frames[_index].imageset.texture


## Região do quadro atual na [method frameTexture], em pixels (vazia sem quadro).
func frameRegion() -> Rect2:
	if _frames.is_empty():
		return Rect2()
	var frame := _frames[_index]
	var iset := frame.imageset
	var cell := Vector2i(frame.index % iset.columns, frame.index / iset.columns)
	return Rect2(cell * iset.size, iset.size)


func _process(delta: float) -> void:
	if _frames.size() < 2 or _frames[_index].delay <= 0.0:
		return
	_time += delta * speedScale
	# o quadro sem tempo não passa: é nele que a animação para
	while _frames[_index].delay > 0.0 and _time >= _frames[_index].delay:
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
	_paint(self)
	_ghost.queue_redraw()


func _paint(canvas: CanvasItem) -> void:
	if _frames.is_empty():
		return
	canvas.draw_texture_rect_region(frameTexture(), frameRect(), frameRegion())


## A animação da ação na direção: {frames, end} (ação que não existe = a
## stand; direção que não existe = a default).
func _animOf(actionName: String, dir: String) -> Dictionary:
	var anims: Dictionary = _actions.get(actionName, _actions.get('stand', {}))
	return anims.get(dir, anims.get('default', {}))


func _pick() -> void:
	var anim := _animOf(action, direction)
	_frames.assign(anim.get('frames', []))
	_end = anim.get('end', false)
	_index = 0
	_time = 0.0
	queue_redraw()


## Monta o material da tinta: liga as paletas aos canais dos imagesets (no
## primeiro imageset que pede um canal, ele vale) e desenha as paletas numa
## textura de 256 x 7 para o dye.gdshader.
func _updateDye() -> void:
	var palettes := dye.trim_prefix('|').split(';')
	var byChannel: Dictionary[int, PackedColorArray] = {}
	for slots in _dyeSlots:
		var next := 0  # a paleta do dye que vai para o próximo canal sem cor
		for slot in slots:
			var channel := DYE_CHANNELS.find(slot.left(1))
			var palette := ''
			if slot.length() == 1:
				palette = palettes[next] if dye and next < palettes.size() else ''
				next += 1
			elif slot[1] == ':':
				palette = slot.substr(2)
			if channel >= 0 and palette and not byChannel.has(channel):
				byChannel[channel] = readPalette(palette)
	_dyeMaterial = null
	material = null
	if not byChannel.is_empty():
		_dyeMaterial = _newDyeMaterial(byChannel)
		material = _dyeMaterial
	if _ghost:
		_ghost.setDye(_dyeMaterial)
	_applyFade()


func _newDyeMaterial(byChannel: Dictionary[int, PackedColorArray]) -> ShaderMaterial:
	var image := Image.create_empty(256, DYE_CHANNELS.length(), false, Image.FORMAT_RGB8)
	var mask := 0
	for channel in byChannel:
		mask |= 1 << channel
		for x in 256:
			image.set_pixel(x, channel, paletteColor(byChannel[channel], x))
	var shader := ShaderMaterial.new()
	shader.shader = DYE_SHADER
	shader.set_shader_parameter('palettes', ImageTexture.create_from_image(image))
	shader.set_shader_parameter('channels', mask)
	return shader


## Sem tinta, o sprite só ganha um material enquanto aparece ou some.
func _applyFade() -> void:
	if fade < 1.0 and not material:
		var faded := ShaderMaterial.new()
		faded.shader = DYE_SHADER
		material = faded
	elif fade >= 1.0 and material != _dyeMaterial:
		material = _dyeMaterial
	if material:
		(material as ShaderMaterial).set_shader_parameter('density', fade)
	if _ghost:
		_ghost.setFade(fade)


## Aplica a tinta numa cópia de [param image], com a mesma regra do
## dye.gdshader (ver lá), para quando não dá para usar o shader (ex.: o ícone
## de um item num controle). [param slots] são os canais já com a paleta, como
## no image do items.xml, separados por ; (ex.: "G:#22ff22" ou
## "W:#ffffff,000000;R:#ff0000"). Sem canal com paleta, devolve a imagem igual.
static func dyeImage(image: Image, slots: String) -> Image:
	var byChannel: Dictionary[int, PackedColorArray] = {}
	for slot in slots.split(';', false):
		var channel := DYE_CHANNELS.find(slot.left(1))
		if channel >= 0 and slot.length() > 2 and slot[1] == ':' and not byChannel.has(channel):
			byChannel[channel] = readPalette(slot.substr(2))
	if byChannel.is_empty():
		return image
	# as cores das 256 intensidades de cada canal, calculadas uma vez
	var tables: Dictionary[int, PackedColorArray] = {}
	for channel in byChannel:
		var table := PackedColorArray()
		for x in 256:
			table.append(paletteColor(byChannel[channel], x))
		tables[channel] = table
	var out := image.duplicate() as Image
	if out.is_compressed():
		out.decompress()
	out.convert(Image.FORMAT_RGBA8)
	for y in out.get_height():
		for x in out.get_width():
			var c := out.get_pixel(x, y)
			var r := c.r8
			var g := c.g8
			var b := c.b8
			var cmax := maxi(r, maxi(g, b))
			var cmin := mini(r, mini(g, b))
			var total := r + g + b
			if cmax == 0 or not (cmin == cmax or (cmin == 0 and (total == cmax or total == 2 * cmax))):
				continue
			var i := int(r > 0) | (int(g > 0) << 1) | (int(b > 0) << 2)
			if tables.has(i - 1):
				var color := tables[i - 1][cmax]
				color.a = c.a
				out.set_pixel(x, y, color)
	return out


## As cores de uma paleta ("#8c4b41,da9041,ffffff"). As paletas com nome
## (sem #) do ManaVerse não são suportadas.
static func readPalette(text: String) -> PackedColorArray:
	var colors := PackedColorArray()
	if not text.begins_with('#'):
		push_warning('TmwSprite: paleta com nome não é suportada: %s' % text)
		return colors
	for hex in text.substr(1).split(','):
		colors.append(Color.html(hex.strip_edges().left(6)))
	return colors


## A cor da paleta na intensidade 0 a 255 (como o DyePalette::getColor do
## ManaVerse): a paleta começa no preto, e a cor k (de 1 a N) fica em 255 * k / N.
static func paletteColor(colors: PackedColorArray, intensity: int) -> Color:
	if colors.is_empty() or intensity <= 0:
		return Color.BLACK
	var scaled := intensity * colors.size()
	var i := scaled / 255
	var t := scaled % 255
	if t == 0:
		return colors[i - 1]
	var previous := colors[i - 1] if i > 0 else Color.BLACK
	return previous.lerp(colors[i], t / 255.0)


func _load() -> void:
	var parsed := _parse(xmlPath, variant) if xmlPath else Parsed.new()
	_actions = parsed.actions
	_dyeSlots = parsed.dyeSlots
	_pick()
	_updateDye()


## O XML [param path] lido com a variante [param variantNumber] (do disco só
## na primeira vez; as outras pegam o guardado).
static func _parse(path: String, variantNumber: int) -> Parsed:
	var key := '%s#%d' % [path, variantNumber]
	if not _parsed.has(key):
		var parsed := Parsed.new()
		var imagesets: Dictionary[String, Imageset] = {}
		_readFile(path, variantNumber, imagesets, parsed)
		# o morto para no último quadro (o fixDeadAction do ManaVerse)
		for anim: Dictionary in parsed.actions.get('dead', {}).values():
			if anim.frames:
				(anim.frames[-1] as Frame).delay = 0.0
		_parsed[key] = parsed
	return _parsed[key]


## Lê um XML do sprite (e os incluídos). Como no ManaVerse, o primeiro
## imageset e a primeira ação com um nome valem; os repetidos são ignorados.
static func _readFile(path: String, variantNumber: int, imagesets: Dictionary[String, Imageset], parsed: Parsed) -> void:
	var root := TmxMap.readXml(path)
	if root == null or root.name != 'sprite':
		push_error('TmwSprite: não é um sprite do TMW: %s' % path)
		return
	# os src são relativos à raiz dos dados (a pasta que tem a graphics/)
	var dataRoot := path.left(path.rfind('/graphics/') + 1)
	var variants := root.attrInt('variants')
	var variantOffset := (variantNumber % variants) * root.attrInt('variant_offset') if variants > 0 else 0
	for node in root.children:
		match node.name:
			'imageset':
				var isetName := node.attr('name')
				if imagesets.has(isetName):
					continue
				var iset := Imageset.new()
				# o que vem depois do | são os canais da tinta
				var src := node.attr('src').get_slice('|', 0)
				if node.attr('src').contains('|'):
					parsed.dyeSlots.append(node.attr('src').get_slice('|', 1).split(';', false))
				iset.texture = TmwData.texture(dataRoot + src)
				if iset.texture == null:
					push_error('TmwSprite: imagem não encontrada: %s' % (dataRoot + src))
					continue
				iset.size = Vector2i(node.attrInt('width'), node.attrInt('height'))
				iset.offset = Vector2(node.attrInt('offsetX'), node.attrInt('offsetY'))
				iset.columns = maxi(1, iset.texture.get_width() / iset.size.x)
				imagesets[isetName] = iset
			'include':
				# como no ManaVerse, relativo à graphics/sprites/, e não à pasta
				# do XML (ex.: o equipment/leg/long-pants-male.xml inclui o
				# player_male_base.xml)
				_readFile(dataRoot.path_join('graphics/sprites').path_join(node.attr('file')), variantNumber, imagesets, parsed)
			'action':
				var actionName := node.attr('name')
				var iset: Imageset = imagesets.get(node.attr('imageset'))
				if parsed.actions.has(actionName) or iset == null:
					continue
				var anims := {}
				for anim in node.children:
					if anim.name == 'animation':
						anims[anim.attr('direction', 'default')] = _readAnimation(anim, iset, variantOffset)
				parsed.actions[actionName] = anims


static func _readAnimation(anim: TmxMap.XmlNode, iset: Imageset, variantOffset: int) -> Dictionary:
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


static func _frame(iset: Imageset, index: int, offset: Vector2, delay: float) -> Frame:
	var frame := Frame.new()
	frame.imageset = iset
	frame.index = index
	frame.offset = offset
	frame.delay = delay
	return frame
