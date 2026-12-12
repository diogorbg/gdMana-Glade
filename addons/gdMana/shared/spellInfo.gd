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

func equals(other: SpellInfo) -> bool:
	return other != null and word == other.word and skill == other.skill and target == other.target \
		and mana == other.mana and castDelay == other.castDelay and range == other.range
