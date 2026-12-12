class_name TmwHpBar
extends Node2D
## A barra de vida no pé do jogador, como a do ManaVerse (o showOwnHP): verde o
## que ele tem, vermelho o que falta. Quem diz quando ela aparece é o TmwWorld.

const SIZE := Vector2(100, 4)
const HP_COLOR := Color(0, 1, 0)
const LOST_COLOR := Color(1, 0, 0)

# ColorRect, e não _draw: o espelho 3D (testes/espelho3d.gd) só copia nós
var _lost := _newRect(LOST_COLOR)
var _hp := _newRect(HP_COLOR)


func _init() -> void:
	position = Vector2(-SIZE.x / 2, TmwSprite.FOOT_Y - 6)
	z_index = 99  # por cima dos seres e do mapa, atrás dos números do dano
	visible = false


func setHp(hp: int, maxHp: int) -> void:
	_hp.size.x = floorf(SIZE.x * clampf(float(hp) / maxi(maxHp, 1), 0.0, 1.0))


func _newRect(color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.size = SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect
