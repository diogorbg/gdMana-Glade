class_name ITEM_Croconut extends ScriptRes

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
	setDialogVar('croconut', getItemName(Item.croconut))
	narrator(tr("Do you want to cut this {croconut}?"))
	var resp1 = await response(
		op(tr('Yes.'), _weapon),
		tr('No.')
	)
	print('resp1: ', resp1)

func _weapon():
	narrator(tr("Which of your weapons do you want to use in order to cut this {croconut}?"))
	var resp2 = await response(
		opif(countItem(Item.knife) > 0, getItemName(Item.knife), _weak),
		#opif(countItem(Item.piouSlayer) > 0, getItemName(Item.piouSlayer), _weak),
		opif(countItem(Item.trainingGladius) > 0, getItemName(Item.trainingGladius), _good),
		#opif(countItem(Item.woodenSword) > 0, getItemName(Item.woodenSword), _weak),
		#opif(countItem(Item.artisBacksword) > 0, getItemName(Item.artisBacksword), _good),
		op(tr('Bare Hands'), _hands)
	)
	print('resp2: ', resp2)
	return true

# O Croconut só é gasto quando é aberto ou destruído (no eAthena ele é gasto
# ao usar e devolvido com getitem quando o jogador desiste ou falha).

func _hands():
	randomize()
	var r = randi_range(0, 4) # rand(5) do eAthena
	if r == 0: # 0: lost
		narrator(tr("You hit too hard with your fist, you destroyed your {croconut}."))
		delItem(Item.croconut)
	elif r <= 2: # 1,2: fail
		narrator(tr("Your hands are too weak, you did not succeed in opening this {croconut}."))
	else: # 3,4
		await _weak()
	return '_hands'

func _weak():
	narrator(tr("You opened the {croconut} in two parts, but you crushed one of them."))
	changeItems({Item.croconut: -1, Item.halfCroconut: 1})
	return true

func _good():
	narrator(tr("You perfectly cut your {croconut} into two edible parts."))
	changeItems({Item.croconut: -1, Item.halfCroconut: 2})