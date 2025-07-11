extends Resource
class_name  NpcRes

var map: Map
var npcMap: NpcRes = self
var player: PlayerServer
var npcs: Dictionary[String, NpcRes]

@export var name: String
@export_multiline var desc: String

func _onInit(): print('%s._onInit()' % name)
func _onStart(): print('%s._onStart()' % name)
func _onTalk(): print('%s._onTalk()' % name)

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

func talk(_player: PlayerServer):
	var _npc = getNpc(_player.name)
	if not _npc.player:
		_npc.player = _player
		_npc._onStart()
	_npc._onTalk()

func dialog(a,b=null,c=null,d=null,e=null,f=null,g=null,h=null,i=null,j=null,k=null,l=null,m=null,n=null,o=null,p=null,q=null,r=null,s=null,t=null,u=null,v=null,w=null,x=null,y=null,z=null):
	var _name = null
	var vars: Dictionary
	for _o in [a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,r,s,t,u,v,w,x,y,z]:
		if _o is Dictionary:
			vars = _o
		if _o is String:
			var _s = _o.format(vars).split(': ', true, 1)
			if _s[0] != _name:
				_name = _s[0]
				debugText('### %s ###' % _name)
			debugText(_s[1])

func op(_op: String, _dialog=null, _key=null) -> Dictionary:
	if (_dialog is Array):
		return {'key': _key, 'option': _op, 'dialogs': _dialog}
	return {'key': _key, 'option': _op, 'dialogs': [_dialog] }

func opif(active: bool, _op: String, _dialog=null, _key=null) -> Dictionary:
	if (not active):
		return {'active': false}
	if (_dialog is Array):
		return {'key': _key, 'option': _op, 'dialogs': _dialog}
	return {'key': _key, 'option': _op, 'dialogs': [_dialog] }

func response(ops: Array):
	for _op in ops:
		if (_op.get('active', true) == false):
			continue
		prints('-', _op.option)
		for d in _op.dialogs:
			dialog(d)
		if (_op.key is Callable):
			print('%s.call()' % _op.key)
			_op.key.call()
	return null

func next():
	debugCmd('[next]\n')
	#await get_tree().create_timer(1).timeout

func close():
	debugCmd('[close]\n')
