class_name TmwFade
extends CanvasLayer
## O preto da troca de mapa, por cima de tudo (layer 100): a tela escurece no
## [method close] e clareia no [method open].
##   await fade.close()
##   # troca o mapa
##   fade.open()
## Um fade novo substitui o que estiver em andamento e parte de onde ele estava
## (o await do substituído não volta).

## Um círculo fecha e abre em volta do [member target], enquanto fora dele
## escurece e clareia. Desligado, a tela toda escurece de uma vez.
@export var circular := true
## De um lado ao outro, em segundos.
@export var duration := 0.15
## O ser em volta de quem o círculo fecha: o meio do corpo dele, 16 pixels acima
## do pé. Sem ele, o meio da tela.
@export var target: Node2D

var _rect := ColorRect.new()
var _material := ShaderMaterial.new()
var _tween: Tween
## De 0 (aberto) a 1 (tudo preto).
var _progress := 0.0


func _init() -> void:
	layer = 100
	_material.shader = preload('res://addons/manaGlade/fade.gdshader')
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)


## Escurece até tudo preto.
func close() -> void:
	await _fadeTo(1.0)


## Clareia até o fim.
func open() -> void:
	await _fadeTo(0.0)


func _fadeTo(progress: float) -> void:
	if _tween:
		_tween.kill()
	_material.set_shader_parameter('circular', circular)
	_tween = create_tween()
	_tween.tween_method(_setProgress, _progress, progress, duration * absf(progress - _progress))
	await _tween.finished


## O centro muda a cada passo, com a câmera e o jogador andando.
func _setProgress(progress: float) -> void:
	_progress = progress
	var center := _rect.size / 2.0
	if target:
		center = target.get_global_transform_with_canvas() * Vector2(0, TmwSprite.FOOT_Y - 16)
	_material.set_shader_parameter('progress', progress)
	_material.set_shader_parameter('center', center)
	_material.set_shader_parameter('rectSize', _rect.size)
