class_name Batalha
## As contas do combate do eAthena do TMW-BR (o battle.c), enquanto o gdMana
## não tem combate: só o ataque normal, sem habilidades, estados, cartas nem
## refino, que o TMW-BR não usa. Os números vêm do PlayerServer (o status do
## calcStatus) e do StatusMonstro (os battle_get_* de monstro).

## O resultado de um golpe (o type e o dmg_lv do eAthena).
enum Golpe {
	ACERTO,  ## dano normal (type 0)
	CRITICO, ## crítico (type 0x0a): acerta sempre e ignora a defesa
	ERROU,   ## errou (o ATK_FLEE): dano 0
}

## O bit do mode do monstro que só leva 1 de dano por golpe (as plantas).
const MODE_PLANTA := 0x40
## O ataque neutro (o elemento 0, o de toda arma do TMW-BR) contra o elemento
## Fantasma (8), por nível do elemento (o attr_fix.txt do TMW-BR). Contra os
## outros, o neutro dá 100%.
const NEUTRO_CONTRA_FANTASMA: Array[int] = [25, 25, 0, 0]
## O tipo de arma do arco (o ItemRes.view).
const ARCO := 11
## O bônus do ataque de longe: até 80/256 (31,25%) a mais, pela distância.
const BONUS_DISTANCIA := 80


# as contas são as do C, com divisão de inteiros
@warning_ignore_start("integer_division")

## O battle_calc_pc_weapon_attack do eAthena do TMW-BR: o golpe normal do
## jogador [param p] no monstro [param alvo], a [param distancia] tiles (a
## maior entre x e y). Devolve {dano, golpe (Golpe)}.
## Com um atacante só: com 3 ou mais no mesmo monstro, o original diminui a
## esquiva e a defesa dele (o agi_penaly e o vit_penaly), e isso ainda falta.
## Também faltam as flechas (o ataque e o acerto delas).
static func ataqueDoJogador(p: PlayerServer, alvo: StatusMonstro, distancia: int) -> Dictionary:
	# o acerto: 80% com acerto e esquiva iguais, menos a distância (1 tile já tira 2%)
	var hitrate := p.hit - alvo.flee + 80
	hitrate -= distancia * (distancia + 1)
	var dano := p.baseAtk
	if p.attackRange > 2:
		dano = (dano * (256 + (BONUS_DISTANCIA * distancia) / p.attackRange)) >> 8
	# o ataque da arma vai do mínimo (a destreza, que o nível da arma aumenta)
	# ao máximo (o watk). O size_fix.txt, que muda isso pelo tamanho do
	# monstro, não existe no TMW-BR: lá, vale 100% para todos
	var atkmin := p.dexterity
	var arma := Registry.getItem(p.equipment.get(ItemRes.Loc.WEAPON, 0))
	if arma:
		atkmin = atkmin * (80 + arma.wlv * 20) / 100
	var arco := p.weaponType == ARCO
	if arco:
		atkmin = p.watk * mini(atkmin, p.watk) / 100
	var atkmax := p.watk
	if atkmin > atkmax and not arco:
		atkmin = atkmax

	# o crítico: o battle_get_critical tira a sorte do critical do calcStatus, e
	# a sorte do monstro tira 3 por ponto
	var cri := p.critical - p.luck
	if p.weaponType == 16: # katar
		cri <<= 1
	cri -= alvo.luck * 3
	var golpe := Golpe.ACERTO
	if randi() % 1000 < cri:
		dano += atkmax
		golpe = Golpe.CRITICO
	else:
		dano += atkmin + randi() % (atkmax - atkmin + 1) if atkmax > atkmin else atkmin
		# a defesa (player_defense_type 0): o def tira em %, e a vitalidade,
		# 80% dela e mais um sorteio que só existe com 40 de vitalidade ou mais
		var tDef := alvo.def2 * 8 / 10
		var vitBonusMax := (alvo.vitality / 20) * (alvo.vitality / 20) - 1
		dano = dano * (100 - alvo.def) / 100 - tDef - (0 if vitBonusMax < 1 else randi() % (vitBonusMax + 1))
	dano = maxi(dano, 1)
	hitrate = maxi(hitrate, 5)
	if golpe == Golpe.ACERTO and randi() % 100 >= hitrate:
		dano = 0
		golpe = Golpe.ERROU
	dano = attrFix(dano, 0, alvo.element)
	if alvo.mode & MODE_PLANTA and dano > 0:
		dano = 1
	return {'dano': dano, 'golpe': golpe}


## O battle_attr_fix do eAthena: o dano do elemento [param ataque] contra o
## elemento [param defesa] (o element do mob_db). Só o ataque neutro (0), o
## único do TMW-BR. Elemento fora da tabela não muda o dano, como lá.
static func attrFix(dano: int, ataque: int, defesa: int) -> int:
	var tipo := defesa % 10
	var nivel := defesa / 10 / 2
	if ataque < 0 or ataque > 9 or tipo < 0 or nivel < 1 or nivel > 4:
		return dano
	if ataque != 0:
		push_warning('Batalha.attrFix: só o ataque neutro está na tabela (veio %d)' % ataque)
		return dano
	if tipo == 8:
		return dano * NEUTRO_CONTRA_FANTASMA[nivel - 1] / 100
	return dano
@warning_ignore_restore("integer_division")
