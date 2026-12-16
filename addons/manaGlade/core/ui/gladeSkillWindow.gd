class_name GladeSkillWindow
extends PanelContainer
## As skills do jogador: uma linha por skill, com o ícone, o nome (do
## [member GladeContent.skills]) e o nível. A que dá magias tem uma linha por magia, com a
## palavra (os números na dica): o clique a lança, e arrastar a leva à
## [GladeShortcuts]. Segue a sessão dada no [method setup].
##
## A lista não pega o foco: as teclas continuam com o jogo.

## A magia que a mana de agora não paga.
const NO_MANA_COLOR := Color(1, 1, 1, 0.4)

## Se o jogador pode lançar uma magia agora (o TmwClient troca: o control.isFree).
var canUse := func() -> bool: return true
## Lança a magia da palavra (o TmwClient troca: o control.castSpell, que sabe o alvo).
var castSpell := func(word: String) -> void: _session.castSpell(word)

var _session: PlayerSession
## A skill sem ícone leva um vazio do mesmo tamanho (os nomes ficam alinhados).
var _noIcon := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
## A magia do clique, lançada ao soltar ('' = nenhuma, ou virou arrastar).
var _pressed := ''

@onready var _list: ItemList = %list


## Uma vez, antes do [method PlayerSession.enter].
func setup(session: PlayerSession) -> void:
	_session = session
	session.entered.connect(_refresh)
	session.skillChanged.connect(_refresh.unbind(2))
	session.spellsChanged.connect(_refresh)
	session.statusChanged.connect(_onStatusChanged)


func _ready() -> void:
	_list.item_clicked.connect(_onItemClicked)
	_list.gui_input.connect(_onListInput)
	_list.set_drag_forwarding(_dragSpell, Callable(), Callable())


## Põe o canto da janela em [param at]. A lista que não cabe na tela rola.
func place(at: Vector2) -> void:
	offset_left = at.x
	offset_right = at.x
	offset_top = at.y
	offset_bottom = at.y
	_list.custom_maximum_size.y = GladeItemList.roomOf(_list, self)


func _refresh() -> void:
	_list.clear()
	var ids := _session.skills.keys()
	ids.sort()
	for id: int in ids:
		var text := tr('%s (level %d)') % [GladeContent.skills.displayNameOf(id), _session.skills[id]]
		var spells := _session.spells.values().filter(func(s: SpellInfo) -> bool: return s.skill == id)
		if spells.is_empty():
			_addRow(id, text)
		for spell: SpellInfo in spells:
			var i := _addRow(id, '%s  %s' % [text, spell.word])
			_list.set_item_metadata(i, spell.word)
			_list.set_item_tooltip(i, _tooltipOf(spell))
	_showMana()


## A linha sem magia fica com a palavra '' no metadata.
func _addRow(id: int, text: String) -> int:
	var icon := GladeContent.skills.iconOf(id)
	var i := _list.add_item(text, icon if icon else _noIcon, false)
	_list.set_item_metadata(i, '')
	_list.set_item_tooltip_enabled(i, false)
	return i


func _tooltipOf(spell: SpellInfo) -> String:
	var lines := PackedStringArray()
	if spell.mana > 0:
		lines.append(tr('Mana: %d') % spell.mana)
	if spell.castDelay > 0:
		lines.append(tr('Recharge: %s s') % String.num(spell.castDelay / 1000.0, 1).trim_suffix('.0'))
	if spell.range >= 0:
		lines.append(tr('Range: %d') % spell.range)
	match spell.target:
		SpellInfo.Target.PLAYER: lines.append(tr('Target: a player'))
		SpellInfo.Target.OTHER_PLAYER: lines.append(tr('Target: another player'))
		SpellInfo.Target.MOB: lines.append(tr('Target: the selected monster'))
		SpellInfo.Target.BEING: lines.append(tr('Target: the selected monster, or yourself'))
	if spell.catalysts:
		lines.append(tr('Requires: %s') % GladeContent.items.listText(spell.catalysts))
	if spell.components:
		lines.append(tr('Uses up: %s') % GladeContent.items.listText(spell.components))
	lines.append(tr('Click: cast. Drag: put in the shortcuts'))
	return '\n'.join(lines)


## Só as cores: a mana muda o tempo todo, e refazer a lista fecharia a dica.
func _showMana() -> void:
	var sp := _session.getStat(PlayerSession.Stat.SP)
	for i in _list.item_count:
		var spell: SpellInfo = _session.spells.get(_list.get_item_metadata(i))
		var color := NO_MANA_COLOR if spell and spell.mana > sp else Color.WHITE
		_list.set_item_icon_modulate(i, color)
		_list.set_item_custom_fg_color(i, color)


func _onStatusChanged(type: PlayerSession.Stat, _value: int) -> void:
	if type == PlayerSession.Stat.SP:
		_showMana()


func _onItemClicked(index: int, _at: Vector2, button: int) -> void:
	if button == MOUSE_BUTTON_LEFT:
		_pressed = _list.get_item_metadata(index)


func _onListInput(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _pressed:
		var word := _pressed
		_pressed = ''
		activate(word)


func _dragSpell(at: Vector2) -> Variant:
	var index := _list.get_item_at_position(at, true)
	_pressed = ''
	var spell: SpellInfo = _session.spells.get(_list.get_item_metadata(index)) if index >= 0 else null
	if not spell:
		return null
	_list.set_drag_preview(GladeShortcutSlot.dragPreview(GladeContent.skills.iconOf(spell.skill), spell.word))
	return GladeShortcutSlot.spellDrag(spell.word)


## Lança a magia [param word], como o clique.
func activate(word: String) -> void:
	if _session.spells.has(word) and canUse.call():
		castSpell.call(word)
