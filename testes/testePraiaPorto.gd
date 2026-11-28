extends Node2D
## Abre o mapa 007 (Praia do Porto) do TMW-BR pelo TmxMap, só para ver o mapa.
## Setas/WASD ou arrastar com o botão direito/do meio movem a câmera, a roda
## dá zoom e o 0 volta para o zoom 1.

const VELOCIDADE := 900.0  # pixels por segundo, no zoom 1
const ZOOM_MIN := 0.125
const ZOOM_MAX := 4.0

@onready var mapa: TmxMap = $Mapa
@onready var camera: Camera2D = $Camera2D
@onready var info: Label = $Interface/Info

var arrastando := false


func _ready() -> void:
	var tamanho := mapa.mapSize * mapa.tileSize
	camera.position = Vector2(tamanho) / 2
	camera.limit_right = tamanho.x
	camera.limit_bottom = tamanho.y
	var camadas: PackedStringArray = []
	for camada in mapa.layers:  # entre parênteses as escondidas, como a de colisão
		camadas.append(camada.name if camada.visible else '(%s)' % camada.name)
	print('mapa: %s, %dx%d tiles, %d fontes no TileSet, %d objetos' % [mapa.properties.get('name', '?'),
			mapa.mapSize.x, mapa.mapSize.y, mapa.tileSet.get_source_count(), mapa.objects.size()])
	print('camadas: ', ', '.join(camadas))
	info.text = '%s (%s)\ncamadas: %s\nsetas/WASD ou botão direito: mover · roda: zoom · 0: zoom 1' % [
			mapa.properties.get('name', '?'), mapa.tmxPath.get_file(), ', '.join(camadas)]


func _process(delta: float) -> void:
	var direcao := Vector2(
			int(Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D))
			- int(Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S))
			- int(Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W)))
	if direcao:
		camera.position += direcao.normalized() * VELOCIDADE * delta / camera.zoom.x
		_prenderCamera()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP when event.pressed:
				_zoom(2.0 if event.ctrl_pressed else 1.25)
			MOUSE_BUTTON_WHEEL_DOWN when event.pressed:
				_zoom(0.5 if event.ctrl_pressed else 0.8)
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				arrastando = event.pressed
	elif event is InputEventMouseMotion and arrastando:
		camera.position -= event.relative / camera.zoom
		_prenderCamera()
	elif event is InputEventKey and event.pressed and event.physical_keycode in [KEY_0, KEY_KP_0]:
		camera.zoom = Vector2.ONE


func _zoom(fator: float) -> void:
	camera.zoom = (camera.zoom * fator).clampf(ZOOM_MIN, ZOOM_MAX)
	_prenderCamera()


## Os limites da Camera2D só valem na imagem: sem isto, a posição passaria do
## mapa e a câmera demoraria para voltar.
func _prenderCamera() -> void:
	var meiaTela := get_viewport_rect().size / camera.zoom / 2
	var tamanho := Vector2(mapa.mapSize * mapa.tileSize)
	camera.position = camera.position.clamp(meiaTela, (tamanho - meiaTela).max(meiaTela))
