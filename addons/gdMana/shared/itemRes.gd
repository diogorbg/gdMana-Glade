@tool
extends Resource
class_name ItemRes

# Um item do jogo. A tabela de itens (.tsv) é importada como ItemTableRes, e
# cada coluna dela é uma propriedade exportada daqui, pelo nome: campo novo
# aqui = coluna nova lá. Célula vazia = 0. A descrição e o ícone são do cliente.

## Para que o item serve.
enum Type {
	ETC, ## só se carrega: material, troféu, coisa para vender
	USABLE, ## se usa e se gasta: comida, poção
	WEAPON,
	ARMOR, ## o resto do que se equipa: roupa, chapéu, anel
	AMMO, ## se equipa e se empilha
	COMPANION, ## traz um companheiro (um ovo): uma unidade por espaço
	COIN, ## moeda: não ocupa espaço no inventário e não se larga
	QUEST, ## de quest: não ocupa espaço, e só os scripts o tiram do jogador
}

## As partes do corpo, em bits. O loc de um item é a soma das que ele ocupa: a
## arma de duas mãos é WEAPON | SHIELD. Ver PlayerServer.equip().
enum Loc {
	HEAD = 1,
	TORSO = 2,
	LEGS = 4,
	FEET = 8,
	HANDS = 16,
	BACK = 32,
	WEAPON = 64,
	SHIELD = 128,
	ACCESSORY_1 = 256,
	ACCESSORY_2 = 512,
	AMMO = 1024,
}

## O que o dono não pode fazer com o item, em bits (o locks é a soma). Ver
## isLocked().
enum Lock {
	DROP = 1, ## largar no chão
	SELL = 2, ## vender a um NPC
	TRADE = 4, ## dar ou trocar com outro jogador
	STORAGE = 8, ## guardar no armazém
}

## Id do item (o valor no enum do jogo).
@export var id: int
## Nome no enum do jogo (Item.croconut).
@export var key: String
## O nome do item, que também é a chave da tradução.
@export var name: String
@export var type: Type
## Quanto custa na loja.
@export var price: int
## Quanto a loja paga por ele (0 = metade do price). Ver sellPrice().
@export var sell: int
@export var weight: int
## Quanto o jogador pode ter dele (0 = a configuração SETTING_MAX_STACK). Ver
## maxStack().
@export var stack: int
## As travas: a soma dos bits de Lock (0 = nenhuma).
@export_flags("Não se larga:1", "Não se vende:2", "Não se troca:4", "Não se guarda:8") var locks: int
## Ataque e defesa que ele soma ao jogador, equipado.
@export var atk: int
@export var def: int
## Alcance do ataque da arma, em tiles.
@export var range: int
## Bônus de magia, equipado.
@export var mbonus: int
## Na arma, a mana que cada golpe gasta (o cajado; 0 = nenhuma).
@export var mana: int
## Quem pode equipar: os valores do PlayerServer.Sex (0 = feminino, 1 =
## masculino) e 2 = os dois.
@export var gender: int
## As partes do corpo que ele ocupa: a soma dos bits de Loc (0 = não se equipa).
@export_flags("Cabeça:1", "Torso:2", "Pernas:4", "Pés:8", "Mãos:16", "Costas:32", "Arma:64", "Escudo:128", "Acessório 1:256", "Acessório 2:512", "Munição:1024") var loc: int
## Nível da arma.
@export var wlv: int
## Nível mínimo do personagem para equipar (0 = qualquer um).
@export var lvl: int
## Na arma, o tipo dela (adaga, arco...); nos outros equipamentos, a aparência.
@export var view: int
## O que o item faz ao ser usado: comandos no formato da GDScript, separados
## por ";" (ex.: "itemHeal(15, 0)"). Ver ItemUse. '' = o item não se usa, ou se
## usa por um script (ItemUse.setup).
@export var useScript: String
## Como o useScript, ao equipar. Ainda não roda.
@export var equipScript: String

## O padrão do stack.
const SETTING_MAX_STACK := 'gdmana/items/max_stack'
const DEFAULT_MAX_STACK := 30000

## O máximo que o jogador pode ter do item.
func maxStack() -> int:
	return stack if stack > 0 else int(ProjectSettings.get_setting(SETTING_MAX_STACK, DEFAULT_MAX_STACK))

## Se o item tem a trava [param lock]. O de quest tem todas.
func isLocked(lock: Lock) -> bool:
	return type == Type.QUEST or locks & lock != 0

## Se as unidades dividem um espaço do inventário. A arma, a armadura e o
## companheiro, não: cada uma ocupa o seu.
func isStackable() -> bool:
	return type not in [Type.WEAPON, Type.ARMOR, Type.COMPANION]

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
