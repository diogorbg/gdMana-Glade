@abstract
class_name PlayerSession extends RefCounted

## O jogador deste cliente, como o cliente o vê: guarda o que o servidor mandou,
## avisa pelos sinais e leva os pedidos. O cliente só conhece isto, e nunca o
## PlayerServer. Quem implementa sabe onde está o servidor: o LocalSession (no
## mesmo processo) e, no futuro, a rede do gdMana e a do TMW. O mapa vem pelo
## WorldChannel, e a conversa, pelo DialogChannel, os dois dados no enter().
##   session.entered.connect(_onEntered)
##   session.enter(world, UiChannel.new(box), TranslationServer.get_locale())
##
## Os pedidos não devolvem nada, porque a resposta pode demorar: ela vem pelos
## sinais (ou não vem, se o servidor ignorou). Ver docs/gdmana.md, "A sessão do
## jogador".

## O jogador entrou no jogo: o estado dele já está todo aqui. O mapa vem depois.
signal entered
## Um valor do status mudou (o clif_updatestatus do eAthena).
signal statusChanged(type: Stat, value: int)
## O inventário mudou: agora há [param amount] do [param item] (0 = acabou).
signal itemChanged(item: int, amount: int)
## [param pos] são as posições do item (a soma dos bits de ItemRes.Loc).
signal equipChanged(item: int, pos: int, equipped: bool)
signal died
signal respawned
signal leveledUp(level: int)
## O item veio do chão.
signal pickedUp(item: int, amount: int)
## O item do chão não veio: [param reason] diz por quê.
signal pickupFailed(floorId: int, reason: PickupFail)
## Um aviso do servidor (o message do eAthena).
signal messaged(text: String)
## Uma variável do jogador mudou (as que não são só do servidor, Registry.VarScope).
signal varChanged(varName: String, value: Variant)
## Uma parte da aparência mudou (o clif_changelook do eAthena). Sai do
## varChanged da variável dela (LOOK_VARS).
signal lookChanged(type: Look, value: int)
## O efeito começou (ou recomeçou) e dura [param msLeft] ms.
signal effectStarted(effect: int, value: int, msLeft: int)
signal effectEnded(effect: int)
## O jogador tomou a forma do monstro [param mobClass] (0 = voltou à dele).
signal transformChanged(mobClass: int)

## Os valores do status que o servidor manda (os SP_* do eAthena). Os atributos
## são os valores base, e os *_COST, os pontos que o próximo +1 em cada um custa
## (os SP_USTR..., 0 = no máximo), na mesma ordem.
enum Stat { HP, MAX_HP, SP, MAX_SP, BASE_LEVEL, BASE_EXP, NEXT_BASE_EXP, STATUS_POINT,
	STR, AGI, VIT, INT, DEX, LUK, ATTACK_RANGE,
	STR_COST, AGI_COST, VIT_COST, INT_COST, DEX_COST, LUK_COST }

## Os atributos que o statusUp sobe.
const PARAMS: Array[Stat] = [Stat.STR, Stat.AGI, Stat.VIT, Stat.INT, Stat.DEX, Stat.LUK]

## Por que o item não entrou no inventário (o PickupFail do tmwa, com os mesmos
## números).
enum PickupFail { OKAY = 0, TOO_HEAVY = 2, INV_FULL = 4, STACK_FULL = 5, DROP_STEAL = 6 }

## As partes da aparência, com os números dos LOOK_* do eAthena. No TMW, o
## estilo N do cabelo é o item -N do items.xml, e a cor, a do id N no hair.xml.
enum Look { HAIR = 1, HAIR_COLOR = 6 }
## A variável do jogador de cada parte da aparência (Registry.playerVars).
const LOOK_VARS: Dictionary[int, String] = {Look.HAIR: 'hairStyle', Look.HAIR_COLOR: 'hairColor'}
## Os nomes das variáveis da profissão (o JobExp e o JobLevel do eAthena), que
## o servidor do TMW manda. No gdMana, a profissão é regra do jogo: ele as
## declara (Registry.declareVar) e as soma no Mob.setupReward.
const JOB_EXP_VAR := 'jobExp'
const JOB_LEVEL_VAR := 'jobLevel'

## O nome do jogador, que o identifica nos golpes do WorldChannel.
var playerName := ''
var female := false
## O status, por Stat (ver getStat).
var stats: Dictionary[int, int] = {}
## O inventário: a quantidade de cada item, pelo id (só > 0).
var items: Dictionary[int, int] = {}
## O item de cada posição, por um bit de ItemRes.Loc (a arma de duas mãos
## aparece nas duas).
var equipment: Dictionary[int, int] = {}
## As variáveis do jogador, pelo nome (a aparência entre elas, ver getLook).
var vars: Dictionary[String, Variant] = {}
## Os efeitos ativos: o valor de cada um, pelo id do enum de efeitos do jogo, e
## até quando duram (Time.get_ticks_msec() deste cliente).
var effects: Dictionary[int, int] = {}
var effectEnds: Dictionary[int, int] = {}
## A classe do monstro cuja forma o jogador tem (0 = a dele).
var transformMob := 0

## O valor do status (0 = o servidor ainda não mandou).
func getStat(type: Stat) -> int: return stats.get(type, 0)
## A variável do jogador (null = o servidor não mandou).
func getVar(varName: String) -> Variant: return vars.get(varName)
## A parte da aparência (0 = o servidor ainda não mandou).
func getLook(type: Look) -> int: return vars.get(LOOK_VARS.get(type, ''), 0)
func hasEffect(effect: int) -> bool: return effect in effects
## Os ms que faltam do efeito (0 = não está ativo).
func effectTimeLeft(effect: int) -> int:
	return maxi(effectEnds[effect] - Time.get_ticks_msec(), 0) if effect in effectEnds else 0
func isDead() -> bool: return getStat(Stat.HP) <= 0
func isEquipped(item: int) -> bool: return item in equipment.values()
## Os pontos que o próximo +1 no atributo [param stat] (um dos PARAMS) custa
## (0 = no máximo, ou o servidor não mandou).
func statusUpCost(stat: Stat) -> int: return getStat(costOf(stat))
## Se dá para subir o atributo agora (o servidor ainda pode recusar).
func canStatusUp(stat: Stat) -> bool:
	var cost := statusUpCost(stat)
	return cost > 0 and cost <= getStat(Stat.STATUS_POINT)
## O Stat do custo do atributo [param stat] (Stat.STR → Stat.STR_COST).
static func costOf(stat: Stat) -> Stat: return (Stat.STR_COST + stat - Stat.STR) as Stat
## Se os monstros ignoram o jogador agora. Acaba pelo relógio, sem sinal. O
## servidor do TMW não conta isso ao cliente.
func isInvincible() -> bool: return false
## Se há uma conversa em andamento (mesmo com a caixa fechada).
@abstract func isTalking() -> bool

# --- Os pedidos ao servidor -------------------------------------------------

## Entra no jogo: manda o estado (entered) e o mapa (world). Uma vez por sessão.
## [param lang] é o idioma das falas (ex.: 'pt_BR').
@abstract func enter(world: WorldChannel, dialog: DialogChannel, lang: String) -> void
## O jogador chegou andando ao tile [param cell].
@abstract func moveTo(cell: Vector2i) -> void
@abstract func talk(npcId: String) -> void
## Golpeia o monstro até o stopAttack, ou até ele sair do alcance.
@abstract func attack(mobId: int) -> void
@abstract func stopAttack() -> void
## Pega o item do chão (pickedUp ou pickupFailed).
@abstract func takeItem(floorId: int) -> void
@abstract func dropItem(item: int, amount: int) -> void
@abstract func equip(item: int) -> void
@abstract func unequip(item: int) -> void
@abstract func useItem(item: int) -> void
## A magia pela palavra ('#lum'), no jogador [param targetName] ('' = ele mesmo).
@abstract func castSpell(word: String, targetName: String) -> void
## Sobe 1 no atributo [param stat] (um dos PARAMS), pagando os pontos: a
## resposta são os statusChanged do atributo, do custo e dos pontos.
@abstract func statusUp(stat: Stat) -> void
## O morto volta no ponto de retorno (respawned).
@abstract func respawn() -> void

# --- Para a implementação: o que o servidor mandou --------------------------

func setStat(type: Stat, value: int) -> void:
	stats[type] = value
	statusChanged.emit(type, value)

func setItem(item: int, amount: int) -> void:
	if amount > 0: items[item] = amount
	else: items.erase(item)
	itemChanged.emit(item, amount)

func setEquip(item: int, pos: int, equipped: bool) -> void:
	for bit: int in ItemRes.Loc.values():
		if not pos & bit: continue
		if equipped: equipment[bit] = item
		elif equipment.get(bit, 0) == item: equipment.erase(bit)
	equipChanged.emit(item, pos, equipped)

func setVar(varName: String, value: Variant) -> void:
	vars[varName] = value
	varChanged.emit(varName, value)
	var type: Variant = LOOK_VARS.find_key(varName)
	if type != null: lookChanged.emit(type, value)

## O efeito começou com [param value] e dura [param msLeft] ms (0 = acabou).
func setEffect(effect: int, value: int, msLeft: int) -> void:
	if msLeft > 0:
		effects[effect] = value
		effectEnds[effect] = Time.get_ticks_msec() + msLeft
		effectStarted.emit(effect, value, msLeft)
	elif effects.erase(effect):
		effectEnds.erase(effect)
		effectEnded.emit(effect)

func setTransform(mobClass: int) -> void:
	transformMob = mobClass
	transformChanged.emit(mobClass)
