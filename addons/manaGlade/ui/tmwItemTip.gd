class_name TmwItemTip
extends VBoxContainer
## A dica flutuante de um item, como o ItemPopup do ManaVerse: o ícone, o nome
## na cor do tipo, o tipo, a descrição, o que ele pede e dá, e o peso. Tudo vem
## do [TmwItems]. É o que o _make_custom_tooltip de quem mostra o item devolve
## (ver [TmwItemList] e [TmwShortcutSlot]).

## A largura em que o texto quebra, em pixels (no ManaVerse, 196).
const WIDTH := 260.0
## As cores do nome, pelo tipo: as do tema jewelry do ManaVerse.
const COLOR_EQUIP := Color('f8eb7c')
const COLOR_USABLE := Color('b4d7ec')
const COLOR_GENERIC := Color('dbdbdb')
const COLOR_EFFECT := Color('a6e3a1')
const COLOR_DIM := Color(1, 1, 1, 0.6)
## O espaço até a janela, no [method placeBeside], em pixels.
const GAP := 4

## O tamanho das letras e do ícone (ver [ContentScale]), o mesmo em todo lugar
## que mostra a dica: ela não segue o da barra de atalhos.
static var contentScale := 1.0

## A janela a não cobrir e a altura da linha, na tela (vazio = junto do mouse).
var _beside := Rect2()
var _top := 0.0


## A dica do [param item], com a [param note] embaixo ('' = nenhuma).
static func create(item: int, note := '') -> TmwItemTip:
	var tip := TmwItemTip.new()
	ContentScale.apply(tip, contentScale)  # antes: as linhas são medidas ao entrar
	tip._build(item, note)
	return tip


## Põe a dica à esquerda da [param panel] (à direita, se não couber), na altura
## [param y] do [param control], em vez de junto do mouse.
func placeBeside(panel: Control, control: Control, y: float) -> void:
	_beside = panel.get_screen_transform() * Rect2(Vector2.ZERO, panel.size)
	_top = (control.get_screen_transform() * Vector2(0, y)).y


func _enter_tree() -> void:
	var popup := get_window() as Popup
	if popup and _beside.has_area():
		# a Godot põe a dica junto do mouse antes de mostrar: só depois dá para mudar
		popup.visibility_changed.connect(_place.bind(popup))
		popup.size_changed.connect(_place.bind(popup))


func _place(popup: Popup) -> void:
	if not popup.visible:
		return
	var screen := _screenOf(popup)
	var at := Vector2(_beside.position.x - GAP - popup.size.x, _top)
	if at.x < screen.position.x and _beside.end.x + GAP + popup.size.x <= screen.end.x:
		at.x = _beside.end.x + GAP
	popup.position = at.min(screen.end - Vector2(popup.size)).max(screen.position)


## Onde a janela da dica cabe: a tela do jogo ou, na janela nativa, o monitor.
func _screenOf(popup: Popup) -> Rect2:
	if not popup.is_embedded():
		return DisplayServer.screen_get_usable_rect(popup.current_screen)
	var view := popup.get_parent().get_viewport()
	while not view.gui_embed_subwindows:
		view = view.get_parent().get_viewport()
	return view.get_visible_rect()


func _build(item: int, note: String) -> void:
	var info := TmwItems.infoOf(item)
	var header := HBoxContainer.new()
	header.add_theme_constant_override('separation', 8)
	add_child(header)
	var icon := TmwItems.iconOf(item)
	if icon:
		var picture := TextureRect.new()
		picture.texture = icon
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = (icon.get_size() * contentScale).round()
		header.add_child(picture)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override('separation', 0)
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(titles)
	_addLine(titles, TmwItems.displayNameOf(item), _colorOf(info.type if info else ''))
	if info:
		_addLine(titles, _kindOf(info.type), COLOR_DIM)
		if info.description:
			_addLine(self, tr(info.description))
		_addLine(self, '\n'.join(TmwItems.effectLines(item)), COLOR_EFFECT)
		if info.weight > 0:
			_addLine(self, tr('Weight: %s') % TmwItems.weightText(info.weight), COLOR_DIM)
	_addLine(self, note, COLOR_DIM)


func _addLine(box: Control, text: String, color := Color.WHITE) -> void:
	if not text:
		return
	var label := Label.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	label.add_theme_color_override('font_color', color)
	box.add_child(label)
	var width := roundf(WIDTH * contentScale)
	if box == self and label.get_minimum_size().x > width:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = width
		# a janela da dica mede a altura antes de o contêiner dar a largura
		label.size.x = width


func _colorOf(type: String) -> Color:
	if type.begins_with('equip-'):
		return COLOR_EQUIP
	return COLOR_USABLE if type == 'usable' else COLOR_GENERIC


## O nome do type do items.xml ('' = nada a dizer).
func _kindOf(type: String) -> String:
	match type:
		'usable': return tr('Usable')
		'coin': return tr('Coin')
		'equip-1hand': return tr('One-handed weapon')
		'equip-2hand': return tr('Two-handed weapon')
		'equip-ammo': return tr('Ammunition')
		'equip-shield': return tr('Shield')
		'equip-head': return tr('Head')
		'equip-torso': return tr('Torso')
		'equip-arms': return tr('Hands')
		'equip-legs': return tr('Legs')
		'equip-feet': return tr('Feet')
		'equip-ring': return tr('Ring')
		'equip-necklace': return tr('Necklace')
		'equip-charm': return tr('Charm')
	return ''
