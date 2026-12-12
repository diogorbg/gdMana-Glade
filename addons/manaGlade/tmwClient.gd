class_name TmwClient
extends Node2D
## O cliente do jogador (tmwClient.tscn): o mapa, os seres, o controle, a
## interface, a câmera e a troca de mapa. Só conhece a PlayerSession: o servidor
## pode estar no mesmo processo, na rede ou ser de mentira. Ver
## docs/cliente-tmwBr.md, "O cliente".
##   $Cliente.enter(LocalSession.new(p1))
##
## Teclas: as janelas ficam nas do ManaVerse (F2 atributos, F3 inventário, F5
## skills, F6 mini mapa, e segurado o mapa inteiro, F7 chat, F8 barra de atalhos,
## F12 depurador), e o Tab segurado também mostra o mapa inteiro. A roda dá zoom, + e - também (em pixels exatos), 0 volta ao
## zoom padrão, Enter abre o chat, F11 liga a tela cheia e o Esc fecha a loja, sai
## da tela cheia, ou tira a seleção e desliga o automático. Os atalhos são da
## TmwShortcuts, e o resto, do TmwControl.
## Os botões no alto, à direita (Interface/Buttons), fazem o mesmo que as teclas.

## O mapa em que o jogador está foi carregado, com os seres.
signal mapLoaded

const TMX := 'maps/%s.tmx'
## A cena montada pelo bakeTmx.gd.
const SCENE := 'maps/%s.scn'
const ZOOM_MIN := 0.125
const ZOOM_MAX := 8.0
## O zoom ao abrir, ao entrar na tela cheia e na tecla 0.
const ZOOM_DEFAULT := 2.0
## Os zooms do + e do -: cada pixel do mapa vira um número inteiro de pixels da
## tela (ou o contrário).
const ZOOM_PIXEL: Array[float] = [0.125, 0.25, 0.5, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]
## Entre o mini mapa e o inventário, que fica embaixo dele, em pixels.
const PANEL_GAP := 8.0

## Carrega o mapa pela cena montada (SCENE), se ela existe; desligado, monta na
## hora pelo .tmx. Para comparar o tempo da troca de mapa.
@export var useScenes := true
## Onde a barra de atalhos guarda os de cada personagem ('' = não guarda).
@export var shortcutsFile := 'user://shortcuts.cfg'
## Onde ficam os monstros ignorados e o que se estimou deles ('' = não guarda).
@export var mobsFile := 'user://mobs.cfg'
## Onde ficam as janelas deixadas abertas ('' = não guarda).
@export var windowsFile := 'user://windows.cfg'

@onready var map: TmxMap = $Map
@onready var player: TmwPlayer = $Player
@onready var camera: Camera2D = $Player/Camera2D
@onready var world: TmwWorld = $World
@onready var mobMemory: TmwMobMemory = $MobMemory
@onready var windowMemory: TmwWindowMemory = $WindowMemory
@onready var control: TmwControl = $Control
@onready var fade: TmwFade = $Fade
@onready var dialogBox: DialogBox = $Interface/DialogBox
@onready var pageBox: PageBox = $Interface/PageBox
@onready var inventory: TmwInventory = $Interface/Inventory
@onready var stats: TmwStats = $Interface/Stats
@onready var skills: TmwSkillWindow = $Interface/Skills
@onready var shop: TmwShop = $Interface/Shop
@onready var shortcuts: TmwShortcuts = $Interface/Shortcuts
@onready var chat: TmwChat = $Interface/Chat
@onready var minimap: TmwMinimap = $Interface/Minimap
@onready var wholeMap: TmwWholeMap = $Interface/WholeMap
@onready var fullscreenButton: CheckButton = $Interface/Buttons/Fullscreen

## O jogador como o cliente o vê (null = ainda não entrou).
var session: PlayerSession
## O mapa como o cliente o vê.
var view := WorldView.new()
## Se o mapa da tela veio da cena montada, e quanto ele (x) e os seres (y)
## levaram para carregar, em ms.
var loadedFromScene := false
var loadTime := Vector2.ZERO

## O tile de chegada do último warp, se vier outro no meio do fade (o mapa é o
## do view).
var _arrival := Vector2i.ZERO
## O zoom da janela, para voltar a ele quando sai da tela cheia.
var _windowZoom := Vector2.ONE * ZOOM_DEFAULT
## O jogador quer a barra de atalhos (o chat aberto a esconde mesmo assim).
var _barOn := true


func _ready() -> void:
	camera.zoom = Vector2.ONE * ZOOM_DEFAULT
	view.mapEntered.connect(_onMapEntered)
	inventory.canUse = control.isFree
	shortcuts.canUse = control.isFree
	skills.canUse = control.isFree
	shortcuts.castSpell = control.castSpell
	skills.castSpell = control.castSpell
	chat.castSpell = control.castSpell
	chat.canOpen = func() -> bool: return not dialogBox.visible and not pageBox.visible
	chat.toggled.connect(_onChatToggled)
	dialogBox.visibility_changed.connect(_closeChatFor.bind(dialogBox))
	pageBox.visibility_changed.connect(_closeChatFor.bind(pageBox))
	world.noticed.connect(chat.addNotice)
	pageBox.markdown.imageOf = pageImage
	_setupButtons()
	wholeMap.tapped.connect(func() -> void: minimap.visible = not minimap.visible)
	minimap.visibility_changed.connect(_placeInventory)
	_placeInventory()


## As imagens das páginas: o ícone do item ("item:<id>") ou da skill
## ("skill:<id>"). É o imageOf do [Markdown].
static func pageImage(target: String) -> Texture2D:
	if target.begins_with(DialogChannel.SKILL_IMAGE): return TmwSkills.pageImage(target)
	return TmwItems.pageImage(target)


## Entra no jogo. Uma vez, com o cliente já na árvore.
func enter(newSession: PlayerSession) -> void:
	session = newSession
	_restoreWindows()
	world.setup(session, view)
	mobMemory.savePath = mobsFile
	mobMemory.setup(session, view, world)
	control.setup(session)
	minimap.setup(map, player, control)
	wholeMap.setup(map, player, control)
	inventory.setup(session)
	stats.setup(session)
	skills.setup(session)
	shop.setup(session)
	shortcuts.savePath = shortcutsFile
	shortcuts.setup(session)
	chat.setup(session)
	($Interface/MobPanel as TmwMobPanel).setup(control, mobMemory)
	($Interface/AutoNotice as TmwAutoNotice).setup(control, $Interface/MobPanel as TmwMobPanel)
	($Interface/StatusBars as TmwStatusBars).setup(session)
	($Interface/DeathNotice as TmwDeathNotice).setup(session)
	session.enter(view, UiChannel.new(dialogBox, pageBox), TranslationServer.get_locale())


# --- O mapa -----------------------------------------------------------------

## O jogador chegou a um mapa: o primeiro, ou um warp. No mesmo mapa, só o põe no
## tile; em outro, troca o mapa com a tela escura. Enquanto escurece, ele continua
## andando no antigo (sem parar no warp); enquanto clareia, já anda no novo.
func _onMapEntered(mapId: String, cell: Vector2i) -> void:
	_arrival = cell
	if control.changingMap:
		return  # a troca em andamento leva ao destino novo
	if world.mapId == '':
		_loadMap()
		return
	control.cancel()
	if mapId == world.mapId:
		player.stop()
		_placePlayer()
		return
	control.changingMap = true
	await fade.close()
	# mesmo se outro warp voltou ao mapa da tela: os avisos dele, no meio, se
	# perderam
	_loadMap()
	control.changingMap = false
	@warning_ignore("missing_await")
	fade.open()


## Mostra o mapa em que o jogador está (o do view) e os seres.
func _loadMap() -> void:
	var start := Time.get_ticks_usec()
	control.clear()
	world.clear()
	# o jogador está na fringe, que sai junto com o mapa antigo
	if player.get_parent() != self:
		player.reparent(self, false)
	var scene := TmwData.path(SCENE % view.mapId)
	loadedFromScene = useScenes and TmwData.hasScene(scene)
	if loadedFromScene:
		map.loadScene(scene)
	else:
		map.loadTmx(TmwData.path(TMX % view.mapId))
	var mapEnd := Time.get_ticks_usec()
	var size := map.mapSize * map.tileSize
	camera.limit_right = size.x
	camera.limit_bottom = size.y
	map.addBeing(player)
	world.build()
	loadTime = Vector2(mapEnd - start, Time.get_ticks_usec() - mapEnd) / 1000.0
	_placePlayer()
	minimap.refresh()
	wholeMap.refresh()
	mapLoaded.emit()


## Põe o jogador no tile de chegada (o servidor já não o manda a uma parede).
func _placePlayer() -> void:
	player.position = map.cellCenter(_arrival)
	camera.reset_smoothing()


# --- Botões, teclas, zoom e tela cheia --------------------------------------

func _setupButtons() -> void:
	fullscreenButton.toggled.connect(setFullscreen)
	_holdAction($Interface/Buttons/Attack, &'attack')
	_holdAction($Interface/Buttons/Pickup, &'pickup')
	_toggleWindow($Interface/Buttons/InventoryButton, inventory)
	_toggleWindow($Interface/Buttons/StatsButton, stats)
	_toggleWindow($Interface/Buttons/SkillsButton, skills)
	_toggleWindow($Interface/Buttons/MapButton, minimap)
	($Interface/Buttons/ZoomOut as Button).pressed.connect(_zoomPixel.bind(-1))
	($Interface/Buttons/ZoomDefault as Button).pressed.connect(_zoomDefault)
	($Interface/Buttons/ZoomIn as Button).pressed.connect(_zoomPixel.bind(1))


## O [param button] vale como a tecla da [param action], também segurado (o
## TmwControl repete a ação enquanto ela está apertada).
func _holdAction(button: Button, action: StringName) -> void:
	var send := func(pressed: bool) -> void:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
	button.button_down.connect(send.bind(true))
	button.button_up.connect(send.bind(false))


## O [param button] mostra e esconde a [param window], e fica apertado com ela
## aberta (também pela tecla).
func _toggleWindow(button: Button, window: Control) -> void:
	button.set_pressed_no_signal(window.visible)
	button.toggled.connect(window.set_visible)
	window.visibility_changed.connect(func() -> void: button.set_pressed_no_signal(window.visible))


## As janelas voltam como ficaram da última vez. O chat começa sempre fechado.
func _restoreWindows() -> void:
	windowMemory.savePath = windowsFile
	windowMemory.restore()
	windowMemory.track('inventory', inventory)
	windowMemory.track('stats', stats)
	windowMemory.track('skills', skills)
	windowMemory.track('minimap', minimap)
	_barOn = windowMemory.isOpen('shortcuts', true)
	shortcuts.visible = _barOn


func _showBar(on: bool) -> void:
	_barOn = on
	shortcuts.visible = on and not chat.isOpen()
	windowMemory.setOpen('shortcuts', on)


## O chat aberto toma o lugar da barra de atalhos e as teclas.
func _onChatToggled(on: bool) -> void:
	shortcuts.visible = _barOn and not on
	control.typing = on


## A conversa com o NPC usa o mesmo lugar da tela (o texto não enviado fica).
func _closeChatFor(box: Control) -> void:
	if box.visible:
		chat.close()


## O inventário sobe para o lugar do mini mapa quando ele não está na tela.
func _placeInventory() -> void:
	inventory.setTop(minimap.offset_bottom + PANEL_GAP if minimap.visible else minimap.offset_top)


# A interface e o controle recebem antes (são filhos).
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			# o Alt acelera (o Ctrl é o ataque)
			MOUSE_BUTTON_WHEEL_UP:
				_zoomBy(2.0 if event.alt_pressed else 1.25)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoomBy(0.5 if event.alt_pressed else 0.8)
	elif event is InputEventKey and event.physical_keycode == KEY_F6 and not event.echo:
		wholeMap.setKey(event.pressed)
	elif event is InputEventKey and event.physical_keycode == KEY_TAB and not event.echo:
		wholeMap.hold(event.pressed and not event.alt_pressed)  # o Alt + Tab é do sistema
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_0, KEY_KP_0:
				_zoomDefault()
			KEY_EQUAL, KEY_KP_ADD:
				_zoomPixel(1)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_zoomPixel(-1)
			# perto de um NPC, o Enter fala com ele (a ação interact, do TmwControl)
			KEY_ENTER, KEY_KP_ENTER:
				chat.open()
			KEY_F2:
				stats.visible = not stats.visible
			KEY_F3:
				inventory.visible = not inventory.visible
			KEY_F5:
				skills.visible = not skills.visible
			KEY_F7:
				chat.toggle()
			KEY_F8:
				_showBar(not _barOn)
			KEY_F12:
				chat.toggle(TmwChat.DEBUG)
			KEY_F11:
				setFullscreen(not isFullscreen())
			KEY_ESCAPE when shop.visible:
				shop.close()
			KEY_ESCAPE when isFullscreen():
				setFullscreen(false)
			KEY_ESCAPE:
				control.select(null)
				control.stopAuto()


func _zoomDefault() -> void:
	camera.zoom = Vector2.ONE * ZOOM_DEFAULT


func _zoomBy(factor: float) -> void:
	camera.zoom = (camera.zoom * factor).clampf(ZOOM_MIN, ZOOM_MAX)


## O próximo zoom do ZOOM_PIXEL acima (direction 1) ou abaixo (-1) do atual,
## que pode estar entre dois (depois da roda).
func _zoomPixel(direction: int) -> void:
	var zoom := camera.zoom.x
	var target := zoom
	for step in ZOOM_PIXEL:
		if direction > 0 and step > zoom + 0.001:
			target = step
			break
		if direction < 0 and step < zoom - 0.001:
			target = step
	camera.zoom = Vector2.ONE * target


## Na tela cheia, o zoom vai para o ZOOM_DEFAULT; ao sair, volta ao de antes.
func setFullscreen(on: bool) -> void:
	fullscreenButton.set_pressed_no_signal(on)
	if on == isFullscreen():
		return
	if on:
		_windowZoom = camera.zoom
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		camera.zoom = Vector2.ONE * ZOOM_DEFAULT
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		camera.zoom = _windowZoom


func isFullscreen() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
