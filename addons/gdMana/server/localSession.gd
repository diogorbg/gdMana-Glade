class_name LocalSession extends PlayerSession

## A sessão do jogador com o servidor no mesmo processo (o "tudo junto"): liga o
## PlayerSession a um PlayerServer.
##   session = LocalSession.new($Servidor/mapa/p1)
##
## O jogador não guarda a sessão (as conexões dos sinais não seguram): quem a
## segura é o cliente.

var player: PlayerServer

func _init(playerServer: PlayerServer) -> void:
	player = playerServer

func isTalking() -> bool: return player.currentNpc != null

func enter(world: WorldChannel, dialog: DialogChannel, lang: String) -> void:
	player.channel = dialog
	player.lang = lang
	playerName = player.playerName
	female = player.isFemale()
	stats = player.statList()
	items = player.items.duplicate()
	player.refreshItemFields() # os do save
	itemFields = player.itemFields.duplicate(true)
	money = Shop.money()
	equipment = player.equipment.duplicate()
	skills = player.skills.duplicate()
	spells = player.spellList()
	vars = player.clientVars()
	effects = player.effects.duplicate()
	for effect in effects:
		effectEnds[effect] = Time.get_ticks_msec() + player.effectTimeLeft(effect)
	transformMob = player.transformMob
	sitting = player.sitting
	invincibleEnds = player.invincibleUntil # o mesmo relógio
	chatChannels = Registry.chatChannels.duplicate()
	castEnd = player.castUntil # o mesmo relógio
	castDelay = castTimeLeft()
	player.spellCast.connect(setSpellCast)
	player.spellFailed.connect(spellFailed.emit)
	player.skillChanged.connect(_onSkillChanged)
	player.spellsChanged.connect(setSpells)
	player.statusChanged.connect(setStat)
	player.varChanged.connect(_onVarChanged)
	player.effectStarted.connect(setEffect)
	player.effectEnded.connect(_onEffectEnded)
	player.itemChanged.connect(_onItemChanged)
	player.itemFieldsChanged.connect(setItemFields)
	player.equipChanged.connect(setEquip)
	player.transformChanged.connect(setTransform)
	player.invincibleChanged.connect(setInvincible)
	player.died.connect(died.emit)
	player.respawned.connect(respawned.emit)
	player.leveledUp.connect(leveledUp.emit)
	player.expGained.connect(expGained.emit)
	player.sitChanged.connect(setSitting)
	player.pickedUp.connect(pickedUp.emit)
	player.pickupFailed.connect(pickupFailed.emit)
	player.messaged.connect(messaged.emit)
	player.shopOpened.connect(_onShopOpened)
	player.shopClosed.connect(clearShop)
	player.shopDone.connect(shopDone.emit)
	player.chatted.connect(chatReceived.emit)
	player.chatFailed.connect(chatFailed.emit)
	entered.emit()
	player.world = world # manda o mapa atual

func _onItemChanged(item: int, _before: int, after: int) -> void: setItem(item, after)
func _onSkillChanged(skill: int, _before: int, after: int) -> void: setSkill(skill, after)
func _onEffectEnded(effect: int) -> void: setEffect(effect, 0, 0)

func _onShopOpened(shop: Shop) -> void:
	setShop(shop.npcId, shop.npcName, shop.coin, shop.prices.duplicate(), shop.sellList(player))

func _onVarChanged(varName: String, value: Variant) -> void:
	var def := Registry.varDef(varName)
	if def and def.scope != Registry.VarScope.SERVER: setVar(varName, value)

func moveTo(cell: Vector2i) -> void: player.moveTo(cell)
func reportMotion(point: Vector2, velocity: Vector2, angle: int) -> void: player.setMotion(point, velocity, angle)
func attack(mobId: int) -> void: player.attack(mobId)
func stopAttack() -> void: player.stopAttack()
func sit() -> void: player.sit()
func stand() -> void: player.stand()
func takeItem(floorId: int) -> void: player.takeItem(floorId)
func respawn() -> void: player.respawn()
func castSpell(word: String, targetName := '', mobId := 0) -> void: player.castSpell(word, targetName, mobId)
func buyItems(amounts: Dictionary[int, int]) -> void: player.buyItems(amounts)
func sellItems(amounts: Dictionary[int, int]) -> void: player.sellItems(amounts)
func closeShop() -> void: player.closeShop()
func chat(channel: String, text: String) -> void: player.chat(channel, text)

func statusUp(stat: Stat) -> void:
	if stat in PARAMS: player.statusUp((stat - Stat.STR) as PlayerServer.Param)

# O cliente pode pedir qualquer item e qualquer NPC: o que não serve é ignorado
# aqui, porque no PlayerServer ele é erro do script.

@warning_ignore("missing_await") # o fim da conversa vem pelo DialogChannel
func talk(npcId: String) -> void:
	var map := player.get_parent() as Map
	if map and map.getNpc(npcId): player.talkNpc(npcId)

func dropItem(item: int, amount: int) -> void:
	if item in player.items: player.dropItem(item, amount)

func unequip(item: int) -> void:
	if player.isEquipped(item): player.unequip(item)

func equip(item: int) -> void:
	var res := Registry.getItem(item)
	if res and res.loc: player.equip(item)

@warning_ignore("missing_await")
func useItem(item: int) -> void:
	if ItemUse.canUse(item): player.useItem(item)
