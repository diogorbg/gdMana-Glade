class_name TmwNpc
extends Node2D
## NPC do TMW no cliente: desenha os sprites que o npcs.xml dá para a
## aparência [member sprite], mostra o nome com o mouse em cima e avisa o
## clique pelo sinal [signal clicked]. Não sabe nada do servidor: quem liga o
## clique à conversa é a cena. A origem é o pé (o centro do tile, no TMW); para
## a ordem por Y, ponha o NPC no mapa com [method TmxMap.addBeing].
##
## O clique usa o picking de física da Godot: o NPC liga o
## [member Viewport.physics_object_picking] da viewport dele.

## Clique com o botão esquerdo no NPC.
signal clicked(npc: TmwNpc)

## Aparência: o id do npcs.xml (a classe do eAthena).
@export var sprite := -1
## Nome mostrado (o que vem depois de # no nome do eAthena é escondido).
@export var displayName := '':
	set(value):
		displayName = value.get_slice('#', 0)
		if _label:
			_label.text = displayName
## Identificador livre para a cena (ex.: o npcId do servidor).
var npcId := ''
## Destaque igual ao do mouse em cima (mais claro e com o nome), ligado pela
## cena: ex.: o NPC com quem o controle vai falar.
var highlighted := false:
	set(value):
		highlighted = value
		_refreshLook()

const NPCS_XML := 'res://client/tmwBr/npcs.xml'
const HOVER := Color(1.25, 1.25, 1.25)
## Camada de física da área do clique (a 32).
const PICK_LAYER := 1 << 31

## id da aparência → [[xml do sprite, variante], ...] (lido do npcs.xml uma vez)
static var _db: Dictionary[int, Array] = {}

var _label: Label
var _area: Area2D
var _hovered := false


## Sprites de uma aparência: [[xml, variante], ...] (vazio = sem sprite, como
## os gatilhos e os warps).
static func spritesOf(id: int) -> Array:
	if _db.is_empty():
		_loadDb()
	return _db.get(id, [])


static func _loadDb() -> void:
	var root := TmxMap.readXml(NPCS_XML)
	if root == null:
		push_error('TmwNpc: npcs.xml não encontrado: %s' % NPCS_XML)
		return
	var spritesDir := NPCS_XML.get_base_dir().path_join('graphics/sprites')
	for npc in root.children:
		if npc.name != 'npc':
			continue
		var sprites := []
		for s in npc.children:
			if s.name == 'sprite':
				sprites.append([spritesDir.path_join(s.text.strip_edges()), s.attrInt('variant')])
		_db[npc.attrInt('id')] = sprites


## Se a aparência tem sprite (só esses NPCs aparecem e são clicáveis).
func hasSprite() -> bool:
	return not spritesOf(sprite).is_empty()


func _ready() -> void:
	var rect := Rect2()
	for entry in spritesOf(sprite):
		var s := TmwSprite.new()
		s.variant = entry[1]
		s.xmlPath = entry[0]
		add_child(s)
		rect = rect.merge(s.frameRect()) if rect.has_area() else s.frameRect()

	_label = Label.new()
	_label.text = displayName
	_label.visible = false
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override('font_size', 11)
	_label.add_theme_constant_override('outline_size', 3)
	_label.add_theme_color_override('font_outline_color', Color.BLACK)
	_label.size = Vector2(200, 16)
	_label.position = Vector2(-100, 0)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_refreshLook()

	if not rect.has_area():
		return
	_area = Area2D.new()
	# só para o clique: o picking só acha áreas com alguma camada, e a área
	# não procura nada (área não empurra corpos)
	_area.collision_layer = PICK_LAYER
	_area.collision_mask = 0
	var shape := CollisionShape2D.new()
	shape.shape = RectangleShape2D.new()
	shape.shape.size = rect.size
	shape.position = rect.get_center()
	_area.add_child(shape)
	add_child(_area)
	_area.input_event.connect(_onInput)
	_area.mouse_entered.connect(_hover.bind(true))
	_area.mouse_exited.connect(_hover.bind(false))
	get_viewport().physics_object_picking = true
	get_viewport().physics_object_picking_first_only = true
	_updatePickable()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_updatePickable()


## Escondido, não recebe clique (a Area2D não olha a visibilidade).
func _updatePickable() -> void:
	if _area:
		_area.input_pickable = is_visible_in_tree()
		if not _area.input_pickable:
			_hover(false)


func _hover(on: bool) -> void:
	if on == _hovered:
		return
	_hovered = on
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if on else Input.CURSOR_ARROW)
	_refreshLook()


func _refreshLook() -> void:
	var on := _hovered or highlighted
	modulate = HOVER if on else Color.WHITE
	if _label:
		_label.visible = on


func _onInput(_viewport: Node, event: InputEvent, _shapeIdx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(self)
