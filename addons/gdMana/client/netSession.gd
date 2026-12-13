class_name NetSession extends PlayerSession

## A sessão do jogador com o servidor do gdMana pela rede: o estado chega pelo
## NetState, a conversa, pelo NetDialog, e os pedidos vão pelo NetState. Crie
## depois do NetSystem.accepted.
##   session = NetSession.new($state, $dialog)
##   client.enter(session)
##
## Ainda não vão pela rede: o mapa (o `world` do enter não recebe nada), o chat e
## a invencibilidade (isInvincible é sempre falso).

const _To := NetState.ToServer

var _state: NetState
var _netDialog: NetDialog
var _dialog: NetDialogClient

func _init(state: NetState, dialog: NetDialog) -> void:
	_state = state
	_netDialog = dialog

func enter(_world: WorldChannel, dialog: DialogChannel, lang: String) -> void:
	_dialog = NetDialogClient.new(_netDialog, dialog)
	_state.session = self
	_ask(_To.ENTER, lang)

func isTalking() -> bool: return _dialog != null and _dialog.isTalking

func _ask(type: NetState.ToServer, ...fields: Array) -> void:
	_state.post.callv([1, type] + fields)

func moveTo(cell: Vector2i) -> void: _ask(_To.MOVE, cell)
func talk(npcId: String) -> void: _ask(_To.TALK, npcId)
func attack(mobId: int) -> void: _ask(_To.ATTACK, mobId)
func stopAttack() -> void: _ask(_To.STOP_ATTACK)
func sit() -> void: _ask(_To.SIT)
func stand() -> void: _ask(_To.STAND)
func takeItem(floorId: int) -> void: _ask(_To.TAKE_ITEM, floorId)
func dropItem(item: int, amount: int) -> void: _ask(_To.DROP_ITEM, item, amount)
func equip(item: int) -> void: _ask(_To.EQUIP, item)
func unequip(item: int) -> void: _ask(_To.UNEQUIP, item)
func useItem(item: int) -> void: _ask(_To.USE_ITEM, item)
func castSpell(word: String, targetName := '', mobId := 0) -> void: _ask(_To.CAST_SPELL, word, targetName, mobId)
func statusUp(stat: Stat) -> void: _ask(_To.STATUS_UP, stat)
func respawn() -> void: _ask(_To.RESPAWN)
func buyItems(amounts: Dictionary[int, int]) -> void: _ask(_To.BUY, amounts.duplicate())
func sellItems(amounts: Dictionary[int, int]) -> void: _ask(_To.SELL, amounts.duplicate())
func closeShop() -> void: _ask(_To.CLOSE_SHOP)

func chat(_channel: String, _text: String) -> void:
	ManaLog.warning('NetSession: o chat ainda não vai pela rede.')
