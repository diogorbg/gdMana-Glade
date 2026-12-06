extends Node3D
## O testePraiaPorto em 3D, para ver como ficaria: o jogo 2D inteiro (servidor,
## NPCs, monstros, combate, conversa, inventário, warps) roda dentro do
## SubViewport Mundo2D, e aqui só se mostra o mapa dele em 3D.
##
## - O mapa vem do TmxMap3D (a cena maps/<id>_3d.scn do bakeTmx.gd, ou montado
##   na hora), trocado quando o jogo troca de mapa.
## - Os seres (e o que mais o jogo desenha no mapa) são espelhados pelo
##   espelho3d.gd, de pé, no lugar do pé.
## - O mundo 2D não aparece: o nó do jogo sai da canvas_cull_mask do
##   SubViewport. A interface dele (CanvasLayer: barras, conversa, inventário,
##   o fade) aparece por cima, na Tela2D.
## - A câmera olha para baixo a 45 graus, em perspectiva com [member fov], a
##   uma distância em que 1 pixel do sprite dá [member zoom] pixels na tela (no
##   centro; longe dele, a perspectiva muda um pouco).
##
## Entrada: as teclas vão para o jogo 2D (push_input), menos o E (liga/desliga
## o esticarChao, ver TmxMap3D) e o + e o -, que, como a roda, mudam o zoom do
## 3D (os do jogo 2D não aparecem). O mouse em cima da
## interface vai como está; no mapa, a posição vira a do mesmo ponto no 2D: em
## cima de um ser, o ponto do sprite 2D com o mesmo pixel (Espelho.pontoNoSer);
## senão, o chão embaixo do mouse. Assim o clique, o picking e o "segurar" do
## jogo funcionam sem mudar nada lá. A cada quadro, um movimento do mouse é
## repetido, porque o mapa anda embaixo dele.

const ZOOM_MIN := 1
const ZOOM_MAX := 8
## A camada de visibilidade (CanvasItem.visibility_layer) do mundo 2D, fora da
## canvas_cull_mask do Mundo2D.
const CAMADA_ESCONDIDA := 1 << 19

## Pixels da tela por pixel do sprite.
@export_range(ZOOM_MIN, ZOOM_MAX) var zoom := 2
## Campo de visão vertical da câmera, em graus.
@export var fov := 10.0
## Estica o chão por √2 (ver o TmxMap3D).
@export var esticarChao := true

@onready var mundo: SubViewport = $Mundo2D
@onready var jogo: Node2D = $Mundo2D/Jogo
@onready var cliente: TmwClient = $Mundo2D/Jogo/Cliente
@onready var camera: Camera3D = $Camera
@onready var espelho: Node3D = $Seres
@onready var tela2d: TextureRect = $Interface/Tela2D
@onready var info: Label = $Interface/Info

## O mapa em 3D (trocado com o do jogo).
var mapa3d: TmxMap3D
## O .tmx do mapa 3D atual.
var _tmx := ''
## Se o Mundo2D sabe que o mouse está nele (ver _mouseNaJanela).
var _mouseDentro := false


func _ready() -> void:
	# depois do jogo, para espelhar o quadro que ele acabou de mexer
	process_priority = 100
	jogo.visibility_layer = CAMADA_ESCONDIDA
	mundo.canvas_cull_mask = ~CAMADA_ESCONDIDA & 0xFFFFF
	tela2d.texture = mundo.get_texture()
	# sem um SubViewportContainer, ninguém avisa o Mundo2D de que o mouse está
	# nele, e o picking de física (o hovered dos seres) descarta os eventos
	_mouseNaJanela(true)
	_trocarMapa()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_ENTER:
		_mouseNaJanela(true)
	elif what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouseNaJanela(false)


func _mouseNaJanela(dentro: bool) -> void:
	if mundo == null or dentro == _mouseDentro:
		return
	_mouseDentro = dentro
	if dentro:
		mundo.notify_mouse_entered()
	else:
		mundo.notify_mouse_exited()


func _process(_delta: float) -> void:
	var tamanho := Vector2i(get_viewport().get_visible_rect().size)
	if mundo.size != tamanho:
		mundo.size = tamanho
	var mapa: TmxMap = cliente.map
	if mapa.tmxPath != _tmx and mapa.layers:
		_trocarMapa()
	if mapa3d.esticarChao != esticarChao:
		mapa3d.esticarChao = esticarChao
	espelho.transform = mapa3d.transform
	espelho.zoom = zoom
	espelho.atualizar(mapa, _itens())

	# a origem do jogador (como a Camera2D) arredondada a 1 pixel da tela, para
	# o mapa andar de pixel em pixel
	var origem := mapa.to_local(cliente.player.global_position)
	var alvo := mapa3d.to_global(mapa3d.toLocal3d((origem * zoom).round() / zoom))
	# a distância em que 1 unidade (um tile, tileSize.x pixels) dá zoom·tileSize pixels na tela
	var distancia := tamanho.y / (2.0 * tan(deg_to_rad(fov) / 2.0) * zoom * mapa.tileSize.x)
	camera.fov = fov
	camera.near = distancia * 0.5
	camera.far = distancia * 2.0
	camera.rotation_degrees = Vector3(-45, 0, 0)
	camera.position = alvo + Vector3(0, sqrt(0.5), sqrt(0.5)) * distancia
	_moverMouse()

	var cell := mapa.cellAt(origem)
	info.text = '3D: %s, tile (%d, %d) · zoom %dx · FOV %s · distância %.1f · chão %s\nE: esticar o chão · roda, + e -: zoom do 3D · o resto, como no testePraiaPorto' % [
			mapa3d.scene_file_path.get_file() if mapa3d.scene_file_path else 'montado na hora',
			cell.x, cell.y, zoom, fov, distancia, 'esticado √2 (igual ao 2D)' if esticarChao else 'sem esticar (70%)']


## Troca o mapa 3D pelo do mapa atual do jogo.
func _trocarMapa() -> void:
	if mapa3d:
		mapa3d.free()
	espelho.limpar()
	mapa3d = TmxMap3D.forMap(cliente.map)
	mapa3d.esticarChao = esticarChao
	add_child(mapa3d)
	_tmx = cliente.map.tmxPath


## O que o jogo desenha no mapa: os filhos da fringe (os seres, os números de
## dano), com as coordenadas do mapa.
func _itens() -> Array[Node2D]:
	var mapa: TmxMap = cliente.map
	var itens: Array[Node2D] = []
	var fonte: Node = mapa.fringe if mapa.fringe else mapa
	for no in fonte.get_children():
		# sem fringe, os seres ficam no mapa, junto das camadas e da borda
		if no is Node2D and no is not TileMapLayer and no is not StaticBody2D:
			itens.append(no)
	return itens


func _unhandled_input(event: InputEvent) -> void:
	var tecla := event as InputEventKey
	if tecla and tecla.physical_keycode == KEY_E:
		if tecla.pressed and not tecla.echo:
			esticarChao = not esticarChao
		return
	if tecla and tecla.physical_keycode in [KEY_EQUAL, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
		if tecla.pressed and not tecla.echo:
			var mais := tecla.physical_keycode in [KEY_EQUAL, KEY_KP_ADD]
			zoom = clampi(zoom + (1 if mais else -1), ZOOM_MIN, ZOOM_MAX)
		return
	var mouse := event as InputEventMouse
	if mouse == null:
		mundo.push_input(event, true)
		return
	if _sobreInterface(mouse.position):
		mundo.push_input(event, true)
		return
	var botao := event as InputEventMouseButton
	if botao and botao.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if botao.pressed:
			zoom = clampi(zoom + (1 if botao.button_index == MOUSE_BUTTON_WHEEL_UP else -1), ZOOM_MIN, ZOOM_MAX)
		return
	mouse = mouse.duplicate() as InputEventMouse
	mouse.position = _paraTela2d(mouse.position)
	mouse.global_position = mouse.position
	mundo.push_input(mouse, true)


## Repete o movimento do mouse no ponto 2D de agora (o mapa anda embaixo dele).
func _moverMouse() -> void:
	var pos := get_viewport().get_mouse_position()
	if _sobreInterface(pos):
		return
	var movimento := InputEventMouseMotion.new()
	movimento.position = _paraTela2d(pos)
	movimento.global_position = movimento.position
	movimento.button_mask = Input.get_mouse_button_mask()
	mundo.push_input(movimento, true)


## O ponto da tela do Mundo2D com o mesmo ponto do mapa que [param posTela]
## mostra no 3D: o do sprite do ser embaixo dele, senão o do chão.
func _paraTela2d(posTela: Vector2) -> Vector2:
	var mapa: TmxMap = cliente.map
	var ponto: Vector2 = espelho.pontoNoSer(camera, posTela)
	if ponto == Vector2.INF:
		var origem := camera.project_ray_origin(posTela)
		var direcao := camera.project_ray_normal(posTela)
		ponto = Vector2.ZERO
		if direcao.y < 0:
			ponto = mapa3d.toMap(mapa3d.to_local(origem + direcao * (-origem.y / direcao.y)))
	return mapa.get_global_transform_with_canvas() * ponto


## Se o ponto [param pos] está em cima de um controle da interface do jogo que
## pega o mouse.
func _sobreInterface(pos: Vector2) -> bool:
	for camada in jogo.find_children('*', 'CanvasLayer', true, false):
		if (camada as CanvasLayer).visible:
			for filho in camada.get_children():
				if filho is Control and _controleEm(filho, pos):
					return true
	return false


func _controleEm(controle: Control, pos: Vector2) -> bool:
	if not controle.visible:
		return false
	if controle.mouse_filter != Control.MOUSE_FILTER_IGNORE and controle.get_global_rect().has_point(pos):
		return true
	for filho in controle.get_children():
		if filho is Control and _controleEm(filho, pos):
			return true
	return false
