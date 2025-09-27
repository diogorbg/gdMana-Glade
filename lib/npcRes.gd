@abstract class_name NpcRes extends Const

var map: Map
var npcMap: NpcRes = self
var player: PlayerServer
var npcs: Dictionary[String, NpcRes]
var dialogVars: Dictionary

@export var name: String
@export_multiline var desc: String

func _onInit(): print('%s._onInit()' % name)
func _onStart(): print('%s._onStart()' % name)
func _onTalk(): print('%s._onTalk()' % name)

func debugFunc(s): print_rich('[color=#a3a3f5]%s[/color]' % s)
func debugDebug(s): print_rich('[color=#ff8ccc]%s[/color]' % s)
func debugCmd(s): print_rich('[color=#66e5ff]%s[/color]' % s)
func debugText(s): print_rich('[color=#ffeda1]%s[/color]' % s)

func getNpc(key: String) -> NpcRes:
	if key in npcs:
		return npcs.get(key)
	var _npc = self.duplicate()
	npcs.get_or_add(key, _npc)
	_npc.map = map
	_npc.npcMap = self
	return _npc

func listNpcs():
	for key in npcs.keys():
		print("| '%s' '%s'" % [key, npcs[key].name])

func setDialogVar(key: String, value):
	dialogVars.set(key, value)

func setDialogVars(vars: Dictionary):
	for key in vars.keys():
		dialogVars.set(key, vars[key])

func _newResource(_player: PlayerServer):
	var _npc = getNpc(_player.name)
	if not _npc.player:
		_npc.player = _player
		_npc.setDialogVar('player', _player.playerName)
		_npc._onStart()
	return _npc

func talk(_player: PlayerServer): _newResource(_player)._onTalk()
func use(_player: PlayerServer): _newResource(_player)._onUse()

const NEXT = '[next]'

func dialog(..._dialogs): dialogArray(_dialogs)

func dialogArray(_dialogs: Array):
	var _name = null
	for _o in _dialogs:
		if _o == NEXT: next()
		elif _o is String:
			var _s = _o.format(dialogVars).split(': ', true, 1)
			if _s.size() < 2:
				debugText(_s[0])
				continue
			if _s[0] != _name:
				_name = _s[0]
				debugText('### %s ###' % _name)
			debugText(_s[1])

func op(_op: String, _keyOrDialog = null, _dialogs: Array = []) -> Dictionary:
	if (_keyOrDialog is Array):
		_dialogs = _keyOrDialog
		_keyOrDialog = null
	if (_dialogs is Array):
		return {'key': _keyOrDialog, 'option': _op, 'dialogs': _dialogs}
	return {'key': _keyOrDialog, 'option': _op, 'dialogs': [_dialogs] }

func opif(active: bool, _op: String, _keyOrDialog = null, _dialogs: Array = []) -> Dictionary:
	if (not active):
		return {'active': false}
	if (_keyOrDialog is Array):
		_dialogs = _keyOrDialog
		_keyOrDialog = null
	if (_dialogs is Array):
		return {'key': _keyOrDialog, 'option': _op, 'dialogs': _dialogs}
	return {'key': _keyOrDialog, 'option': _op, 'dialogs': [_dialogs] }

func response(...ops): responseArray(ops)

func responseArray(ops: Array):
	var _resp = 0
	for _op in ops:
		if (_op is String):
			prints('-', _op.format(dialogVars))
			continue
		if (_op.get('active', true) == false):
			continue
		prints('-', _op.option.format(dialogVars))
		dialogArray(_op.dialogs)
		if (_op.key is Callable):
			print('%s() ...' % _op.key)
			_resp = await _op.key.call()
	await map.createTimer(0.1).timeout # simulando com await.timeout
	return _resp

func hasq(quest: Quest) -> bool: return player.hasq(quest)
func getq(quest: Quest, def=0): return player.getq(quest, def)
func setq(quest: Quest, value): return player.setq(quest, value)
func delq(quest: Quest): player.delq(quest)

func mesqErro(quest: Quest, context: String):
	var qName = Quest.find_key(quest)
	var qValue = getq(quest)
	dialog(
		## fixme bugado aki
		tr("ERROR - %s.'%s': %s state %s in %s") % [map.name, name, qName, qValue, context],
		tr('Please contact the staff for technical support.'),
	)
	printerr("%s.'%s': %s state %s in %s" % [map.name, name, qName, qValue, context])

func next():
	debugCmd('[next]\n')
	#await get_tree().create_timer(1).timeout

func close():
	debugCmd('[close]\n')
