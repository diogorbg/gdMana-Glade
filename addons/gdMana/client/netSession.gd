class_name NetSession extends PlayerSession

## A sessão do jogador com o servidor do gdMana pela rede: o estado chega pelo
## NetState, a conversa, pelo NetDialog, o mapa, pelo NetWorld, e os pedidos vão
## pelo NetState. Crie depois do NetSystem.accepted.
##   session = NetSession.new($state, $dialog, $world)
##   client.enter(session)
##
## Ainda não vão pela rede: o chat e a invencibilidade (isInvincible é sempre
## falso).

const _To := NetState.ToServer

var _state: NetState
var _netDialog: NetDialog
var _netWorld: NetWorld
var _dialog: NetDialogClient
## O último tile mandado neste mapa: o TmwControl repete o moveTo a cada quadro.
var _sentCell := MapGrid.NO_CELL

func _init(state: NetState, dialog: NetDialog, netWorld: NetWorld) -> void:
	_state = state
	_netDialog = dialog
	_netWorld = netWorld
	_netWorld.mapReceived.connect(_onMapReceived)

func enter(world: WorldChannel, dialog: DialogChannel, lang: String) -> void:
	_dialog = NetDialogClient.new(_netDialog, dialog)
	_state.session = self
	# o mapa só depois do estado, como na LocalSession
	_netWorld.world = null
	entered.connect(_netWorld.set.bind(&"world", world), CONNECT_ONE_SHOT)
	_ask(_To.ENTER, lang)

func isTalking() -> bool: return _dialog != null and _dialog.isTalking

func _ask(type: NetState.ToServer, ...fields: Array) -> void:
	_state.post.callv([1, type] + fields)

func _onMapReceived() -> void:
	_sentCell = MapGrid.NO_CELL
	_ask(_To.ARRIVED)

func moveTo(cell: Vector2i) -> void:
	if cell == _sentCell: return
	_sentCell = cell
	_ask(_To.MOVE, cell)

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
