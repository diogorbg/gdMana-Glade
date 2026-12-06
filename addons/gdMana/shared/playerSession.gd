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

## Os valores do status que o servidor manda (os SP_* do eAthena). Os atributos
## são os valores base, e os *_COST, os pontos que o próximo +1 em cada um custa
## (os SP_USTR..., 0 = no máximo), na mesma ordem.
enum Stat { HP, MAX_HP, SP, MAX_SP, BASE_LEVEL, BASE_EXP, NEXT_BASE_EXP, JOB_EXP, STATUS_POINT,
	STR, AGI, VIT, INT, DEX, LUK, ATTACK_RANGE,
	STR_COST, AGI_COST, VIT_COST, INT_COST, DEX_COST, LUK_COST }

## Os atributos que o statusUp sobe.
const PARAMS: Array[Stat] = [Stat.STR, Stat.AGI, Stat.VIT, Stat.INT, Stat.DEX, Stat.LUK]

## Por que o item não entrou no inventário (o PickupFail do tmwa, com os mesmos
## números).
enum PickupFail { OKAY = 0, TOO_HEAVY = 2, INV_FULL = 4, STACK_FULL = 5, DROP_STEAL = 6 }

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

## O valor do status (0 = o servidor ainda não mandou).
func getStat(type: Stat) -> int: return stats.get(type, 0)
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
