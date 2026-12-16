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
## F9 opções, F12 depurador), e o Tab segurado também mostra o mapa inteiro. + e -
## dão zoom, 0 volta ao zoom padrão, Enter abre o chat, F11 liga e desliga a tela
## cheia e o Esc fecha as opções ou a loja, ou tira a seleção e desliga o
## automático. Os atalhos são da GladeShortcuts, e o resto, do TmwControl.
## Os botões no alto, à direita (Interface/Buttons), fazem o mesmo que as teclas.

## O mapa em que o jogador está foi carregado, com os seres.
signal mapLoaded

const TMX := 'maps/%s.tmx'
## A cena montada pelo bakeTmx.gd.
const SCENE := 'maps/%s.scn'
## O zoom é sempre inteiro: cada pixel do mapa vira um número exato de pixels da tela.
const ZOOM_MIN := 1.0
const ZOOM_MAX := 8.0
## O zoom ao abrir, ao entrar na tela cheia e na tecla 0.
const ZOOM_DEFAULT := 2.0
## Entre uma janela e a outra, em pixels.
const PANEL_GAP := 8.0
## Entre as barras do jogador e os botões do alto, em pixels.
const BUTTONS_GAP := 4.0
## O lugar das janelas, em pixels: elas saem dele só se o que está acima (ou ao
## lado) cresce. Ver _layout.
const TOP := 48.0
const MOB_TOP := 56.0
const STATS_TOP := 100.0
const SKILLS_LEFT := 214.0

## Carrega o mapa pela cena montada (SCENE), se ela existe; desligado, monta na
## hora pelo .tmx. Para comparar o tempo da troca de mapa.
@export var useScenes := true
## Onde a barra de atalhos guarda os de cada personagem ('' = não guarda).
@export var shortcutsFile := 'user://shortcuts.cfg'
## Onde ficam os monstros ignorados e o que se estimou deles ('' = não guarda).
@export var mobsFile := 'user://mobs.cfg'
## Onde ficam os jogadores ignorados ('' = não guarda).
@export var ignoredFile := 'user://ignored.cfg'
## Onde ficam as janelas deixadas abertas ('' = não guarda).
@export var windowsFile := 'user://windows.cfg'
## Onde ficam as opções do jogador ('' = não guarda).
@export var optionsFile := 'user://options.cfg'

@onready var map: TmxMap = $Map
@onready var player: TmwPlayer = $Player
@onready var camera: Camera2D = $Player/Camera2D
@onready var world: TmwWorld = $World
@onready var mobMemory: GladeMobMemory = $MobMemory
@onready var playerMemory: GladePlayerMemory = $PlayerMemory
@onready var windowMemory: GladeWindowMemory = $WindowMemory
@onready var control: TmwControl = $Control
@onready var fade: TmwFade = $Fade
@onready var dialogBox: DialogBox = $Interface/DialogBox
@onready var pageBox: PageBox = $Interface/PageBox
@onready var inventory: GladeInventory = $Interface/Inventory
@onready var stats: GladeStats = $Interface/Stats
@onready var skills: GladeSkillWindow = $Interface/Skills
@onready var shop: GladeShop = $Interface/Shop
@onready var shortcuts: GladeShortcuts = $Interface/Shortcuts
@onready var chat: GladeChat = $Interface/Chat
@onready var minimap: TmwMinimap = $Interface/Minimap
@onready var wholeMap: TmwWholeMap = $Interface/WholeMap
@onready var options: GladeOptions = $Interface/Options
@onready var buttons: HFlowContainer = $Interface/Buttons
@onready var statusBars: GladeStatusBars = $Interface/StatusBars
@onready var mobPanel: GladeMobPanel = $Interface/MobPanel
@onready var playerPanel: GladePlayerPanel = $Interface/PlayerPanel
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


func _init() -> void:
	setupContent()


func _ready() -> void:
	camera.zoom = Vector2.ONE * ZOOM_DEFAULT
	view.mapEntered.connect(_onMapEntered)
	view.positionFixed.connect(_onPositionFixed)
	inventory.canUse = control.isFree
	shortcuts.canUse = control.isFree
	skills.canUse = control.isFree
	shortcuts.castSpell = control.castSpell
	skills.castSpell = control.castSpell
	chat.castSpell = control.castSpell
	chat.canOpen = func() -> bool: return not dialogBox.visible and not pageBox.visible
	chat.isSilenced = playerMemory.isSilenced
	world.isSilenced = playerMemory.isSilenced
	chat.toggled.connect(_onChatToggled)
	playerPanel.whisperAsked.connect(func(playerName: String) -> void: chat.open(GladeChat.WHISPER + playerName))
	shortcuts.item_rect_changed.connect(_onBarMoved)
	_onBarMoved()
	dialogBox.visibility_changed.connect(_closeChatFor.bind(dialogBox))
	pageBox.visibility_changed.connect(_closeChatFor.bind(pageBox))
	world.noticed.connect(chat.addNotice)
	pageBox.markdown.imageOf = GladeContent.pageImage
	_setupButtons()
	wholeMap.tapped.connect(func() -> void: minimap.visible = not minimap.visible)
	options.scaleChanged.connect(_onScaleChanged)
	minimap.visibility_changed.connect(_layout)
	for panel: Control in [buttons, statusBars, stats]:
		panel.resized.connect(_layout)
	get_viewport().size_changed.connect(_layout)
	_layout()


## Põe os dados do TMW no [GladeContent]: os itens do items.xml e as skills do
## skills.xml. O cliente chama ao nascer; sem ele (ex.: uma cena de teste), chame antes.
static func setupContent() -> void:
	GladeContent.items = TmwItems.new()
	GladeContent.skills = TmwSkills.new()


## Entra no jogo. Uma vez, com o cliente já na árvore.
func enter(newSession: PlayerSession) -> void:
	session = newSession
	_restoreWindows()
	options.savePath = optionsFile
	options.restore()
	world.setup(session, view)
	mobMemory.savePath = mobsFile
	mobMemory.setup(session, view)
	mobMemory.mobDistance = world.mobDistance
	playerMemory.savePath = ignoredFile
	playerMemory.setup(session)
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
	mobPanel.setup(control, mobMemory)
	playerPanel.setup(control, playerMemory)
	($Interface/AutoNotice as GladeAutoNotice).setup(control, mobPanel)
	statusBars.setup(session)
	($Interface/DeathNotice as GladeDeathNotice).setup(session)
	session.enter(view, UiChannel.new(dialogBox, pageBox), TranslationServer.get_locale())


# --- O mapa -----------------------------------------------------------------

## O jogador chegou a um mapa: o primeiro, ou um warp. No mesmo mapa, só o põe no
## tile; em outro (ou em outra cópia do mesmo), troca o mapa com a tela escura. Enquanto escurece, ele continua
## andando no antigo (sem parar no warp); enquanto clareia, já anda no novo.
func _onMapEntered(_mapId: String, cell: Vector2i) -> void:
	_arrival = cell
	if control.changingMap:
		return  # a troca em andamento leva ao destino novo
	if world.mapId == '':
		_loadMap()
		return
	control.cancel()
	if world.isCurrent():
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


## O servidor recusou o passo: o jogador para no tile em que ele o tem. Sem refazer
## o caminho, que, com os mapas diferentes nos dois lados, nunca acabaria.
func _onPositionFixed(cell: Vector2i) -> void:
	_arrival = cell
	if control.changingMap:
		return  # o _loadMap o põe lá
	control.cancel()
	player.stop()
	player.position = map.cellCenter(cell)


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
	_toggleWindow($Interface/Buttons/OptionsButton, options)
	($Interface/Buttons/ZoomOut as Button).pressed.connect(_zoomBy.bind(-1))
	($Interface/Buttons/ZoomDefault as Button).pressed.connect(_zoomDefault)
	($Interface/Buttons/ZoomIn as Button).pressed.connect(_zoomBy.bind(1))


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


## As janelas voltam como ficaram da última vez. O chat e as opções começam
## sempre fechados.
func _restoreWindows() -> void:
	windowMemory.savePath = windowsFile
	windowMemory.restore()
	windowMemory.track('inventory', inventory)
	inventory.setSort(windowMemory.choiceOf('inventorySort'))
	inventory.sortChanged.connect(func(sort: GladeInventory.Sort) -> void: windowMemory.setChoice('inventorySort', sort))
	windowMemory.track('stats', stats)
	windowMemory.track('skills', skills)
	windowMemory.track('minimap', minimap)
	_barOn = windowMemory.isOpen('shortcuts', true)
	shortcuts.visible = _barOn


func _showBar(on: bool) -> void:
	_barOn = on
	shortcuts.visible = on and not chat.isOpen()
	windowMemory.setOpen('shortcuts', on)


## No controle, a barra é mais alta.
func _onBarMoved() -> void:
	chat.barHeight = shortcuts.size.y
	chat.barLeft = shortcuts.position.x


## O chat aberto toma o lugar da barra de atalhos e as teclas.
func _onChatToggled(on: bool) -> void:
	shortcuts.visible = _barOn and not on
	control.typing = on


## A conversa com o NPC usa o mesmo lugar da tela (o texto não enviado fica).
func _closeChatFor(box: Control) -> void:
	if box.visible:
		chat.close()


# --- O tamanho e o lugar das janelas ------------------------------------------

## O jogador mudou o tamanho de uma parte da interface (a janela de opções).
func _onScaleChanged(part: GladeOptions.Part, factor: float) -> void:
	match part:
		GladeOptions.Part.INTERFACE:
			for panel: Control in [buttons, statusBars, mobPanel, playerPanel, $Interface/AutoNotice]:
				ContentScale.apply(panel, factor)
			_layout()
		GladeOptions.Part.WINDOWS:
			for window: Control in [inventory, stats, skills, shop, options, $Interface/DeathNotice]:
				ContentScale.apply(window, factor)
			GladeItemTip.contentScale = factor
			_layout()
		GladeOptions.Part.SHORTCUTS:
			shortcuts.contentScale = factor
		GladeOptions.Part.CHAT:
			chat.contentScale = factor
		GladeOptions.Part.DIALOG:
			dialogBox.contentScale = factor
			pageBox.contentScale = factor


## Os botões, ao lado das barras, quebram em linhas quando não cabem, e as
## janelas ficam abaixo deles ou das barras. O inventário sobe para o lugar do mini
## mapa quando ele não está na tela.
func _layout() -> void:
	var bars := statusBars.position + statusBars.get_combined_minimum_size()
	buttons.offset_left = bars.x + BUTTONS_GAP
	var buttonsEnd := buttons.position.y + buttons.size.y
	var top := maxf(TOP, buttonsEnd + PANEL_GAP)
	minimap.offset_bottom += top - minimap.offset_top
	minimap.offset_top = top
	inventory.setTop(minimap.offset_bottom + PANEL_GAP if minimap.visible else top, options.scaleOf(GladeOptions.Part.WINDOWS))
	shop.setTop(top, options.scaleOf(GladeOptions.Part.WINDOWS))
	for panel: Control in [mobPanel, playerPanel]:
		panel.offset_top = maxf(MOB_TOP, buttonsEnd + 2 * PANEL_GAP)
		panel.offset_bottom = panel.offset_top
	stats.offset_top = maxf(STATS_TOP, bars.y + PANEL_GAP)
	stats.offset_bottom = stats.offset_top
	var statsEnd := stats.offset_left + stats.get_combined_minimum_size().x
	skills.place(Vector2(maxf(SKILLS_LEFT, statsEnd + PANEL_GAP), stats.offset_top))


# A interface e o controle recebem antes (são filhos).
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_F6 and not event.echo:
		wholeMap.setKey(event.pressed)
	elif event is InputEventKey and event.physical_keycode == KEY_TAB and not event.echo:
		wholeMap.hold(event.pressed and not event.alt_pressed)  # o Alt + Tab é do sistema
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_0, KEY_KP_0:
				_zoomDefault()
			KEY_EQUAL, KEY_KP_ADD:
				_zoomBy(1)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_zoomBy(-1)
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
			KEY_F9:
				options.visible = not options.visible
			KEY_F12:
				chat.toggle(GladeChat.DEBUG)
			KEY_F11:
				setFullscreen(not isFullscreen())
			KEY_ESCAPE when options.visible:
				options.hide()
			KEY_ESCAPE when shop.visible:
				shop.close()
			KEY_ESCAPE:
				control.select(null)
				control.stopAuto()


func _zoomDefault() -> void:
	camera.zoom = Vector2.ONE * ZOOM_DEFAULT


func _zoomBy(step: int) -> void:
	camera.zoom = Vector2.ONE * clampf(camera.zoom.x + step, ZOOM_MIN, ZOOM_MAX)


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
