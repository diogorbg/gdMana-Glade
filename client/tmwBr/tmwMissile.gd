class_name TmwMissile
extends Node2D
## O projétil (a flecha) que voa de quem atacou até o alvo: o missile-particle
## do items.xml, como o Being::fireMissile do ManaVerse. Crie com [method fire].
##
## Do XML do efeito (graphics/particles/*.particle.xml), só a partícula com
## <rotation>: o quadro do imageset é escolhido pela direção do voo (8 quadros
## = 8 direções, o primeiro para baixo, girando para a direita). As outras
## (<animation>, <image>, emissores) ainda não.
##
## Anda em passos de 10 ms (o do motor de partículas de lá) e persegue o alvo,
## que pode andar. A origem do nó é o chão embaixo da flecha (para a ordem por
## Y entre os seres), na mesma conta das origens dos seres (o centro do tile),
## e ela é desenhada [member _pos].z pixels acima do pé deles
## ([constant TmwSprite.FOOT_Y] abaixo da origem).

# as divisões inteiras daqui são de propósito (índices dos quadros)
@warning_ignore_start("integer_division")

## A flecha acabou (chegou ao alvo, caiu no chão ou passou o tempo), logo antes
## de sair da árvore.
signal finished

const STEP := 0.01
const SIN45 := 0.707106781

## Um efeito lido do XML (guardado em _effects, compartilhado: não mude).
class Effect:
	var texture: Texture2D
	var size := Vector2i.ZERO
	var columns := 1
	## Os índices dos quadros no imageset (o <sequence> do <rotation>).
	var frames := PackedInt32Array()
	## O position-x/y/z do <particle>: o deslocamento do começo.
	var offset := Vector3.ZERO

## caminho do XML → o efeito já lido (null = o XML não serve)
static var _effects: Dictionary[String, Effect] = {}

var _effect: Effect
## O alvo e a altura em que a flecha mira nele (o missile-z).
var _target: Node2D
var _targetZ := 32.0
## O último ponto do alvo (ele pode sumir no meio do voo: aí vai até lá).
var _targetPos := Vector3.ZERO
## A posição (x, y no chão e z de altura) e a velocidade por passo.
var _pos := Vector3.ZERO
var _vel := Vector3.ZERO
var _speed := 7.0
var _dieDistance := 8.0
## Passos que faltam (o lifetime, em passos de 10 ms).
var _lifetime := 500
var _rest := 0.0
var _frame := 0


## Atira o efeito [param effectPath] (o missile-particle, já com o caminho do
## projeto) do pé de [param shooter] até [param target]. Os números são os
## missile-* do items.xml (os padrões são os do ManaVerse): [param z] é a
## altura do ponto do alvo, [param speed] os pixels por passo,
## [param dieDistance] a distância em que ela some (o acerto) e
## [param lifetime] o tempo máximo, em passos de 10 ms. A flecha entra no
## mesmo pai do [param shooter] (a fringe do mapa). Devolve null se o efeito
## não serve.
static func fire(shooter: Node2D, target: Node2D, effectPath: String, z := 32.0, speed := 7.0,
		dieDistance := 8.0, lifetime := 500) -> TmwMissile:
	var effect := _effectOf(effectPath)
	if effect == null or not shooter.get_parent():
		return null
	var missile := TmwMissile.new()
	missile._effect = effect
	missile._target = target
	missile._targetZ = z
	missile._speed = speed
	missile._dieDistance = dieDistance
	missile._lifetime = lifetime
	missile._pos = Vector3(shooter.position.x, shooter.position.y, 0.0) + effect.offset
	missile.position = Vector2(missile._pos.x, missile._pos.y)
	shooter.add_sibling(missile)
	missile._targetPos = missile._globalToLocal(target, z)
	# o primeiro quadro já aponta para o alvo
	missile._frame = missile._frameOf(missile._targetPos - missile._pos)
	return missile


## Quanto tempo, em segundos, uma flecha atirada agora de [param from] até um
## alvo parado em [param to] (no chão, nas coordenadas do pai da flecha) leva
## para acabar, com os mesmos números do [method fire] (0 se o efeito não
## serve). É o voo de verdade, passo a passo (para o atirador soltar a flecha
## antes e ela chegar junto com o golpe do servidor).
static func flightTime(from: Vector2, to: Vector2, effectPath: String, z := 32.0, speed := 7.0,
		dieDistance := 8.0, lifetime := 500) -> float:
	var effect := _effectOf(effectPath)
	if effect == null:
		return 0.0
	var missile := TmwMissile.new()
	missile._effect = effect
	missile._speed = speed
	missile._dieDistance = dieDistance
	missile._lifetime = lifetime
	missile._pos = Vector3(from.x, from.y, 0.0) + effect.offset
	missile._targetPos = Vector3(to.x, to.y, z)
	var steps := 1
	while missile._step():
		steps += 1
	missile.free()
	return steps * STEP


func _process(delta: float) -> void:
	_rest += delta
	while _rest >= STEP:
		_rest -= STEP
		if not _step():
			finished.emit()
			queue_free()
			return
	queue_redraw()


## Um passo de 10 ms (o Particle::updateSelf com o setDestination(alvo,
## speed, 0) do fireMissile): sem inércia, a velocidade aponta para o alvo com
## o tamanho speed. As contas com o SIN45 são as de lá (no x, só na distância;
## no y e no z, só no passo). Devolve false quando ela acaba (perto do alvo, no
## chão ou no fim do tempo).
func _step() -> bool:
	if _lifetime <= 0:
		return false
	if is_instance_valid(_target) and _target.is_visible_in_tree():
		_targetPos = _globalToLocal(_target, _targetZ)
	var dist := _pos - _targetPos
	dist.x *= SIN45
	var length := dist.length()
	var alive := true
	_vel = Vector3.ZERO
	if length > 0.0:
		alive = length >= _dieDistance
		_vel = -dist * (_speed / length)
	_pos += Vector3(_vel.x, _vel.y * SIN45, _vel.z * SIN45)
	_lifetime -= 1
	position = Vector2(_pos.x, _pos.y)
	_frame = _frameOf(_vel)
	return alive and _pos.z >= 0.0


## O ponto do [param node] (com a altura [param z]) nas coordenadas do pai da flecha.
func _globalToLocal(node: Node2D, z: float) -> Vector3:
	var parent := get_parent() as Node2D
	var p := parent.to_local(node.global_position) if parent else node.global_position
	return Vector3(p.x, p.y, z)


## O quadro pela direção da [param vel] (como o Particle::update da partícula
## rotacional): o ângulo a partir de baixo, girando para a direita, dividido
## em fatias iguais, uma por quadro (a do 0 centrada em baixo).
func _frameOf(vel: Vector3) -> int:
	var count := _effect.frames.size()
	var angle := atan2(vel.x, vel.y)
	if angle < 0.0:
		angle += TAU
	return roundi(angle / (TAU / count)) % count


func _draw() -> void:
	var index := _effect.frames[_frame]
	var size := Vector2(_effect.size)
	var region := Rect2(Vector2((index % _effect.columns) * size.x, (index / _effect.columns) * size.y), size)
	# centrada no ponto, subindo com a altura (o ImageParticle::draw), a partir
	# do pé (lá, o ser fica na borda de baixo do tile)
	var y := TmwSprite.FOOT_Y - _pos.z - size.y / 2.0
	draw_texture_rect_region(_effect.texture, Rect2(Vector2(-size.x / 2.0, y), size), region)


## O efeito do XML [param path] (do disco só na primeira vez).
static func _effectOf(path: String) -> Effect:
	if not _effects.has(path):
		_effects[path] = _readEffect(path)
	return _effects[path]


static func _readEffect(path: String) -> Effect:
	var root := TmxMap.readXml(path)
	if root == null or root.name != 'effect':
		push_warning('TmwMissile: efeito não encontrado: %s' % path)
		return null
	# os imageset são relativos à raiz dos dados (a pasta que tem a graphics/)
	var dataRoot := path.left(path.rfind('/graphics/') + 1)
	for particle in root.children:
		var rot := particle.child('rotation') if particle.name == 'particle' else null
		if rot == null:
			continue
		var effect := Effect.new()
		effect.texture = load(dataRoot + rot.attr('imageset').get_slice('|', 0)) as Texture2D
		if effect.texture == null:
			push_warning('TmwMissile: imagem não encontrada: %s' % (dataRoot + rot.attr('imageset')))
			return null
		effect.size = Vector2i(rot.attrInt('width'), rot.attrInt('height'))
		effect.columns = maxi(1, effect.texture.get_width() / maxi(1, effect.size.x))
		for sequence in rot.children:
			if sequence.name == 'sequence':
				for i in range(sequence.attrInt('start'), sequence.attrInt('end') + 1):
					effect.frames.append(i)
		if effect.frames.is_empty():
			effect.frames.append(0)
		effect.offset = Vector3(float(particle.attr('position-x', '0')), float(particle.attr('position-y', '0')),
				float(particle.attr('position-z', '0')))
		return effect
	push_warning('TmwMissile: o efeito não tem partícula <rotation>: %s' % path)
	return null
