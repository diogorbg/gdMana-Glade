@tool
extends Resource
class_name ItemRes

# Os itens vêm de uma tabela (.tsv) importada como ItemTableRes: cada coluna é
# uma propriedade exportada daqui, pelo nome. Campo novo aqui = coluna nova lá.
# Os campos e os valores são os do item_db.txt do eAthena (a descrição de cada
# um está no topo do items.tsv). Célula vazia vale 0, como o atoi do eAthena.
# A descrição do item não é do servidor: fica no items.xml do cliente.
# O stack, o trade e os tipos COIN e QUEST não são do item_db: são do gdMana (o
# stack e o trade, do Hercules). O resto que o combate ainda não usa fica guardado.

## Os tipos do item_db (Type), com os mesmos números.
enum Type {
	HEALING = 0, ## cura: o único tipo que o servidor deixa usar
	USABLE = 2,
	ETC = 3,
	WEAPON = 4,
	ARMOR = 5,
	CARD = 6,
	PET_EGG = 7,
	PET_EQUIP = 8,
	ARROW = 10,
	DELAYED_USE = 11, ## uso demorado
	COIN = 20, ## moeda (do gdMana, fora dos números do eAthena e do Hercules): não ocupa espaço no inventário nem se larga
	QUEST = 21, ## item de quest (do gdMana): não ocupa espaço nem sai da posse do jogador; só os scripts o tiram
}

## As posições de equipamento (os bits do Loc do item_db), com os nomes do
## tmwa. Um item ocupa a soma das posições dele (a arma de duas mãos é
## WEAPON | SHIELD = 34). Ver PlayerServer.equip().
enum Loc {
	LEGS = 1,
	WEAPON = 2,
	GLOVES = 4,
	CAPE = 8,
	MISC1 = 16,
	SHIELD = 32,
	SHOES = 64,
	MISC2 = 128,
	HEAD = 256,
	TORSO = 512,
	ARROW = 32768, ## munição
}

## As restrições do item (o Trade do item_db do Hercules, os bits do ITR_*).
## Hoje valem o NO_DROP (dropItem) e o NO_SELL (Shop): os outros esperam a
## troca, o armazém e o correio.
enum Trade {
	NO_DROP = 1,
	NO_TRADE = 2, ## nem troca entre jogadores, nem a banca
	PARTNER_OVERRIDE = 4, ## o cônjuge recebe, mesmo com o NO_TRADE
	NO_SELL = 8, ## a NPC
	NO_CART = 16,
	NO_STORAGE = 32,
	NO_GUILD_STORAGE = 64,
	NO_MAIL = 128,
	NO_AUCTION = 256,
}

## Id do item (o valor no enum do jogo).
@export var id: int
## Nome no enum do jogo (Item.croconut).
@export var key: String
## O Label do item_db.
@export var name: String
@export var type: Type
## Preço de compra (na loja).
@export var price: int
## Preço de venda (0 = metade do price, como no eAthena). Ver sellPrice().
@export var sell: int
@export var weight: int
## Quanto o jogador pode ter do item (o Stack do Hercules; o item_db do TMW não
## tem). 0 = o padrão, a configuração SETTING_MAX_STACK. Ver maxStack().
@export var stack: int
## As restrições (a soma dos bits de Trade). 0 = nenhuma. Ver hasTrade().
@export_flags("Não se larga:1", "Não se troca:2", "Cônjuge troca:4", "Não se vende:8", "Sem carrinho:16", "Sem armazém:32", "Sem armazém da guilda:64", "Sem correio:128", "Sem leilão:256") var trade: int
@export var atk: int
@export var def: int
## Alcance do ataque da arma, em tiles.
@export var range: int
## Bônus de magia (o Mbonus do item_db).
@export var mbonus: int
## Quem pode usar: os valores do PlayerServer.Sex (0 = feminino, 1 = masculino)
## e 2 = os dois.
@export var gender: int
## Onde se equipa (o Loc do item_db): a soma dos bits de Loc. 0 = não se equipa.
@export_flags("Pernas:1", "Arma:2", "Luvas:4", "Capa:8", "Acessório 1:16", "Escudo:32", "Pés:64", "Acessório 2:128", "Cabeça:256", "Torso:512", "Munição:32768") var loc: int
## Nível da arma (o wLV do item_db).
@export var wlv: int
## Nível mínimo do personagem para usar ou equipar (0 = qualquer um).
@export var lvl: int
## Tipo da arma, ou a aparência do equipamento (o View do item_db; 0 = o id).
@export var view: int
## O que o item faz ao ser usado, como o UseScript do item_db: comandos no
## formato da GDScript, separados por ";" (ex.: "itemHeal(15, 0)"). Ver ItemUse.
## '' = o item não se usa, ou se usa por um script (ItemUse.setup).
@export var useScript: String
## Como o useScript, para quando o item é equipado (o EquipScript do item_db).
## '' = nenhum. Ainda não roda: o PlayerServer equipa, mas não tem atributos.
@export var equipScript: String

## O padrão do stack (o MAX_AMOUNT do TMW).
const SETTING_MAX_STACK := 'gdmana/items/max_stack'
const DEFAULT_MAX_STACK := 30000

## O máximo que o jogador pode ter do item.
func maxStack() -> int:
	return stack if stack > 0 else int(ProjectSettings.get_setting(SETTING_MAX_STACK, DEFAULT_MAX_STACK))

## Se o item tem a restrição [param flag] (um bit de Trade). O de quest tem
## todas, sem precisar do trade (e nem o cônjuge o recebe).
func hasTrade(flag: Trade) -> bool:
	if type == Type.QUEST: return flag != Trade.PARTNER_OVERRIDE
	return trade & flag != 0

## Se o item se empilha (o contrário do itemdb_isequip2 do tmwa): o equipamento
## não, e cada um ocupa um espaço.
func isStackable() -> bool:
	return type in [Type.HEALING, Type.USABLE, Type.ETC, Type.CARD, Type.ARROW, Type.COIN, Type.QUEST]

## Quantos espaços do inventário [param amount] do item ocupam (a moeda e o item
## de quest, nenhum).
func slotsFor(amount: int) -> int:
	if amount <= 0 or type in [Type.COIN, Type.QUEST]: return 0
	return 1 if isStackable() else amount

## o preço de venda (o sell, ou metade do price se ele é 0)
func sellPrice() -> int:
	return sell if sell > 0 else floori(price / 2.0)

func _to_string() -> String:
	return "{name: '%s'}" % tr(name)

# só no editor: mostra no Inspector as traduções do name (somente leitura, não são salvas)
func _get_property_list() -> Array[Dictionary]:
	if not Engine.is_editor_hint():
		return []
	var _list: Array[Dictionary] = [{name = "Traduções", type = TYPE_NIL, usage = PROPERTY_USAGE_GROUP, hint_string = "tr_"}]
	for _t in _translations():
		_list.append({name = "tr_%s_name" % _t.locale, type = TYPE_STRING, usage = PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_READ_ONLY})
	return _list

func _get(prop: StringName) -> Variant:
	if not Engine.is_editor_hint() or not prop.begins_with("tr_"):
		return null
	for _t in _translations():
		if prop == "tr_%s_name" % _t.locale:
			var _msg := String(_t.get_message(name))
			return _msg if not _msg.is_empty() else "(sem tradução)"
	return null

# lê direto os .po do projeto (funciona mesmo com a prévia de tradução desligada)
func _translations() -> Array[Translation]:
	var _list: Array[Translation] = []
	for _p in ProjectSettings.get_setting("internationalization/locale/translations", []):
		var _t := load(_p) as Translation
		if _t: _list.append(_t)
	return _list
