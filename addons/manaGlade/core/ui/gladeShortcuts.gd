class_name GladeShortcuts
extends HBoxContainer
## A barra de atalhos: SIZE espaços em grupos de GROUP, cada um com um item (o
## uso equipa, tira ou usa, como o clique no inventário) ou uma magia (a palavra).
## Embaixo de cada um, a recarga das magias e o tempo do
## efeito que o uso começou. Ver docs/cliente-tmwBr.md, "Interface".
##   shortcuts.setup(session)     # uma vez, antes do session.enter(...)
##
## As teclas e os botões são as ações shortcut_1...shortcut_12 do projeto. No
## controle, segurando a shortcut_layer (o LT), o direcional do 1 ao 4 vira o
## do 5 ao 8, e os botões do 9 ao 12 só valem com ela (senão, ficam com o jogo).
## Com o controle, cada grupo vira uma cruz, como os botões nele.

const SIZE := 12
const GROUP := 4
## Entre os espaços de um grupo, em pixels.
const SEPARATION := 2.0
## O lugar de cada espaço do grupo, em espaços: em fila, e na cruz do controle
## (← ↑ → ↓, ou X Y B A).
const ROW: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(2, 0), Vector2(3, 0)]
const CROSS: Array[Vector2] = [Vector2(0, 0.5), Vector2(1, 0), Vector2(2, 0.5), Vector2(1, 1)]
const ACTION := 'shortcut_%d'
const LAYER_ACTION := 'shortcut_layer'
## O efeito que começa até isso (ms) depois de usar um atalho é dele.
const EFFECT_WAIT := 1000
## Os grupos que a camada do controle não alcança agora ficam assim.
const DIM := Color(1, 1, 1, 0.5)
const SLOT_SCENE := preload('gladeShortcutSlot.tscn')
const DRAG := GladeShortcutSlot.DRAG
const DRAG_FROM := GladeShortcutSlot.DRAG_FROM
const JOY_NAMES := {
	JOY_BUTTON_A: 'A', JOY_BUTTON_B: 'B', JOY_BUTTON_X: 'X', JOY_BUTTON_Y: 'Y',
	JOY_BUTTON_DPAD_LEFT: '←', JOY_BUTTON_DPAD_UP: '↑',
	JOY_BUTTON_DPAD_RIGHT: '→', JOY_BUTTON_DPAD_DOWN: '↓',
}

## Se o jogador pode usar um atalho agora (o TmwClient troca: o control.isFree).
var canUse := func() -> bool: return true
## Lança a magia da palavra (o TmwClient troca: o control.castSpell, que sabe o alvo).
var castSpell := func(word: String) -> void: _session.castSpell(word)
## O tamanho dos espaços e das letras (ver [ContentScale]).
var contentScale := 1.0:
	set(value):
		contentScale = value
		ContentScale.apply(self, value)
		_place()
## Onde os atalhos ficam salvos, por personagem ('' = não salva).
var savePath := ''
## Cada espaço: {} (vazio), {item = id} ou {spell = palavra}, com o effect (o id
## do efeito que o uso dele começou) quando já se viu um.
var shortcuts: Array[Dictionary] = []

var _session: PlayerSession
var _slots: Array[GladeShortcutSlot] = []
## O último aperto veio do controle (os nomes das teclas e o desenho são os dele).
var _joypad := false
var _layer := false
## O último uso, para o efeito que vier depois (ver EFFECT_WAIT).
var _lastUse: Dictionary = {}
var _lastUseTime := 0
## A duração de cada efeito ao começar (a barra é o que falta disso).
var _effectTotals: Dictionary[int, int] = {}


func _init() -> void:
	shortcuts.resize(SIZE)
	for i in SIZE:
		shortcuts[i] = {}


func _ready() -> void:
	for g in SIZE / GROUP:
		var group := Control.new()
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(group)
		for i in GROUP:
			var slot: GladeShortcutSlot = SLOT_SCENE.instantiate()
			var index := g * GROUP + i
			slot.pressed.connect(use.bind(index))
			slot.dropped.connect(_onDropped.bind(index))
			slot.removed.connect(clearSlot.bind(index))
			slot.fieldsOf = func(item: int) -> Dictionary: return _session.getItemFields(item) if _session else {}
			group.add_child(slot)
			_slots.append(slot)
	_place()
	_showKeys()
	_refresh()


## Uma vez, antes do [method PlayerSession.enter].
func setup(session: PlayerSession) -> void:
	_session = session
	session.entered.connect(_onEntered)
	session.itemChanged.connect(_refresh.unbind(2))
	session.equipChanged.connect(_refresh.unbind(3))
	session.spellsChanged.connect(_refresh)
	session.statusChanged.connect(_onStatusChanged)
	session.effectStarted.connect(_onEffectStarted)


# --- Os atalhos ------------------------------------------------------------

func setItem(index: int, item: int) -> void:
	_put(index, {item = item})


func setSpell(index: int, word: String) -> void:
	_put(index, {spell = word})


func clearSlot(index: int) -> void:
	_put(index, {})


func isEmpty() -> bool:
	return shortcuts.all(func(s: Dictionary) -> bool: return s.is_empty())


## Usa o atalho do espaço [param index]: o item que o jogador tem, ou a magia.
func use(index: int) -> void:
	var s := shortcuts[index]
	if s.is_empty() or not _session or not canUse.call():
		return
	_lastUse = s
	_lastUseTime = Time.get_ticks_msec()
	if s.has('spell'):
		castSpell.call(s.spell)
		return
	var item: int = s.item
	if not _session.items.has(item):
		return
	if _session.isEquipped(item):
		_session.unequip(item)
	elif GladeContent.items.isEquipment(item):
		_session.equip(item)
	else:
		_session.useItem(item)


func _put(index: int, content: Dictionary) -> void:
	shortcuts[index] = content
	_refresh()
	_save()


# --- Teclas e botões --------------------------------------------------------

## Se a camada do controle (shortcut_layer) está segurada. O TmwControl a
## consulta para não repetir o ataque e o pegar com o LT apertado.
static func layerHeld() -> bool:
	return InputMap.has_action(LAYER_ACTION) and Input.is_action_pressed(LAYER_ACTION)


## O espaço que o aperto [param event] usa (-1 = nenhum).
func slotOf(event: InputEvent) -> int:
	if not event.is_pressed() or event.is_echo():
		return -1
	var joypad := event is InputEventJoypadButton
	for i in SIZE:
		var action := ACTION % (i + 1)
		if not InputMap.has_action(action) or not event.is_action_pressed(action, false, true):
			continue
		if not joypad or (i >= GROUP and i < 2 * GROUP):
			return i
		if i < GROUP:
			return i + GROUP if layerHeld() else i
		return i if layerHeld() else -1
	return -1


## Só observa: os nomes das teclas e o desenho seguem o último aparelho usado.
## O clique na própria barra não conta: o espaço sairia de baixo do mouse.
func _input(event: InputEvent) -> void:
	var joypad := _joypad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		joypad = true
	elif event is InputEventKey or (event is InputEventMouseButton and not _isOver(event)):
		joypad = false
	if joypad != _joypad:
		_joypad = joypad
		_place()
		_showKeys()


func _isOver(event: InputEventMouse) -> bool:
	return is_visible_in_tree() and Rect2(Vector2.ZERO, size).has_point((make_input_local(event) as InputEventMouse).position)


func _unhandled_input(event: InputEvent) -> void:
	var index := slotOf(event)
	if index >= 0:
		get_viewport().set_input_as_handled()
		use(index)


## Os espaços de cada grupo, em fila ou em cruz (no controle).
func _place() -> void:
	var places := CROSS if _joypad else ROW
	for i in _slots.size():
		var slot := _slots[i]
		slot.size = slot.custom_minimum_size  # o grupo não é um contêiner: ela não encolhe sozinha
		slot.position = places[i % GROUP] * (slot.custom_minimum_size + Vector2.ONE * SEPARATION)
		var group := slot.get_parent() as Control
		var end := slot.position + slot.custom_minimum_size
		group.custom_minimum_size = end if i % GROUP == 0 else group.custom_minimum_size.max(end)


## O nome da tecla de cada espaço, pelas ações do projeto (no controle, com o
## LT dos grupos da camada).
func _showKeys() -> void:
	for i in _slots.size():
		var action := ACTION % ((i % GROUP if _joypad and i < 2 * GROUP else i) + 1)
		var key := ''
		var events: Array[InputEvent] = InputMap.action_get_events(action) if InputMap.has_action(action) else ([] as Array[InputEvent])
		for event in events:
			if _joypad and event is InputEventJoypadButton:
				key = JOY_NAMES.get(event.button_index, str(event.button_index))
			elif not _joypad and event is InputEventKey:
				var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
				# a letra do layout do jogador (o headless não sabe)
				if event.physical_keycode and DisplayServer.get_name() != 'headless':
					code = DisplayServer.keyboard_get_keycode_from_physical(code)
				key = OS.get_keycode_string(code)
			if key:
				break
		if _joypad and i >= GROUP and key:
			key = 'LT' + key
		_slots[i].setKey(key)
	_showLayer()


## No controle, o grupo do direcional sozinho ou os da camada, conforme o LT.
func _showLayer() -> void:
	for g in get_child_count():
		var reachable := not _joypad or (g == 0) != _layer
		(get_child(g) as Control).modulate = Color.WHITE if reachable else DIM


# --- O que se vê ------------------------------------------------------------

func _refresh() -> void:
	for i in _slots.size():
		var s := shortcuts[i]
		var slot := _slots[i]
		slot.dragData = {DRAG: s, DRAG_FROM: i} if not s.is_empty() else {}
		if s.is_empty():
			slot.display(null, '', '', true)
			slot.tooltip_text = tr('Drag an item or a spell here')
		elif s.has('spell'):
			# a que o jogador não tem (mais) fica com a palavra, apagada
			var spell: SpellInfo = _session.spells.get(s.spell) if _session else null
			var available := spell != null and spell.mana <= _session.getStat(PlayerSession.Stat.SP)
			slot.display(GladeContent.skills.iconOf(spell.skill) if spell else null, s.spell, '', available)
			slot.tooltip_text = '%s  %s' % [GladeContent.skills.displayNameOf(spell.skill), s.spell] if spell else s.spell
		else:
			var item: int = s.item
			var amount: int = _session.items.get(item, 0) if _session else 0
			var corner := ''
			if _session and _session.isEquipped(item):
				corner = 'E'
			elif amount > 1 or not GladeContent.items.isEquipment(item):
				corner = str(amount)
			slot.display(GladeContent.items.iconOf(item), GladeContent.items.displayNameOf(item), corner, amount > 0)
			slot.tooltip_text = GladeContent.items.displayNameOf(item)
		if not s.is_empty():
			slot.tooltip_text += '\n' + tr('Right-click or drag out: remove')


## A mana acende e apaga as magias.
func _onStatusChanged(type: PlayerSession.Stat, _value: int) -> void:
	if type == PlayerSession.Stat.SP and shortcuts.any(func(s: Dictionary) -> bool: return s.has('spell')):
		_refresh()


func _process(_delta: float) -> void:
	if layerHeld() != _layer:
		_layer = not _layer
		_showLayer()
	if not _session:
		return
	var castLeft := _session.castTimeLeft()
	for i in _slots.size():
		var s := shortcuts[i]
		var recharge := 0.0
		if s.has('spell') and castLeft > 0:
			recharge = float(castLeft) / maxi(_session.castDelay, castLeft)
		var effect := 0.0
		var id: int = s.get('effect', -1)
		var left := _session.effectTimeLeft(id) if id >= 0 else 0
		if left > 0:
			effect = float(left) / maxi(_effectTotals.get(id, left), left)
		_slots[i].setTimes(recharge, effect)


func _onEffectStarted(effect: int, _value: int, msLeft: int) -> void:
	_effectTotals[effect] = msLeft
	if _lastUse.is_empty() or Time.get_ticks_msec() - _lastUseTime > EFFECT_WAIT:
		return
	# todos os espaços com o mesmo atalho
	var used := _lastUse.duplicate()
	used.erase('effect')
	_lastUse = {}
	var changed := false
	for s in shortcuts:
		var same := s.duplicate()
		same.erase('effect')
		if same == used and s.get('effect', -1) != effect:
			s.effect = effect
			changed = true
	if changed:
		_save()


# --- Arrastar ---------------------------------------------------------------

## O atalho arrastado ficou no espaço [param index]: vindo de outro espaço,
## os dois trocam.
func _onDropped(data: Dictionary, index: int) -> void:
	var from: int = data.get(DRAG_FROM, -1)
	var content: Dictionary = data[DRAG]
	if from == index:
		return
	if from >= 0:
		shortcuts[from] = shortcuts[index]
	_put(index, content.duplicate())


# --- Salvar -----------------------------------------------------------------

func _onEntered() -> void:
	for effect in _session.effects:
		_effectTotals[effect] = _session.effectTimeLeft(effect)
	_load()
	_refresh()


func _load() -> void:
	if not savePath or not FileAccess.file_exists(savePath):
		return
	var file := ConfigFile.new()
	var err := file.load(savePath)
	if err:
		push_warning('GladeShortcuts: não consegui ler %s (%s).' % [savePath, error_string(err)])
		return
	var saved: Variant = file.get_value(_session.playerName, 'shortcuts', [])
	if saved is not Array:
		return
	for i in mini(saved.size(), SIZE):
		var s: Variant = saved[i]
		var content := {}
		if s is Dictionary and s.get('item') is int:
			content.item = s.item
		elif s is Dictionary and s.get('spell') is String:
			content.spell = s.spell
		if content and s.get('effect') is int:
			content.effect = s.effect
		shortcuts[i] = content


func _save() -> void:
	if not savePath or not _session or not _session.playerName:
		return
	var file := ConfigFile.new()
	if FileAccess.file_exists(savePath):
		file.load(savePath)
	file.set_value(_session.playerName, 'shortcuts', shortcuts)
	var err := file.save(savePath)
	if err:
		push_warning('GladeShortcuts: não consegui salvar %s (%s).' % [savePath, error_string(err)])
