class_name TmwOtherPlayer
extends TmwBeing
## Outro jogador no mapa: o visual ([TmwAvatar]) do que o servidor contou dele. O
## do gdMana diz o ponto, a velocidade e para onde está virado ([method
## setMotion]), e ele segue andando assim até o próximo aviso. O que só conhece
## tiles diz aquele em que ele entrou ([method stepTo]), e ele desliza até o
## centro, na velocidade do jogador. Para a ordem por Y, ponha-o no mapa com
## [method TmxMap.addBeing].

## Pixels por segundo (a do [TmwPlayer]).
const SPEED := 32.0 / 0.15
## Até esta distância, em pixels, ele vai direto ao segundo ponto do caminho: o
## jogador de verdade anda livre, e a diagonal dele chega como uma escada de
## tiles. Com mais que isso pela frente, ele se atrasou, e anda mais rápido.
const SHORTCUT := 48.0
## Parado há menos que isto, em segundos, continua na ação walk: o próximo tile
## pode chegar um pouco depois de ele alcançar o anterior.
const STAND_DELAY := 0.1
## Sem aviso novo por este tempo, em segundos, ele para de adiantar o movimento
## (quem anda avisa a cada TmwControl.MOTION_REFRESH, mais a oscilação da rede).
const MAX_AHEAD := 0.5
## Andando, quantos segundos ele fica atrás do ponto previsto: a oscilação da rede
## até aqui não o faz passar do ponto em que o outro parou, e as curvas saem suaves.
const DELAY := 0.1
## Acima desta diferença, em pixels, ele vai direto ao ponto.
const SNAP := 96.0
## Se ele passou do ponto da parada por até isto, em pixels, fica onde está.
const OVERSHOOT := 16.0

var playerName: String:
	get:
		return (model as GladeOtherPlayer).playerName
	set(value):
		(model as GladeOtherPlayer).playerName = value
var avatar := TmwAvatar.new()
## As paredes do mapa, que o movimento adiantado não atravessa (null = nenhuma).
var grid: MapGrid

## Os centros dos tiles por onde ele ainda vai passar.
var _path := PackedVector2Array()
var _stillFor := STAND_DELAY
## Segue o último setMotion, e não os tiles.
var _hasMotion := false
## Aonde ele vai (o ponto avisado, adiantado), a velocidade e há quanto tempo veio
## o aviso.
var _point := Vector2.ZERO
var _velocity := Vector2.ZERO
var _motionAge := 0.0
## O ponto da parada que ele passou e deixou por isso mesmo (ver OVERSHOOT).
var _passed := Vector2.INF
## Para onde se virar quando o golpe que já saiu acabar (zero = nada).
var _pendingWay := Vector2.ZERO


func _init() -> void:
	model = GladeOtherPlayer.new()
	avatar.name = 'Avatar'
	add_child(avatar)


func _ready() -> void:
	_setupBeing(avatar.body.frameRect())
	if _area:
		_area.z_index = -1  # não tira o mouse dos NPCs, dos monstros nem dos itens


## Põe no ponto, parado (entrou no mapa, ou foi levado pelo warp).
func place(point: Vector2) -> void:
	position = point
	_path.clear()
	_stillFor = STAND_DELAY
	_hasMotion = false
	_passed = Vector2.INF
	_pendingWay = Vector2.ZERO


## Entrou andando no tile de centro [param point].
func stepTo(point: Vector2) -> void:
	_hasMotion = false
	_path.append(point)


## Está em [param point], anda a [param velocity] (pixels por segundo; zero =
## parado) e está virado para [param angle] (graus).
func setMotion(point: Vector2, velocity: Vector2, angle: int) -> void:
	if avatar.dead or position.distance_to(point) > SNAP:
		place(point)
	_path.clear()
	_hasMotion = true
	if not velocity and position.distance_to(point) <= OVERSHOOT \
			and (point == _passed or (point - position).dot(_velocity) < 0.0):
		_passed = point
		_point = position
	else:
		_passed = Vector2.INF
		_point = point
	_velocity = velocity
	_motionAge = 0.0
	_pendingWay = Vector2.from_angle(deg_to_rad(angle))
	_turnPending()


func die() -> void:
	if _path:
		place(_path[-1])
	_velocity = Vector2.ZERO
	avatar.die()


func _process(delta: float) -> void:
	if avatar.dead:
		return
	avatar.animate((_followMotion(delta) if _hasMotion else _followPath(delta)) and not avatar.isHitting())


## Adianta o movimento avisado e o segue, DELAY atrás. Devolve se anda.
func _followMotion(delta: float) -> bool:
	_turnPending()
	_motionAge += delta
	if _velocity and _motionAge < MAX_AHEAD:
		var next := _point + _velocity * delta
		if not grid or not grid.isWall(MapGrid.cellOf(next)):
			_point = next
		position = position.lerp(_point, 1.0 - exp(-delta / DELAY))
		return true
	# parou: anda o que falta, sem frear
	var left := position.distance_to(_point)
	position = position.move_toward(_point, maxf(SPEED, left / DELAY) * delta)
	return left > 0.0


## O golpe que já saiu acaba virado para o alvo.
func _turnPending() -> void:
	if _pendingWay and not avatar.isHitting():
		avatar.turn(_pendingWay)
		_pendingWay = Vector2.ZERO


## Desliza pelos tiles do stepTo. Devolve se anda.
func _followPath(delta: float) -> bool:
	while _path.size() > 1 and position.distance_to(_path[1]) <= SHORTCUT:
		_path.remove_at(0)
	_stillFor = 0.0 if _path else _stillFor + delta
	var step := SPEED * delta * maxf(1.0, _remaining() / SHORTCUT)
	while step > 0.0 and _path:
		var d := _path[0] - position
		# o golpe que já saiu acaba virado para o alvo
		if d and not avatar.isHitting():
			avatar.turn(d.normalized())
		if d.length() <= step:
			position = _path[0]
			step -= d.length()
			_path.remove_at(0)
		else:
			position += d.normalized() * step
			step = 0.0
	return _stillFor < STAND_DELAY


## Quanto falta do caminho, em pixels.
func _remaining() -> float:
	var total := 0.0
	var from := position
	for point in _path:
		total += from.distance_to(point)
		from = point
	return total
