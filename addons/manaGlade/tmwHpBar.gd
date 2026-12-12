class_name TmwHpBar
extends Node2D
## As barras de vida e de mana no pé do jogador, como as do ManaVerse (o
## showOwnHP): a vida em verde e vermelho (o que falta) e, embaixo, a mana em
## azul e cinza. Quem diz quando elas aparecem é o TmwWorld.

const SIZE := Vector2(80, 4)
## Da barra de vida à de mana, de cima a cima.
const MP_Y := SIZE.y + 1
const OPACITY := 0.8
const HP_COLORS: Array[Color] = [Color(0, 1, 0), Color(1, 0, 0)]
const MP_COLORS: Array[Color] = [Color('00a0ff'), Color('303030')]

# Cada barra é [o que tem, o que falta], lado a lado: uma por cima da outra, a
# de baixo apareceria pela transparência. ColorRect, e não _draw: o espelho 3D
# (testes/espelho3d.gd) só copia nós.
var _hp := _newBar(HP_COLORS, 0)
var _mp := _newBar(MP_COLORS, MP_Y)


func _init() -> void:
	position = Vector2(-SIZE.x / 2, TmwSprite.FOOT_Y - 2)
	z_index = 99  # por cima dos seres e do mapa, atrás dos números do dano
	modulate.a = OPACITY
	visible = false


func setHp(value: int, maximum: int) -> void:
	_fill(_hp, value, maximum)


func setMp(value: int, maximum: int) -> void:
	_fill(_mp, value, maximum)


func _fill(bar: Array[ColorRect], value: int, maximum: int) -> void:
	var width := floorf(SIZE.x * clampf(float(value) / maxi(maximum, 1), 0.0, 1.0))
	bar[0].size.x = width
	bar[1].position.x = width
	bar[1].size.x = SIZE.x - width


func _newBar(colors: Array[Color], y: float) -> Array[ColorRect]:
	var bar: Array[ColorRect] = []
	for color in colors:
		var rect := ColorRect.new()
		rect.color = color
		rect.position.y = y
		rect.size = SIZE
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(rect)
		bar.append(rect)
	return bar
