@abstract
class_name PlayerSession extends RefCounted

## O jogador deste cliente, como o cliente o vê: guarda o que o servidor mandou,
## avisa pelos sinais e leva os pedidos. O cliente só conhece isto, e nunca o
## PlayerServer. Quem implementa sabe onde está o servidor: a LocalSession (no
## mesmo processo), a NetSession (pela rede) e, no futuro, a do TMW. O mapa vem pelo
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
## Os números do item que mudam com o jogador mudaram ({} = não tem mais; ver
## itemFields).
signal itemFieldsChanged(item: int, fields: Dictionary)
## [param pos] são as posições do item (a soma dos bits de ItemRes.Loc).
signal equipChanged(item: int, pos: int, equipped: bool)
signal died
signal respawned
signal leveledUp(level: int)
## O jogador ganhou [param amount] de exp do nível.
signal expGained(amount: int)
## O jogador sentou ou levantou (sitting).
signal sitChanged(sitting: bool)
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
## Os monstros ignoram o jogador por [param msLeft] ms (0 = acabou antes da hora:
## o fim pelo relógio não avisa). O servidor do TMW não manda.
signal invincibleChanged(msLeft: int)
## O nível da skill mudou (0 = não tem mais).
signal skillChanged(skill: int, level: int)
## As magias que o jogador pode lançar, ou os números delas, mudaram (spells).
signal spellsChanged
## A magia saiu: a próxima (qualquer uma) só daqui a [param msDelay] ms. O
## servidor do TMW não manda.
signal spellCast(word: String, msDelay: int)
## A magia pedida no castSpell não saiu: [param reason] diz por quê. O servidor
## do TMW não manda.
signal spellFailed(word: String, reason: SpellInfo.Fail)
## Uma loja de NPC abriu (o clif_npcbuysell do eAthena, já com as duas listas):
## o que ela tem está nos shop*.
signal shopOpened
## A loja fechou: o jogador pediu (closeShop), se afastou, trocou de mapa ou morreu.
signal shopClosed
## A resposta do buyItems ([param selling] false) ou do sellItems (true).
signal shopDone(selling: bool, fail: ShopFail)
## Uma mensagem do chat. [param channel] é a conversa: '' (quem está perto), um
## dos chatChannels ('#world') ou a particular com alguém ('@Nome'). [param sender]
## é quem falou: a própria fala também volta, com o playerName.
signal chatReceived(channel: String, sender: String, text: String)
## A mensagem pedida no chat não saiu: [param reason] diz por quê.
signal chatFailed(channel: String, reason: ChatFail)

## Os valores do status que o servidor manda (os SP_* do eAthena). Os atributos
## são os valores base, e os *_COST, os pontos que o próximo +1 em cada um custa
## (os SP_USTR..., 0 = no máximo), na mesma ordem. O WEIGHT é o peso do
## inventário, os *_SLOTS, os espaços dele, e o MAX_WEIGHT, o peso que o jogador carrega. Pela rede vai o número: novo, só no fim.
enum Stat { HP, MAX_HP, SP, MAX_SP, BASE_LEVEL, BASE_EXP, NEXT_BASE_EXP, STATUS_POINT,
	STR, AGI, VIT, INT, DEX, LUK, ATTACK_RANGE,
	STR_COST, AGI_COST, VIT_COST, INT_COST, DEX_COST, LUK_COST,
	WEIGHT, USED_SLOTS, MAX_SLOTS, MAX_WEIGHT }

## Os atributos que o statusUp sobe.
const PARAMS: Array[Stat] = [Stat.STR, Stat.AGI, Stat.VIT, Stat.INT, Stat.DEX, Stat.LUK]

## Por que o item não entrou no inventário (o PickupFail do tmwa, com os mesmos
## números).
enum PickupFail { OKAY = 0, TOO_HEAVY = 2, INV_FULL = 4, STACK_FULL = 5, DROP_STEAL = 6 }

## Por que a compra ou a venda não saiu (os números do 0x00ca do eAthena). O
## REFUSED é nosso (lá, o 4 é "em troca com outro jogador"): o pedido que não
## vale, como a loja longe ou fechada, o item que ela não vende ou que o jogador
## não tem.
enum ShopFail { OKAY = 0, NO_MONEY = 1, TOO_HEAVY = 2, INV_FULL = 3, REFUSED = 4 }

## Por que a mensagem do chat não saiu.
enum ChatFail {
	OKAY,
	TOO_LONG, ## mais de CHAT_MAX letras
	FLOOD,    ## muitas mensagens, ou repetidas, em pouco tempo
	OFFLINE,  ## a particular para quem não está no jogo
	SELF,     ## a particular para si mesmo
	CHANNEL,  ## o canal não existe
}
## O tamanho máximo de uma mensagem, em letras (o padrão do chat_maxline do tmwa).
const CHAT_MAX := 255
## O começo do canal da conversa particular ('@Nome').
const WHISPER := '@'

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
## Sentado, a vida e a mana voltam mais rápido.
var sitting := false
## O status, por Stat (ver getStat).
var stats: Dictionary[int, int] = {}
## O inventário: a quantidade de cada item, pelo id (só > 0).
var items: Dictionary[int, int] = {}
## Os números dos itens que mudam com o jogador (ex.: o nível do companheiro no
## ovo), pelo id: {nome: int}. O texto de cada nome é do cliente (getItemFields).
var itemFields: Dictionary[int, Dictionary] = {}
## O item que é o dinheiro padrão (0 = nenhum; o da loja aberta é o shopMoney).
var money := 0
## O item de cada posição, por um bit de ItemRes.Loc (a arma de duas mãos
## aparece nas duas).
var equipment: Dictionary[int, int] = {}
## O nível de cada skill, pelo id do enum de skills do jogo (só > 0).
var skills: Dictionary[int, int] = {}
## As magias que o jogador pode lançar, pela palavra do castSpell.
var spells: Dictionary[String, SpellInfo] = {}
## As variáveis do jogador, pelo nome (a aparência entre elas, ver getLook).
var vars: Dictionary[String, Variant] = {}
## Os efeitos ativos: o valor de cada um, pelo id do enum de efeitos do jogo, e
## até quando duram (Time.get_ticks_msec() deste cliente).
var effects: Dictionary[int, int] = {}
var effectEnds: Dictionary[int, int] = {}
## A classe do monstro cuja forma o jogador tem (0 = a dele).
var transformMob := 0
## Até quando os monstros ignoram o jogador (Time.get_ticks_msec() deste cliente).
var invincibleEnds := 0
## A recarga das magias: até quando (Time.get_ticks_msec() deste cliente) e
## quanto ela durava ao começar.
var castEnd := 0
var castDelay := 0
## A loja aberta: o npcId ('' = nenhuma), o nome do NPC, o item que é o dinheiro,
## o preço de cada item que ela vende e quanto ela paga por cada item do jogador
## (os que ele tinha ao abrir e os que ela vende).
var shopNpc := ''
var shopName := ''
var shopMoney := 0
var shopBuy: Dictionary[int, int] = {}
var shopSell: Dictionary[int, int] = {}
## Os canais de chat do servidor, fora o de perto e os particulares (no TMW, nenhum).
var chatChannels: Array[String] = []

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
## Os ms que faltam para lançar outra magia (0 = já pode).
func castTimeLeft() -> int: return maxi(castEnd - Time.get_ticks_msec(), 0)
func isDead() -> bool: return getStat(Stat.HP) <= 0
func isEquipped(item: int) -> bool: return item in equipment.values()
## Os números do item que mudam com o jogador ({} = nenhum).
func getItemFields(item: int) -> Dictionary: return itemFields.get(item, {})
## Os pontos que o próximo +1 no atributo [param stat] (um dos PARAMS) custa
## (0 = no máximo, ou o servidor não mandou).
func statusUpCost(stat: Stat) -> int: return getStat(costOf(stat))
## Se dá para subir o atributo agora (o servidor ainda pode recusar).
func canStatusUp(stat: Stat) -> bool:
	var cost := statusUpCost(stat)
	return cost > 0 and cost <= getStat(Stat.STATUS_POINT)
## O Stat do custo do atributo [param stat] (Stat.STR → Stat.STR_COST).
static func costOf(stat: Stat) -> Stat: return (Stat.STR_COST + stat - Stat.STR) as Stat
## Os ms em que os monstros ainda ignoram o jogador (0 = já o atacam).
func invincibleTimeLeft() -> int: return maxi(invincibleEnds - Time.get_ticks_msec(), 0)
func isInvincible() -> bool: return invincibleTimeLeft() > 0
## Se há uma conversa em andamento (mesmo com a caixa fechada).
@abstract func isTalking() -> bool
func isShopOpen() -> bool: return shopNpc != ''
## O dinheiro do jogador, na moeda da loja aberta.
func shopMoneyAmount() -> int: return items.get(shopMoney, 0) if shopMoney else 0

# --- Os pedidos ao servidor -------------------------------------------------

## Entra no jogo: manda o estado (entered) e o mapa (world). Uma vez por sessão.
## [param lang] é o idioma das falas (ex.: 'pt_BR').
@abstract func enter(world: WorldChannel, dialog: DialogChannel, lang: String) -> void
## O jogador chegou andando ao tile [param cell].
@abstract func moveTo(cell: Vector2i) -> void
## Como os outros devem ver o jogador: o ponto (pixels do mapa), a velocidade
## (pixels por segundo) e para onde está virado (graus; 0 = direita, 90 = baixo).
## Só para o desenho, e depois do moveTo do mesmo quadro. O servidor que só
## conhece tiles o ignora.
func reportMotion(_point: Vector2, _velocity: Vector2, _angle: int) -> void: pass
@abstract func talk(npcId: String) -> void
## Golpeia o monstro até o stopAttack, ou até ele sair do alcance.
@abstract func attack(mobId: int) -> void
@abstract func stopAttack() -> void
## Senta, ou levanta (sitChanged). O servidor também levanta quem anda, ataca,
## leva dano ou morre.
@abstract func sit() -> void
@abstract func stand() -> void
## Pega o item do chão (pickedUp ou pickupFailed).
@abstract func takeItem(floorId: int) -> void
@abstract func dropItem(item: int, amount: int) -> void
@abstract func equip(item: int) -> void
@abstract func unequip(item: int) -> void
@abstract func useItem(item: int) -> void
## A magia pela palavra ('#lum'), no jogador [param targetName] ('' = ele mesmo)
## ou, com [param mobId], nesse monstro (spellCast ou spellFailed).
@abstract func castSpell(word: String, targetName := '', mobId := 0) -> void
## Sobe 1 no atributo [param stat] (um dos PARAMS), pagando os pontos: a
## resposta são os statusChanged do atributo, do custo e dos pontos.
@abstract func statusUp(stat: Stat) -> void
## O morto volta no ponto de retorno (respawned).
@abstract func respawn() -> void
## Compra da loja aberta [param amounts] (item → quantidade), tudo ou nada: a
## resposta é o shopDone (e os itemChanged).
@abstract func buyItems(amounts: Dictionary[int, int]) -> void
## Vende à loja aberta [param amounts] (item → quantidade), tudo ou nada.
@abstract func sellItems(amounts: Dictionary[int, int]) -> void
## Fecha a loja (shopClosed).
@abstract func closeShop() -> void
## Fala no [param channel] (os do chatReceived): a resposta é o chatReceived da
## própria fala, ou o chatFailed.
@abstract func chat(channel: String, text: String) -> void

# --- Para a implementação: o que o servidor mandou --------------------------

func setStat(type: Stat, value: int) -> void:
	stats[type] = value
	statusChanged.emit(type, value)

func setItem(item: int, amount: int) -> void:
	if amount > 0: items[item] = amount
	else: items.erase(item)
	itemChanged.emit(item, amount)

func setItemFields(item: int, fields: Dictionary) -> void:
	if fields: itemFields[item] = fields
	else: itemFields.erase(item)
	itemFieldsChanged.emit(item, fields)

func setEquip(item: int, pos: int, equipped: bool) -> void:
	changeEquipment(equipment, item, pos, equipped)
	equipChanged.emit(item, pos, equipped)

## Põe (ou tira) o item nas posições [param pos] do [param worn] (o item de cada
## bit de ItemRes.Loc). O WorldView também usa, nos outros jogadores.
static func changeEquipment(worn: Dictionary, item: int, pos: int, equipped: bool) -> void:
	for bit: int in ItemRes.Loc.values():
		if not pos & bit: continue
		if equipped: worn[bit] = item
		elif worn.get(bit, 0) == item: worn.erase(bit)

func setSkill(skill: int, level: int) -> void:
	if level > 0: skills[skill] = level
	else: skills.erase(skill)
	skillChanged.emit(skill, level)

## Todas as magias de uma vez (a lista é pequena).
func setSpells(value: Dictionary[String, SpellInfo]) -> void:
	spells = value
	spellsChanged.emit()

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

## A magia [param word] saiu, com a recarga de [param msDelay] ms.
func setSpellCast(word: String, msDelay: int) -> void:
	castEnd = Time.get_ticks_msec() + msDelay
	castDelay = msDelay
	spellCast.emit(word, msDelay)

func setSitting(on: bool) -> void:
	sitting = on
	sitChanged.emit(on)

func setTransform(mobClass: int) -> void:
	transformMob = mobClass
	transformChanged.emit(mobClass)

func setInvincible(msLeft: int) -> void:
	invincibleEnds = Time.get_ticks_msec() + msLeft
	invincibleChanged.emit(msLeft)

func setShop(npcId: String, npcName: String, money: int, buy: Dictionary[int, int], sell: Dictionary[int, int]) -> void:
	shopNpc = npcId
	shopName = npcName
	shopMoney = money
	shopBuy = buy
	shopSell = sell
	shopOpened.emit()

func clearShop() -> void:
	if not isShopOpen(): return
	shopNpc = ''
	shopName = ''
	shopBuy = {}
	shopSell = {}
	shopClosed.emit()
