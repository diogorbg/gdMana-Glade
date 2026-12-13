## Uma magia que o jogador pode lançar, como o cliente a vê: o custo, a recarga e
## o alcance já calculados pelo servidor para ele (Spell.infoFor). Ver
## docs/gdmana.md, "Magias".
class_name SpellInfo extends RefCounted

## Em quem a magia é lançada.
enum Target {
	NONE, ## sem alvo: age no lançador ou em volta dele
	PLAYER, ## um jogador, que pode ser o lançador
	OTHER_PLAYER, ## outro jogador
	MOB, ## um monstro
	BEING, ## um jogador ou um monstro
}

## Por que a magia não sai.
enum Fail {
	OK,
	SKILL, ## o nível da skill não chega ao mínimo da magia
	STATS, ## os atributos não chegam aos mínimos da skill (Registry.skillStats)
	CATALYST, ## falta um item dos que ela pede e não gasta
	COMPONENT, ## falta um item dos que ela gasta
	MANA, ## a mana não paga o custo
	REQUIRE, ## o requisito da magia deu falso
	TARGET, ## o alvo não serve (ex.: o próprio lançador, num otherPlayer)
	RANGE, ## o alvo está longe, ou noutro mapa
	DELAY, ## a recarga do lançador não passou
	EFFECT, ## o effect usa um comando que ainda não existe
}

## O que o castSpell recebe (ex.: '#lum').
var word := ''
## A skill que dá a magia: o nome e o ícone são os dela.
var skill := 0
var target := Target.NONE
var mana := 0
## A recarga, em ms.
var castDelay := 0
## Em tiles (-1 = sem limite).
var range := -1
## Os itens que a magia pede (id → quantidade): os que não se gastam e os que se gastam.
var catalysts: Dictionary[int, int] = {}
var components: Dictionary[int, int] = {}

## O que falta em [param items] (o inventário) para lançar a magia (id → quantidade).
func missingItems(items: Dictionary[int, int]) -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	for needed: Dictionary[int, int] in [catalysts, components]:
		for item in needed:
			var lack: int = needed[item] - items.get(item, 0)
			if lack > out.get(item, 0): out[item] = lack
	return out

## Para a rede (NetState): campo novo só no fim.
func toData() -> Array:
	return [word, skill, target, mana, castDelay, range, catalysts, components]

static func fromData(data: Array) -> SpellInfo:
	var info := SpellInfo.new()
	info.word = data[0]
	info.skill = data[1]
	info.target = data[2]
	info.mana = data[3]
	info.castDelay = data[4]
	info.range = data[5]
	info.catalysts.assign(data[6])
	info.components.assign(data[7])
	return info

func equals(other: SpellInfo) -> bool:
	return other != null and word == other.word and skill == other.skill and target == other.target \
		and mana == other.mana and castDelay == other.castDelay and range == other.range \
		and catalysts == other.catalysts and components == other.components
