class_name TmwParticles
extends Node2D
## Um efeito de partículas do TMW (graphics/particles/*.xml), com as contas do
## ManaVerse: crie com [method create] e ponha no mapa (TmxMap.addBeing) ou como
## filho de um ser. A origem do nó é a dos seres (o centro do tile), e o efeito
## sai do pé ([constant TmwSprite.FOOT_Y] abaixo). Longe da tela ou escondido,
## ele para. O que falta do original: docs/cliente-tmwBr.md, "Partículas".

# as divisões inteiras daqui são de propósito (índices dos quadros)
@warning_ignore_start("integer_division")

## O passo do motor de partículas do ManaVerse.
const STEP := 0.01
const SIN45 := 0.707106781
## A altura em que a partícula some no céu.
const SKY := 800.0
## Os emissores soltam partículas a cada tantos passos (o particleEmitterSkip + 1).
const EMIT_EVERY := 2
## O máximo de partículas de um efeito.
const MAX_PARTICLES := 400
## Os passos que um quadro lento recupera; o resto do atraso se perde.
const MAX_STEPS := 10
## Até quantos pixels fora da tela o efeito continua andando: o alcance do maior
## (a aura do soulmenhir, uns 170) e uma folga. Maior, só gasta processador.
const MARGIN := 192.0

## As propriedades do <emitter>: o nome no XML → [a variável do Emitter, o valor
## de quem não a tem]. "randomnes" é erro antigo do TMW, que os XML usam.
const PROPS: Dictionary[String, Array] = {
	'position-x': ['posX', 0.0], 'position-y': ['posY', 0.0], 'position-z': ['posZ', 0.0],
	'horizontal-angle': ['angleH', 0.0], 'vertical-angle': ['angleV', 0.0], 'power': ['power', 0.0],
	'gravity': ['gravity', 0.0], 'randomnes': ['randomness', 0.0], 'randomness': ['randomness', 0.0],
	'bounce': ['bounce', 0.0], 'acceleration': ['acceleration', 0.0], 'die-distance': ['dieDistance', -1.0],
	'momentum': ['momentum', 1.0], 'lifetime': ['lifetime', -1.0], 'fade-out': ['fadeOut', 0.0],
	'fade-in': ['fadeIn', 0.0], 'alpha': ['alpha', 1.0], 'output': ['output', 1.0], 'output-pause': ['pause', 0.0],
}

## Um valor sorteado entre from e to, com a onda do change-func (o ParticleEmitterProp).
class Prop:
	var from := 0.0
	var to := 0.0
	var wave := ''
	var amplitude := 0.0
	var period := 1
	var phase := 0

	func _init(value := 0.0) -> void:
		from = value
		to = value

	func scale(factor: float) -> void:
		from *= factor
		to *= factor
		amplitude *= factor

	func value(tick: int) -> float:
		var result := from if from == to else from + (to - from) * randf()
		if not wave:
			return result
		var t := float((tick + phase) % period) / period
		match wave:
			'sine', 'sinewave':
				result += sin(TAU * t) * amplitude
			'saw', 'sawtooth':
				result += (2.0 * t - 1.0) * amplitude
			'triangle':
				result += (1.0 - 4.0 * t if t < 0.5 else 4.0 * t - 3.0) * amplitude
			'square':
				result += amplitude if t < 0.5 else -amplitude
		return result


## A imagem de uma partícula: parada, animada ou com o quadro pela direção.
class Look:
	var texture: Texture2D
	## A região de cada quadro (vazia = o <end>: a partícula fica sem imagem).
	var frames: Array[Rect2] = []
	## O tempo de cada quadro, em ms (0 = para nele).
	var delays := PackedInt32Array()
	## O quadro sai da direção da partícula (o <rotation>).
	var rotates := false

	func _init(image: Texture2D) -> void:
		texture = image


## Um <emitter> lido do XML (compartilhado: não mude).
class Emitter:
	var posX: Prop
	var posY: Prop
	var posZ: Prop
	var angleH: Prop
	var angleV: Prop
	var power: Prop
	var gravity: Prop
	var randomness: Prop
	var bounce: Prop
	var acceleration: Prop
	var dieDistance: Prop
	var momentum: Prop
	var lifetime: Prop
	var fadeOut: Prop
	var fadeIn: Prop
	var alpha: Prop
	var output: Prop
	var pause: Prop
	## As partículas andam junto com a que as soltou (o follow-parent).
	var follow := false
	var look: Look
	## Os emissores que cada partícula leva.
	var emitters: Array[Emitter] = []


## Um <particle> do XML (compartilhado: não mude).
class Source:
	var pos := Vector3.ZERO
	var lifetime := -1
	var look: Look
	var emitters: Array[Emitter] = []


class Particle:
	## x e y no chão, z a altura, a partir do pé.
	var pos := Vector3.ZERO
	## Por passo.
	var vel := Vector3.ZERO
	## Quanto andou no último passo (para as que a seguem).
	var change := Vector3.ZERO
	## A que ela segue (null = nenhuma).
	var parent: Particle
	## Anda com o nó do efeito (as do XML e as que as seguem); as outras ficam no mapa.
	var anchored := false
	## Para onde a aceleração puxa.
	var target := Vector3.ZERO
	var acceleration := 0.0
	var dieDistance := -1.0
	var momentum := 1.0
	var gravity := 0.0
	var bounce := 0.0
	var randomness := 0
	## Passos que faltam (-1 = sem fim) e os já dados.
	var left := -1
	var age := 0
	var fadeOut := 0
	var fadeIn := 0
	var alpha := 1.0
	var look: Look
	var frame := 0
	var frameTime := 0
	var emitters: Array[Emitter] = []
	## As emissões que cada emissor ainda pula (o output-pause).
	var pauses := PackedInt32Array()
	var alive := true


## caminho do XML → as partículas dele (vazio = não serve)
static var _parsed: Dictionary[String, Array] = {}
## "imagem|tinta" → a textura, já tingida
static var _textures: Dictionary[String, Texture2D] = {}

var _sources: Array[Source] = []
var _particles: Array[Particle] = []
var _rest := 0.0
var _lastPos := Vector2.ZERO
var _ghost: TmwGhost


## O efeito do XML [param path] (o caminho completo, do TmwData.path), ou null
## se ele não serve.
static func create(path: String) -> TmwParticles:
	path = path.get_slice('|', 0)
	if not _parsed.has(path):
		_parsed[path] = _read(path)
	if _parsed[path].is_empty():
		return null
	var effect := TmwParticles.new()
	effect._sources.assign(_parsed[path])
	return effect


## Recomeça o efeito.
func restart() -> void:
	_particles.clear()
	_rest = 0.0
	_lastPos = global_position
	for source in _sources:
		var p := Particle.new()
		p.anchored = true
		p.pos = source.pos
		p.target = source.pos
		p.left = source.lifetime
		p.look = source.look
		p.emitters = source.emitters
		for emitter in source.emitters:
			p.pauses.append(int(emitter.pause.value(0)))
		_particles.append(p)
	set_process(true)
	queue_redraw()


## Anda [param steps] passos de 10 ms (o _process chama; os testes também).
func advance(steps: int) -> void:
	for i in steps:
		_step()
	queue_redraw()


func _ready() -> void:
	if not _fades(_sources):
		_ghost = TmwGhost.new(_paint)
		add_child(_ghost, false, INTERNAL_MODE_BACK)
	elif get_parent() is TmwBeing:
		# o brilho não pode ter fantasma (docs/cliente-tmwBr.md, "Partículas"),
		# e o do ser o cobriria
		z_index = TmwGhost.Z
	restart()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _isNear():
		return
	if global_position != _lastPos:
		_leaveBehind()
	_rest = minf(_rest + delta, STEP * MAX_STEPS)
	var steps := floori(_rest / STEP)
	if steps > 0:
		_rest -= steps * STEP
		advance(steps)
	if _particles.is_empty():
		set_process(false)


func _isNear() -> bool:
	var screen := get_canvas_transform().affine_inverse() * get_viewport_rect()
	return screen.grow(MARGIN).has_point(global_position)


## O nó andou (o ser do efeito): o que já foi solto fica onde estava no mapa.
func _leaveBehind() -> void:
	var moved := get_global_transform().basis_xform_inv(global_position - _lastPos)
	_lastPos = global_position
	for p in _particles:
		if not p.anchored:
			p.pos -= Vector3(moved.x, moved.y, 0.0)


func _step() -> void:
	var died := false
	# as que nascem neste passo entram no fim da lista e já andam nele
	var i := 0
	while i < _particles.size():
		var p := _particles[i]
		i += 1
		_move(p)
		died = died or not p.alive
	if not died:
		return
	var living: Array[Particle] = []
	for p in _particles:
		if p.alive:
			living.append(p)
		else:
			p.change = Vector3.ZERO  # quem a seguia para ali
	_particles = living


## O Particle::update e o updateSelf.
func _move(p: Particle) -> void:
	if p.left == 0:
		p.alive = false
		p.change = Vector3.ZERO
		return
	if p.look and p.look.frames.size() > 1:
		_animate(p)
	var before := p.pos
	if p.parent:
		p.pos += p.parent.change

	p.vel *= p.momentum
	if p.acceleration != 0.0:
		var dist := p.pos - p.target
		dist.x *= SIN45
		var length := dist.length()
		if length < p.dieDistance:
			p.alive = false
		if length > 0.0:
			p.vel -= dist * (p.acceleration / length)
	if p.randomness >= 10:
		var r := p.randomness
		p.vel += Vector3(randi_range(-r, r - 1), randi_range(-r, r - 1), randi_range(-r, r - 1)) / 1000.0
	p.vel.z -= p.gravity
	p.pos += Vector3(p.vel.x, p.vel.y * SIN45, p.vel.z * SIN45)

	if p.left > 0:
		p.left -= 1
	p.age += 1
	if p.pos.z < 0.0:
		if p.bounce > 0.0:
			p.pos.z *= -p.bounce
			p.vel *= p.bounce
			p.vel.z = -p.vel.z
		else:
			p.alive = false
	elif p.pos.z > SKY:
		p.alive = false
	p.change = p.pos - before

	if p.emitters and (p.age - 1) % EMIT_EVERY == 0:
		for i in p.emitters.size():
			if p.pauses[i] > 0:
				p.pauses[i] -= 1
				continue
			p.pauses[i] = int(p.emitters[i].pause.value(p.age))
			_emit(p, p.emitters[i])


func _animate(p: Particle) -> void:
	var count := p.look.frames.size()
	if p.look.rotates:
		# uma fatia por quadro, a partir de baixo, girando para a direita
		p.frame = roundi(fposmod(atan2(p.vel.x, p.vel.y), TAU) / (TAU / count)) % count
		return
	p.frameTime += 10
	while p.look.delays[p.frame] > 0 and p.frameTime > p.look.delays[p.frame]:
		p.frameTime -= p.look.delays[p.frame]
		p.frame = (p.frame + 1) % count


## O ParticleEmitter::createParticles.
func _emit(from: Particle, e: Emitter) -> void:
	var tick := from.age
	for i in int(e.output.value(tick)):
		if _particles.size() >= MAX_PARTICLES:
			return
		var p := Particle.new()
		p.pos = from.pos + Vector3(e.posX.value(tick), e.posY.value(tick), e.posZ.value(tick))
		var angleH := e.angleH.value(tick)
		var angleV := e.angleV.value(tick)
		p.vel = Vector3(cos(angleH) * cos(angleV), sin(angleH) * cos(angleV), sin(angleV)) * e.power.value(tick)
		p.target = from.target
		p.acceleration = e.acceleration.value(tick)
		p.dieDistance = e.dieDistance.value(tick)
		p.momentum = e.momentum.value(tick)
		p.gravity = e.gravity.value(tick)
		p.bounce = e.bounce.value(tick)
		p.randomness = int(e.randomness.value(tick))
		p.left = int(e.lifetime.value(tick))
		p.fadeOut = int(e.fadeOut.value(tick))
		p.fadeIn = int(e.fadeIn.value(tick))
		p.alpha = e.alpha.value(tick)
		p.look = e.look
		p.emitters = e.emitters
		p.pauses.resize(e.emitters.size())
		if e.follow:
			p.parent = from
			p.anchored = from.anchored
		_particles.append(p)


func _draw() -> void:
	_paint(self)
	if _ghost:
		_ghost.queue_redraw()


## O ImageParticle::draw: centrada no ponto, subindo com a altura.
func _paint(canvas: CanvasItem) -> void:
	eachVisible(func(texture: Texture2D, rect: Rect2, region: Rect2, alpha: float) -> void:
		canvas.draw_texture_rect_region(texture, rect, region, Color(1, 1, 1, alpha)))


## Chama [param paint] com (textura, retângulo em volta da origem, região na
## textura, opacidade) para cada partícula à vista, na ordem do desenho.
func eachVisible(paint: Callable) -> void:
	for p in _particles:
		if p.look == null or not p.look.frames[p.frame].has_area():
			continue
		var alpha := p.alpha
		if p.left >= 0 and p.left < p.fadeOut:
			alpha *= float(p.left) / p.fadeOut
		if p.age < p.fadeIn:
			alpha *= float(p.age) / p.fadeIn
		if alpha <= 0.0:
			continue
		var region := p.look.frames[p.frame]
		var corner := Vector2(p.pos.x, TmwSprite.FOOT_Y + p.pos.y - p.pos.z).floor() - (region.size / 2.0).floor()
		paint.call(p.look.texture, Rect2(corner, region.size), region, alpha)


## Se algo em [param list] (Source ou Emitter) aparece ou some aos poucos: é um
## brilho ou água, e não um objeto (o ninho e as abelhas).
static func _fades(list: Array) -> bool:
	for node in list:
		for e: Emitter in node.emitters:
			if e.fadeIn.to > 0.0 or e.fadeOut.to > 0.0 or e.alpha.from < 1.0 or _fades([e]):
				return true
	return false


# --- Leitura do XML -----------------------------------------------------------

static func _read(path: String) -> Array[Source]:
	var sources: Array[Source] = []
	var root := TmxMap.readXml(path)
	if root == null or root.name != 'effect':
		push_warning('TmwParticles: efeito não encontrado: %s' % path)
		return sources
	# as imagens são relativas à raiz dos dados (a pasta que tem a graphics/)
	var dataRoot := path.left(path.rfind('/graphics/') + 1)
	for node in root.children:
		if node.name != 'particle':
			continue
		var source := Source.new()
		source.pos = Vector3(float(node.attr('position-x')), float(node.attr('position-y')), float(node.attr('position-z')))
		source.lifetime = node.attrInt('lifetime', -1)
		for kind: String in ['animation', 'rotation', 'image']:
			var child := node.child(kind)
			if child:
				source.look = _readImage(child.text.strip_edges(), dataRoot) if kind == 'image' else _readFrames(child, dataRoot)
				break
		for child in node.children:
			if child.name == 'emitter':
				source.emitters.append(_readEmitter(child, dataRoot))
		sources.append(source)
	return sources


static func _readEmitter(node: TmxMap.XmlNode, dataRoot: String) -> Emitter:
	var e := Emitter.new()
	for entry: Array in PROPS.values():
		e.set(entry[0], Prop.new(entry[1]))
	var image: Look
	var rotation_: Look
	var animation: Look
	for child in node.children:
		match child.name:
			'property':
				var propName := child.attr('name')
				if propName == 'image':
					if image == null:
						image = _readImage(child.attr('value'), dataRoot)
				elif propName == 'follow-parent':
					e.follow = child.attr('value', '1') in ['1', 'true']
				elif PROPS.has(propName):
					e.set(PROPS[propName][0], _readProp(child, PROPS[propName][1]))
				else:
					push_warning('TmwParticles: propriedade desconhecida no emissor: %s' % propName)
			'emitter':
				e.emitters.append(_readEmitter(child, dataRoot))
			'rotation':
				rotation_ = _readFrames(child, dataRoot)
			'animation':
				animation = _readFrames(child, dataRoot)
	e.look = image if image else (rotation_ if rotation_ else animation)
	# os ajustes do ParticleEmitter na leitura
	for prop: Prop in [e.posY, e.posZ]:
		prop.scale(SIN45)
	for prop: Prop in [e.angleH, e.angleV]:
		prop.scale(PI / 180.0)
	for child in node.children:
		match child.attr('name'):
			'lifetime':
				e.lifetime.from += 1.0
			'output':
				e.output.to += 1.0  # o sorteio trunca: sem isso, o max nunca sairia
	return e


static func _readProp(node: TmxMap.XmlNode, default: float) -> Prop:
	var value := float(node.attr('value', str(default)))
	var prop := Prop.new()
	prop.from = float(node.attr('min', str(value)))
	prop.to = float(node.attr('max', str(value)))
	prop.wave = node.attr('change-func')
	if prop.wave == 'none':
		prop.wave = ''
	prop.amplitude = float(node.attr('change-amplitude'))
	prop.period = maxi(1, node.attrInt('change-period'))
	prop.phase = node.attrInt('change-phase')
	return prop


## A imagem inteira, parada ("caminho.png" ou "caminho.png|W:#00ffff").
static func _readImage(src: String, dataRoot: String) -> Look:
	var texture := _textureOf(src, dataRoot)
	if texture == null:
		return null
	var look := Look.new(texture)
	look.frames.append(Rect2(Vector2.ZERO, texture.get_size()))
	look.delays.append(0)
	return look


## Os quadros do <animation> ou do <rotation> (null = sem nenhum).
static func _readFrames(node: TmxMap.XmlNode, dataRoot: String) -> Look:
	var texture := _textureOf(node.attr('imageset'), dataRoot)
	if texture == null:
		return null
	var look := Look.new(texture)
	look.rotates = node.name == 'rotation'
	var size := Vector2i(maxi(1, node.attrInt('width')), maxi(1, node.attrInt('height')))
	var columns := maxi(1, texture.get_width() / size.x)
	for child in node.children:
		var first := -1
		var last := -1
		match child.name:
			'frame':
				first = child.attrInt('index')
				last = first
			'sequence':
				first = child.attrInt('start')
				last = child.attrInt('end')
			'end':
				look.frames.append(Rect2())
				look.delays.append(0)
				continue
			_:
				continue
		for index in range(first, last + 1):
			look.frames.append(Rect2(Vector2i(index % columns, index / columns) * size, size))
			look.delays.append(child.attrInt('delay'))
	return look if look.frames else null


static func _textureOf(src: String, dataRoot: String) -> Texture2D:
	var key := dataRoot + src
	if not _textures.has(key):
		var texture := TmwData.texture(dataRoot + src.get_slice('|', 0))
		if texture == null:
			push_warning('TmwParticles: imagem não encontrada: %s' % key)
		elif src.contains('|'):
			texture = ImageTexture.create_from_image(TmwSprite.dyeImage(texture.get_image(), src.get_slice('|', 1)))
		_textures[key] = texture
	return _textures[key]
