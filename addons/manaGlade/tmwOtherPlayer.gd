class_name TmwOtherPlayer
extends TmwBeing
## Outro jogador no mapa: o visual ([TmwAvatar]) do que o servidor contou dele. O
## servidor só diz o tile em que ele entrou ([method stepTo]), e ele desliza até
## o centro, na velocidade do jogador. Para a ordem por Y, ponha-o no mapa com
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

var playerName := '':
	set(value):
		playerName = value
		displayName = value
var avatar := TmwAvatar.new()

## Os centros dos tiles por onde ele ainda vai passar.
var _path := PackedVector2Array()
var _stillFor := STAND_DELAY


func _init() -> void:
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


## Entrou andando no tile de centro [param point].
func stepTo(point: Vector2) -> void:
	_path.append(point)


func die() -> void:
	if _path:
		place(_path[-1])
	avatar.die()


func _process(delta: float) -> void:
	if avatar.dead:
		return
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
	avatar.animate(_stillFor < STAND_DELAY and not avatar.isHitting())


## Quanto falta do caminho, em pixels.
func _remaining() -> float:
	var total := 0.0
	var from := position
	for point in _path:
		total += from.distance_to(point)
		from = point
	return total
