class_name ITEM_Croconut extends NpcBase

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
	#setTextVars({'croconut': db.getItemTag(Item.croconut)})
	setTextVars({'croconut': getItemName(Item.croconut)})
	if not checkItems({Item.croconut: 1}, {Item.halfCroconut: 2}):
		# Você não tem espaço para as partes deste {croconut}.
		narrator(l("You don't have room for the parts of this {croconut}."))
		return
	narrator(l("Do you want to cut this {croconut}?"))
	if await askYesNo(): await _weapon()

func _weapon():
	narrator(l("Which of your weapons do you want to use in order to cut this {croconut}?"))
	var resp2 := await menu([
		opIf(hasItem(Item.knife), getItemName(Item.knife), _weak),
		opIf(hasItem(Item.piouSlayer), getItemName(Item.piouSlayer), _weak),
		opIf(hasItem(Item.trainingGladius), getItemName(Item.trainingGladius), _good),
		opIf(hasItem(Item.woodenSword), getItemName(Item.woodenSword), _weak),
		opIf(hasItem(Item.artisBacksword), getItemName(Item.artisBacksword), _good),
		op(l('Bare Hands'), _hands)
	])
	print('resp2: ', resp2)

# O Croconut só é gasto quando é aberto ou destruído (no eAthena ele é gasto
# ao usar e devolvido com getitem quando o jogador desiste ou falha).

func _hands():
	match rand(5):
		0: # lost
			narrator(l("You hit too hard with your fist, you destroyed your {croconut}."))
			delItem(Item.croconut)
		1, 2: # fail
			narrator(l("Your hands are too weak, you did not succeed in opening this {croconut}."))
		_: # 3, 4
			_weak()

func _weak():
	narrator(l("You opened the {croconut} in two parts, but you crushed one of them."))
	changeItems({Item.croconut: 1}, {Item.halfCroconut: 1})

func _good():
	narrator(l("You perfectly cut your {croconut} into two edible parts."))
	changeItems({Item.croconut: 1}, {Item.halfCroconut: 2})
