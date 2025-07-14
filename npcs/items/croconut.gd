extends NpcRes
class_name ITEM_Croconut

# Evol scripts.
# Authors:
#    4144
#    Reid
# Description:
#    Allows to cut a Croconut in multiple parts.
# Descrição:
#    Permite cortar um Croco em várias partes.
#
# Possible choices for L_Weapon:
#    rif(countitem(35xx), l(getitemname(xx))), L_Weak,
#    rif(countitem(35yy), l(getitemname(yy))), L_Good,

func _onUse():
	#setDialogVar('croconut', db.getItemTag(Item.croconut))
	setDialogVar('croconut', db.getItem(Item.croconut).name)
	dialog(tr("[Narrator]: Do you want to cut this {croconut}?"))
	var resp1 = await response([
		op(tr('Yes.'), _weapon),
		tr('No.')
	])
	print('resp1: ', resp1)

func _weapon():
	dialog(tr("[Narrator]: Which of your weapons do you want to use in order to cut this {croconut}?"))
	var resp2 = await response([
		opif(hasItem('knife'), tr('Knife'), _weak),
		opif(hasItem('piouSlayer'), tr('Piou Slayer'), _weak),
		opif(hasItem('trainingGladius'), tr('Training Gladius'), _good),
		opif(hasItem('woodenSword'), tr('Wooden Sword'), _weak),
		opif(hasItem('artisBacksword'), tr('Artis Backsword'), _good),
		op(tr('Bare Hands'), _hands)
	])
	print('resp2: ', resp2)
	return true

func _hands():
	randomize()
	var r = randi_range(0, 5)
	if r == 0: # 0: lost
		dialog(tr("[Narrator]: You hit too hard with your fist, you destroyed your {croconut}."))
		confirm_useItem()
	elif r <= 2: # 1,2: fail
		dialog(tr("[Narrator]: Your hands are too weak, you did not succeed in opening this {croconut}."))
	else: # 3,4,5
		_weak()
	return '_hands'

func _weak():
	dialog(tr("[Narrator]: You opened the {croconut} in two parts, but you crushed one of them."))
	confirm_useItem()
	addItem(Item.halfCroconut, 1)
	return true
#
func _good():
	dialog(tr("[Narrator]: You perfectly cut your {croconut} into two edible parts."))
	confirm_useItem()
	addItem(Item.halfCroconut, 2)

##fixme: resolver isto depois
func addItem(_item: Item, _qtd): pass
func confirm_useItem(): pass
func hasItem(_string) -> bool: return true
