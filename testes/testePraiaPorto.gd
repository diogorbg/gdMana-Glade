extends Node2D
## Abre o mapa 007 (Praia do Porto) do TMW-BR pelo TmxMap, com o jogador
## andando e colidindo. Setas/WASD andam, a roda dá zoom, o 0 volta para o
## zoom 1 e o F11 (ou o botão) liga a tela cheia com zoom 4x.

const ZOOM_MIN := 0.125
const ZOOM_MAX := 8.0
const ZOOM_TELA_CHEIA := 4.0
## Onde o jogador começa: na frente do hospital.
const INICIO := Vector2i(63, 31)

@onready var mapa: TmxMap = $Mapa
@onready var jogador: CharacterBody2D = $Jogador
@onready var camera: Camera2D = $Jogador/Camera2D
@onready var info: Label = $Interface/Info
@onready var botaoTelaCheia: CheckButton = $Interface/TelaCheia

## Zoom da janela, para voltar a ele quando sai da tela cheia.
var zoomJanela := Vector2.ONE


func _ready() -> void:
	var tamanho := mapa.mapSize * mapa.tileSize
	camera.limit_right = tamanho.x
	camera.limit_bottom = tamanho.y
	mapa.addBeing(jogador)
	jogador.position = mapa.cellCenter(_livreMaisPerto(INICIO))
	botaoTelaCheia.toggled.connect(_telaCheia)

	var camadas: PackedStringArray = []
	for camada in mapa.layers:  # entre parênteses as escondidas, como a de colisão
		camadas.append(camada.name if camada.visible else '(%s)' % camada.name)
	print('mapa: %s, %dx%d tiles, %d fontes no TileSet, %d objetos' % [mapa.properties.get('name', '?'),
			mapa.mapSize.x, mapa.mapSize.y, mapa.tileSet.get_source_count(), mapa.objects.size()])
	print('camadas: ', ', '.join(camadas))
	info.text = '%s (%s)\nsetas/WASD: andar · roda: zoom · 0: zoom 1 · F11: tela cheia' % [
			mapa.properties.get('name', '?'), mapa.tmxPath.get_file()]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				camera.zoom = (camera.zoom * (2.0 if event.ctrl_pressed else 1.25)).clampf(ZOOM_MIN, ZOOM_MAX)
			MOUSE_BUTTON_WHEEL_DOWN:
				camera.zoom = (camera.zoom * (0.5 if event.ctrl_pressed else 0.8)).clampf(ZOOM_MIN, ZOOM_MAX)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_0, KEY_KP_0:
				camera.zoom = Vector2.ONE
			KEY_F11:
				_telaCheia(not _estaEmTelaCheia())
			KEY_ESCAPE when _estaEmTelaCheia():
				_telaCheia(false)


## Liga ou desliga a tela cheia. Na tela cheia, o zoom vai para 4x; ao sair,
## volta ao zoom de antes.
func _telaCheia(ligar: bool) -> void:
	botaoTelaCheia.set_pressed_no_signal(ligar)
	if ligar == _estaEmTelaCheia():
		return
	if ligar:
		zoomJanela = camera.zoom
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		camera.zoom = Vector2.ONE * ZOOM_TELA_CHEIA
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		camera.zoom = zoomJanela


func _estaEmTelaCheia() -> bool:
	var modo := DisplayServer.window_get_mode()
	return modo == DisplayServer.WINDOW_MODE_FULLSCREEN or modo == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


## O tile sem parede mais perto de [param cell] (procura em quadrados crescentes).
func _livreMaisPerto(cell: Vector2i) -> Vector2i:
	for raio in 20:
		for y in range(-raio, raio + 1):
			for x in range(-raio, raio + 1):
				var c := cell + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == raio and not mapa.isWall(c):
					return c
	return cell
