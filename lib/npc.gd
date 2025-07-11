extends Const
class_name Npc

var npcName
var player: PlayerServer
var npc: Npc = self

var flag_data = []
var quest_data = {}

var itens_data = {
	TItem.gold: 50,
	TItem.slimeSoap: 5,
	TItem.crystallizedNectar: 1,
	#TItem.johanneKey: 3,
}

enum Host {
	local,
	remote,
}

@export var host: Host = Host.local
@export var debugVars: bool = true
@export var debugFuncs: bool = true

func debugVar(s): if debugVars: print_rich('[color=#a1ffe0]%s[/color]' % s)
func debugFunc(s): print_rich('[color=#66e5ff]%s[/color]' % s)
func debugFunc2(s): if debugFuncs: print_rich('[color=#a3a3f5]%s[/color]' % s)
func debugText(s): print_rich('[color=#ffeda1]%s[/color]' % s)
func debugDebug(s): print_rich('[color=#ff8ccc]%s[/color]' % s)

func _init() -> void: pass
func _ready() -> void:
	if (not npcName): npcName = name
	if (get_parent() is not Npc):
		onStart()

func isDebug() -> bool:
	debugDebug('isDebug() -> true')
	return true

func printHead():
	print('\n=== %s,%d,%d,0 %s ===\n' % [get_parent().name, position.x, position.y, name])

func getName():
	if (player):
		return player.playerName
	printerr('player não existe neste contexto.')
	return null

func setName(_name: String):
	if (player):
		player.playerName = _name
	printerr('player não existe neste contexto.')

func onStart(): pass
func onTalk(): pass

func talk(_player: PlayerServer):
	var _npc = NpcTestes.new()
	_npc.npc = self
	_npc.player = _player
	_npc.name = 'id#'+_player.name
	_npc.npcName = npcName
	add_child(_npc)
	_npc.onTalk()

func getFlag(flag: TFlag) -> bool:
	debugVar('%s -> %s' % [TFlag.find_key(flag), TFlag.find_key(flag) in flag_data])
	return TFlag.find_key(flag) in flag_data

func setFlag(flag: TFlag):
	if TFlag.find_key(flag) not in flag_data:
		debugVar('set %s: true' % TFlag.find_key(flag))
		flag_data.push_back(TFlag.find_key(flag))

func hasq(quest: TQuest) -> bool:
	var qName = TQuest.find_key(quest)
	var bSet = qName in quest_data
	if bSet: debugVar('%s is set' % qName)
	else: debugVar('%s ... ?' % qName)
	return bSet

func getq(quest: TQuest, def=0):
	var qName = TQuest.find_key(quest)
	if qName in quest_data:
		debugVar('%s -> %s' % [qName, quest_data[qName]])
		return quest_data[qName]
	debugVar('%s -> def %s' % [qName, def])
	return def

func setq(quest: TQuest, value):
	var qName = TQuest.find_key(quest)
	quest_data[qName] = value
	debugVar('set %s: %s' % [qName, value])
	return value

func delq(quest: TQuest):
	var qName = TQuest.find_key(quest)
	if quest_data.erase(qName):
		debugVar('%s deleted' % qName)
	else:
		debugVar('del %s ... ?' % qName)

#func addq(quest: Quest) -> bool: return false

func mesName(_name = ''): debugText('### %s ###' % _name)

func dialog(a,b=null,c=null,d=null,e=null,f=null,g=null,h=null,i=null,j=null,k=null,l=null,m=null,n=null,o=null,p=null,q=null,r=null,s=null,t=null,u=null,v=null,w=null,x=null,y=null,z=null):
	var vars: Dictionary
	for _o in [a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p,q,r,s,t,u,v,w,x,y,z]:
		if _o is Dictionary:
			vars = _o
		if _o is String:
			var _s = _o.format(vars).split(': ', true, 1)
			debugText('\n### %s ###' % _s[0])
			debugText(_s[1])

func mesq(a,b=null,c=null,d=null,e=null,f=null,g=null,h=null,i=null,j=null):
	for o in [a,b,c,d,e,f,g,h,i,j]:
		if o is Dictionary: continue
		elif o != null:
			debugText(o)

# mesColor ?
func mesColor(a,b=null,c=null,d=null,e=null,f=null,g=null,h=null,i=null,j=null):
	for o in [a,b,c,d,e,f,g,h,i,j]:
		if o is int: continue
		elif o != null:
			debugText(o)

func narrator(a,b=null,c=null,d=null,e=null,f=null,g=null,h=null,i=null,j=null):
	debugText('--- Narrador ---')
	for o in [a,b,c,d,e,f,g,h,i,j]:
		if o != null:
			debugText(o)

func npcTalk3(a): debugText(a)
func displayBottom(a): debugText(a)

func mesqErro(quest: TQuest, context: String):
	var qName = TQuest.find_key(quest)
	var qValue = getq(quest)
	mesq(
		tr('ERROR - %s.%s: %s state %s in %s') % [name, get_parent().name, qName, qValue, context],
		tr('Please contact the staff for technical support.'),
	)
	printerr('%s.%s: %s state %s in %s' % [name, get_parent().name, qName, qValue, context])

func getItem(item: Const.TItem) -> ItemRes: return db.ItemData.get(item)

func itemIdKey(item: TItem): return '[%d.%s]' % [item, TItem.find_key(item)]

func itemCount(item: TItem) -> int:
	var idKey = itemIdKey(item)
	var qtd = itens_data.get(item, 0)
	debugVar("%s -> %d" % [idKey, qtd])
	return qtd

func itemAdd(item: TItem, qtd: int) -> bool:
	var idKey = itemIdKey(item)
	if qtd > 0:
		itens_data[item] = itens_data.get(item, 0) + qtd
		debugVar('%s += %d -> %d' % [idKey, qtd, itens_data[item]])
		return true
	printerr("Quantidade a adicionar deve ser positiva. %s += '%d'" % [idKey, qtd])
	return false

func itemDel(item: TItem, qtd: int) -> bool:
	var idKey = itemIdKey(item)
	# Verifica se o item existe no inventário e se a quantidade a remover é positiva
	var hasItem = itens_data.has(item)
	if hasItem and qtd > 0:
		var current_count = itens_data[item]
		if (current_count > qtd):
			itens_data[item] -= qtd
			debugVar("%s -= %d -> %d" % [idKey, qtd, itens_data[item]])
			return true
		elif current_count == qtd:
			itens_data.erase(item)
			debugVar("%s -= %d -> 0" % [idKey, qtd])
			return true
		else:
			printerr('Itens insuficientes para remover. %s -= %d -> %d' % [idKey, qtd, itens_data[item]-qtd])
			return false
	elif not hasItem:
		printerr("%s não encontrado no inventário. -= %d" % [idKey, qtd])
		return false
	elif qtd <= 0:
		printerr("Quantidade a remover deve ser positiva. %s -= '%d'" % [idKey, qtd])
		return false
	else: return false

func itemDelAll(item: TItem):
	var idKey = itemIdKey(item)
	itens_data.erase(item)
	debugVar('%s -> 0' % idKey)

func itemCheck(changes: Dictionary) -> bool:
	for item in changes.keys():
		var idKey = itemIdKey(item)
		var qtd = changes.get(item)
		if qtd < 0 && itens_data.get(item, 0) < abs(qtd):
			debugVar('%s -= %d ... falha' % [idKey, abs(qtd)])
			return false
		elif qtd < 0:
			debugVar('%s -= %d ... ok' % [idKey, abs(qtd)])
	return true

func itemChange(changes: Dictionary) -> bool:
	# primeiro verifica as remoções
	if not itemCheck(changes): return false

	# agora temos "garantias" que irá funcionar
	# não verificado o limite de itens
	for item in changes.keys():
		var qtd = changes.get(item)
		if qtd < 0:
			itemDel(item, abs(qtd))
		elif qtd > 0:
			itemAdd(item, qtd)
	return true

func next():
	debugFunc('[next]\n')
	#await get_tree().create_timer(1).timeout

func close():
	debugFunc('[close]\n')

func bindatcmd(cmd: String, args: String): debugFunc2('bindatcmd (%s, %s)' % [cmd, args])
func warp(map: String, x: int, y: int): debugFunc2('warp (%s,%d,%d)' % [map, x, y])
func savepoint(map: String, x: int, y: int): debugFunc2('savepoint (%s,%d,%d)' % [map, x, y])
func closeclientdialog(): debugFunc2('closeclientdialog ()')

func islegacyaccount() -> bool:
	debugFunc2('islegacyaccount() -> true')
	return true
