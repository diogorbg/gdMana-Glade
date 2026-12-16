class_name GladePlayerMemory
extends Node
## Os jogadores que este não quer ouvir: os ignorados, salvos por personagem, e
## os calados, só até sair do jogo. É só deste cliente: o servidor não sabe, e
## o outro não é avisado. Ver docs/cliente-tmwBr.md, "Os jogadores ignorados".
##   memory.savePath = 'user://ignored.cfg'
##   memory.setup(session)     # uma vez, antes do session.enter(...)
##   memory.isSilenced('Ana')

## Mudou o que vale para o [param playerName].
signal changed(playerName: String)

## A seção do savePath: os ignorados de cada personagem.
const IGNORED := 'ignored'

## Onde os ignorados ficam salvos ('' = não salvos).
var savePath := ''

var _session: PlayerSession
var _ignored: Array[String] = []
var _muted: Array[String] = []


func setup(session: PlayerSession) -> void:
	_session = session
	session.entered.connect(_load)


func isIgnored(playerName: String) -> bool:
	return playerName in _ignored


func isMuted(playerName: String) -> bool:
	return playerName in _muted


## Se as falas dele não aparecem.
func isSilenced(playerName: String) -> bool:
	return isIgnored(playerName) or isMuted(playerName)


## Ignora o jogador, e salva. Deixar de ignorar também o tira dos calados.
func setIgnored(playerName: String, on: bool) -> void:
	if on == isIgnored(playerName):
		return
	_muted.erase(playerName)
	if on:
		_ignored.append(playerName)
	else:
		_ignored.erase(playerName)
	_save()
	changed.emit(playerName)


func setMuted(playerName: String, on: bool) -> void:
	if on == isMuted(playerName):
		return
	if on:
		_muted.append(playerName)
	else:
		_muted.erase(playerName)
	changed.emit(playerName)


func _load() -> void:
	_ignored.clear()
	_muted.clear()
	if not savePath or not FileAccess.file_exists(savePath):
		return
	var file := ConfigFile.new()
	var err := file.load(savePath)
	if err:
		push_warning('GladePlayerMemory: não consegui ler %s (%s).' % [savePath, error_string(err)])
		return
	var ignored: Variant = file.get_value(IGNORED, _session.playerName, [])
	if ignored is Array:
		for playerName: Variant in ignored:
			if playerName is String:
				_ignored.append(playerName)


func _save() -> void:
	if not savePath or not _session or not _session.playerName:
		return
	var file := ConfigFile.new()
	# os ignorados dos outros personagens continuam
	if FileAccess.file_exists(savePath):
		file.load(savePath)
	file.set_value(IGNORED, _session.playerName, _ignored)
	var err := file.save(savePath)
	if err:
		push_warning('GladePlayerMemory: não consegui salvar %s (%s).' % [savePath, error_string(err)])
