class_name TmwPlayer
extends CharacterBody2D
## O jogador deste cliente, andando livre pelo mapa, pelas ações
## move_left/right/up/down do projeto (teclado e controle, com o analógico). O
## visual (o corpo, o equipamento, o golpe) é do [member avatar]. A origem do nó
## é o centro do tile, e a colisão é um círculo pequeno nela; o pé dos sprites fica
## [constant TmwSprite.FOOT_Y] abaixo (a borda de baixo do tile, como no
## ManaVerse). Para ficar na frente ou atrás
## das árvores e casas, ponha o jogador no mapa com [method TmxMap.addBeing].
##
## Também anda sozinho por um caminho (ex.: o do clique, pelo
## [method TmxMap.findPath]): ver [method walk]. As ações move_* têm a
## preferência e cancelam o caminho (ver [method isWalkingByInput]).
##
## Segurando a ação move_grid (Alt), anda de tile em tile, de centro a centro
## (8 direções): ver [method _gridVelocity]. Segurando a sit, as move_* só o viram.

## Chegou ao fim do caminho do [method walk] (ou parou numa parede).
signal arrived

## Velocidade em pixels por segundo (no TMW, 1 tile a cada 150 ms). Com o
## analógico, inclinar pouco anda mais devagar.
@export var speed := 32.0 / 0.15
## Desligado, o jogador fica parado (ex.: durante uma conversa).
@export var canWalk := true
## Desligado, ele não segue as ações move_* (quem digita no chat), só o caminho.
var readKeys := true
## O tamanho do tile: o passo na grade (move_grid).
@export var tileSize := Vector2(32, 32)

@onready var avatar: TmwAvatar = $Avatar
@onready var camera: Camera2D = $Camera2D
@onready var hpBar: TmwHpBar = $HpBar

## Os pontos que faltam do caminho do walk.
var _path := PackedVector2Array()
## Segundos andando pelo caminho sem sair do lugar (ver STUCK_TIME).
var _stuckFor := 0.0
## As move_* só viram o jogador: a ação sit está segurada, ou foi solta antes
## delas (senão, ele andaria e levantaria).
var _turning := false
## O passo na grade em andamento: o centro do tile aonde ele vai.
var _stepping := false
var _stepTarget := Vector2.ZERO
## Quando virou na grade (-1 = não virou): só anda depois de TURN_TIME.
var _turnedAt := -1.0
## A fala sobre a cabeça (ver [method say]).
var _speech: TmwSpeech

## Na grade, a direção nova só vira o jogador (como o Alt do ManaVerse); se
## continua segurada por este tempo, ele anda.
const TURN_TIME := 0.12

## Andando pelo caminho e sem sair do lugar por este tempo (ex.: preso num
## canto de parede), desiste do caminho.
const STUCK_TIME := 0.3


func _physics_process(delta: float) -> void:
	if avatar.dead:
		return
	var input := _inputDirection()
	_turning = Input.is_action_pressed('sit') or (_turning and input != Vector2.ZERO)
	if _turning:
		if input and not avatar.isSwinging():
			avatar.turn(input.normalized())
		input = Vector2.ZERO
	if input:
		_path.clear()
	velocity = input * speed
	var onGrid := false
	if canWalk and _path:
		velocity = _pathVelocity(delta)
	elif _stepping or (canWalk and readKeys and Input.is_action_pressed('move_grid')):
		# o passo começado vai até o centro do tile, mesmo soltando o Alt
		onGrid = true
		var holding := readKeys and Input.is_action_pressed('move_grid')
		velocity = _gridVelocity(input if holding else Vector2.ZERO, delta) if canWalk else Vector2.ZERO
	move_and_slide()
	if velocity and not onGrid:
		avatar.turn(velocity.normalized())
	var walked := walkingVelocity() != Vector2.ZERO
	if _stepping and canWalk and not walked:
		_stepping = false  # algo no caminho (a parede foi conferida antes)
	if _path:
		_stuckFor = 0.0 if walked or not canWalk else _stuckFor + delta
		if _stuckFor >= STUCK_TIME:
			stop()
			arrived.emit()
	# contra a parede, sem deslizar, ele fica parado (como no TMW). O golpe
	# fica até o fim, a não ser que ele ande
	avatar.animate(walked)


## A direção das ações move_* (zero = nenhuma, ou ele não pode andar).
func _inputDirection() -> Vector2:
	return Input.get_vector('move_left', 'move_right', 'move_up', 'move_down') if canWalk and readKeys and not avatar.dead else Vector2.ZERO


## Se as ações move_* estão fazendo ele andar agora (e não só virar).
func isWalkingByInput() -> bool:
	return _inputDirection() != Vector2.ZERO and not (_turning or Input.is_action_pressed('sit'))


## O servidor disse que ele morreu (PlayerSession.died): esquece o caminho e
## fica deitado, sem andar, até o [method TmwAvatar.revive].
func die() -> void:
	stop()
	velocity = Vector2.ZERO
	avatar.die()


## A velocidade com que ele anda de fato, descontadas as paredes (zero = parado).
func walkingVelocity() -> Vector2:
	var real := Vector2.ZERO if avatar.dead else get_real_velocity()
	return real if real.length() > 1.0 else Vector2.ZERO


## Fala [param text] sobre a cabeça (o que ele disse no chat).
func say(text: String) -> void:
	if not _speech:
		_speech = TmwSpeech.new()
		add_child(_speech)
		_speech.place(avatar.body.frameRect().position.y)
	_speech.say(text)


## Anda sozinho pelos [param path] (coordenadas do mapa, ex.: os centros dos
## tiles do caminho), em linha reta de um para o outro, e avisa no fim com
## [signal arrived]. Troca o caminho atual. Só anda com [member canWalk].
func walk(path: PackedVector2Array) -> void:
	_path = path
	_stuckFor = 0.0
	_stepping = false


## Esquece o caminho do [method walk] e o passo na grade (fica onde está).
func stop() -> void:
	_path.clear()
	_stepping = false


## Se está andando por um caminho do [method walk].
func isFollowingPath() -> bool:
	return not _path.is_empty()


## O ponto final do caminho (o próprio lugar, sem caminho).
func destination() -> Vector2:
	return _path[-1] if _path else position


## A velocidade para o próximo ponto do caminho. Chegando num ponto do meio,
## já vira para o seguinte; no último, para em cima dele (e avisa o arrived).
func _pathVelocity(delta: float) -> Vector2:
	var step := speed * delta
	while _path:
		var remaining := _path[0] - position
		if _path.size() == 1:
			if remaining.length() < 0.5:
				stop()
				arrived.emit()
				return Vector2.ZERO
			return remaining.normalized() * minf(speed, remaining.length() / delta)
		if remaining.length() > step:
			return remaining.normalized() * speed
		_path.remove_at(0)
	return Vector2.ZERO


## A velocidade na grade (com move_grid), de tile em tile como no ManaVerse.
## A direção nova primeiro só vira o jogador; segurada por TURN_TIME (ou já
## virado para ela), ele anda um tile, do centro do tile em que está ao do
## vizinho. Na diagonal, só passa com os dois vizinhos livres (o círculo
## encosta na quina), como o can_move do tmwa. Seguindo na mesma direção, os
## passos emendam sem parar no centro.
func _gridVelocity(input: Vector2, delta: float) -> Vector2:
	if _stepping:
		var remaining := _stepTarget - position
		if remaining.length() > tileSize.length() * 2.0:
			_stepping = false  # foi levado para outro lugar (o warp)
		elif remaining.length() > speed * delta:
			return remaining.normalized() * speed
		else:
			_stepping = false
			position = _stepTarget
	var d := _gridDirection(input)
	if not d:
		_turnedAt = -1.0
		return Vector2.ZERO
	var now := Time.get_ticks_msec() / 1000.0
	var before := avatar.direction
	avatar.turn(d)
	if avatar.direction != before:
		_turnedAt = now
	if _turnedAt >= 0.0 and now - _turnedAt < TURN_TIME:
		return Vector2.ZERO
	var target := ((position / tileSize).floor() + Vector2(0.5, 0.5) + d) * tileSize
	var motion := target - position
	var parent := get_parent() as CanvasItem
	if test_move(global_transform, parent.get_global_transform().basis_xform(motion) if parent else motion):
		return Vector2.ZERO  # parede: só vira
	_stepping = true
	_stepTarget = target
	return motion.normalized() * speed


## A direção de um passo na grade (cada eixo -1, 0 ou 1; zero = nenhuma): a
## mais perto das 8, para o analógico.
static func _gridDirection(input: Vector2) -> Vector2:
	if input.length() < 0.5:
		return Vector2.ZERO
	return Vector2.from_angle(snappedf(input.angle(), PI / 4)).round()
