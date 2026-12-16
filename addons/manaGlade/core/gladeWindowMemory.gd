class_name GladeWindowMemory
extends Node
## Lembra quais janelas o jogador deixou abertas e o que escolheu nelas (ex.: a
## ordem do inventário), num ConfigFile. Vale para todos
## os personagens, como no ManaVerse. Ver docs/cliente-tmwBr.md, "O cliente".
##   memory.savePath = 'user://windows.cfg'
##   memory.restore()
##   memory.track('skills', skills)

const SECTION := 'open'
const CHOICES := 'choices'
## Quanto espera para salvar, em segundos. O F8, no jogo aberto pelo editor,
## também o encerra: assim, a barra que ele acabou de esconder não é salva.
const SAVE_DELAY := 1.0

## Onde fica salvo ('' = não salva).
var savePath := ''

var _open: Dictionary[String, bool] = {}
var _choices: Dictionary[String, int] = {}
var _timer := Timer.new()
## Há mudança para salvar.
var _dirty := false


func _ready() -> void:
	_timer.one_shot = true
	_timer.timeout.connect(_save)
	add_child(_timer)


func _exit_tree() -> void:
	if _dirty:
		_save()


func restore() -> void:
	_open.clear()
	_choices.clear()
	if not savePath or not FileAccess.file_exists(savePath):
		return
	var file := ConfigFile.new()
	var err := file.load(savePath)
	if err:
		push_warning('GladeWindowMemory: não consegui ler %s (%s).' % [savePath, error_string(err)])
		return
	if file.has_section(SECTION):
		for key in file.get_section_keys(SECTION):
			var saved: Variant = file.get_value(SECTION, key)
			if saved is bool:
				_open[key] = saved
	if file.has_section(CHOICES):
		for key in file.get_section_keys(CHOICES):
			var saved: Variant = file.get_value(CHOICES, key)
			if saved is int:
				_choices[key] = saved


## Deixa a [param window] como da última vez e segue as mudanças dela.
func track(key: String, window: Control) -> void:
	window.visible = isOpen(key, window.visible)
	window.visibility_changed.connect(func() -> void: setOpen(key, window.visible))


## Como a janela ficou, ou o [param default], se ainda não mudou.
func isOpen(key: String, default: bool) -> bool:
	return _open.get(key, default)


func setOpen(key: String, on: bool) -> void:
	if _open.get(key) == on:
		return
	_open[key] = on
	_saveLater()


## A escolha salva da janela (um enum), ou o [param default].
func choiceOf(key: String, default := 0) -> int:
	return _choices.get(key, default)


func setChoice(key: String, value: int) -> void:
	if _choices.get(key) == value:
		return
	_choices[key] = value
	_saveLater()


func _saveLater() -> void:
	_dirty = true
	_timer.start(SAVE_DELAY)


func _save() -> void:
	_dirty = false
	if not savePath:
		return
	var file := ConfigFile.new()
	for key in _open:
		file.set_value(SECTION, key, _open[key])
	for key in _choices:
		file.set_value(CHOICES, key, _choices[key])
	var err := file.save(savePath)
	if err:
		push_warning('GladeWindowMemory: não consegui salvar %s (%s).' % [savePath, error_string(err)])
