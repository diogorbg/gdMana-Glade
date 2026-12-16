class_name TmwGhost
extends Node2D
## O fantasma de um ser: o mesmo desenho, por cima do mapa, num padrão de
## pixels (o ghost.gdshader), para ele aparecer quando o cenário o encobre
## (docs/cliente-tmwBr.md, "Fantasma"). É filho de quem ele copia, que chama o
## queue_redraw() dele quando se redesenha.

## O material sem tinta. O density dele vale para todos os fantasmas.
const MATERIAL := preload('res://addons/manaGlade/ghost.tres')
## Acima das camadas do mapa. Os fantasmas mantêm entre si a ordem dos seres.
const Z := 1

var _paint: Callable
var _dyed: ShaderMaterial
var _fade := 1.0


## [param paint] desenha no CanvasItem que recebe.
func _init(paint: Callable) -> void:
	_paint = paint
	material = MATERIAL
	z_index = Z


func _draw() -> void:
	_paint.call(self)


## Usa a mesma tinta do [param dyed] (o material do dye.gdshader; null = sem tinta).
func setDye(dyed: ShaderMaterial) -> void:
	_dyed = dyed
	_updateMaterial()


## O ser aparecendo ou sumindo ([member TmwSprite.fade]): o fantasma não pinta
## mais pixels que ele.
func setFade(value: float) -> void:
	_fade = value
	_updateMaterial()


func _updateMaterial() -> void:
	if not _dyed and _fade >= 1.0:
		material = MATERIAL
		return
	if material == MATERIAL:
		material = MATERIAL.duplicate()
	var own := material as ShaderMaterial
	for parameter: String in ['palettes', 'channels']:
		own.set_shader_parameter(parameter, (_dyed if _dyed else MATERIAL).get_shader_parameter(parameter))
	own.set_shader_parameter('density', minf(MATERIAL.get_shader_parameter('density'), _fade))
