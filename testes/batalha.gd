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
	DESVIOU, ## a esquiva perfeita do jogador (type 0x0b, o ATK_LUCKY): dano 0
}

## A penalidade de quem apanha de muitos ao mesmo tempo (o agi_penaly e o
## vit_penaly do battle_athena.conf do TMW-BR, os dois do tipo 1, em %): com
## PENALIDADE_ATACANTES atacantes ou mais, cada um a partir desse tira
## PENALIDADE_ESQUIVA% da esquiva e PENALIDADE_DEFESA% da defesa e da vitalidade.
const PENALIDADE_ATACANTES := 3
const PENALIDADE_ESQUIVA := 10
const PENALIDADE_DEFESA := 5
## Os atacantes que contam para cada penalidade (o agi_penaly_count_lv e o
## vit_penaly_count_lv), pelo último golpe deles (o target_lv): para a esquiva,
## os que erraram ou acertaram; para a defesa, só os que acertaram.
const CONTA_ESQUIVA: Array[Golpe] = [Golpe.ACERTO, Golpe.CRITICO, Golpe.ERROU]
const CONTA_DEFESA: Array[Golpe] = [Golpe.ACERTO, Golpe.CRITICO]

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
## [param outros] são os outros atacantes do monstro (o battle_counttargeted):
## [quantos contam para a esquiva, quantos para a defesa] (ver CONTA_ESQUIVA).
## Com arco, soma o ataque da flecha (o arrow_atk, PlayerServer.arrowAtk): no
## crítico, inteiro; no golpe normal, um sorteio de 0 a ele, antes da defesa.
## O acerto e o crítico da flecha (arrow_hit e arrow_cri) vêm do equipScript,
## que ainda não roda (as flechas do TMW-BR não têm).
static func ataqueDoJogador(p: PlayerServer, alvo: StatusMonstro, distancia: int, outros: Array[int] = [0, 0]) -> Dictionary:
	# o acerto: 80% com acerto e esquiva iguais, menos a distância (1 tile já tira 2%)
	var hitrate := p.hit - penalidade(alvo.flee, outros[0], PENALIDADE_ESQUIVA, 1) + 80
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
		if arco:
			dano += p.arrowAtk
		golpe = Golpe.CRITICO
	else:
		dano += atkmin + randi() % (atkmax - atkmin + 1) if atkmax > atkmin else atkmin
		if arco and p.arrowAtk > 0:
			dano += randi() % (p.arrowAtk + 1)
		dano = _defesa(dano, alvo.def, alvo.def2, alvo.vitality, outros[1])
	dano = maxi(dano, 1)
	hitrate = maxi(hitrate, 5)
	if golpe == Golpe.ACERTO and randi() % 100 >= hitrate:
		dano = 0
		golpe = Golpe.ERROU
	dano = attrFix(dano, 0, alvo.element)
	if alvo.mode & MODE_PLANTA and dano > 0:
		dano = 1
	return {'dano': dano, 'golpe': golpe}


## O battle_calc_mob_weapon_attack do eAthena do TMW-BR: o golpe normal do
## monstro [param mob] no jogador [param alvo]. Devolve {dano, golpe (Golpe)}.
## [param outros] como no ataqueDoJogador, com os outros monstros que atacam o
## jogador (o pc_counttargeted).
## Com o battle_athena.conf de lá: a força do monstro conta (enemy_str), ele
## dá crítico (enemy_critical, 100%), e o jogador tem a esquiva perfeita (o
## flee2), o que o monstro não tem (enemy_perfect_flee: no). O elemento não
## muda nada: o ataque do monstro é sempre neutro, e o jogador, neutro 1.
static func ataqueDoMonstro(mob: StatusMonstro, alvo: PlayerServer, outros: Array[int] = [0, 0]) -> Dictionary:
	var hitrate := mob.hit - penalidade(alvo.flee, outros[0], PENALIDADE_ESQUIVA, 1) + 80
	var dano := mob.baseAtk
	var atkmin := mini(mob.atk1, mob.atk2)
	var atkmax := mob.atk2
	# o battle_get_critical do monstro é a sorte × 3 + 1 (o StatusMonstro.critical)
	var cri := mob.critical - alvo.luck * 3
	var golpe := Golpe.ACERTO
	if randi() % 1000 < cri:
		dano += atkmax
		golpe = Golpe.CRITICO
	else:
		dano += atkmin + randi() % (atkmax - atkmin + 1) if atkmax > atkmin else atkmin
		dano = _defesa(dano, alvo.def, alvo.def2, alvo.vitality, outros[1])
	dano = maxi(dano, 1)
	# aqui, o acerto tem os dois limites (5% a 95%)
	hitrate = clampi(hitrate, 5, 95)
	if golpe == Golpe.ACERTO and randi() % 100 >= hitrate:
		dano = 0
		golpe = Golpe.ERROU
	# a esquiva perfeita (em décimos de %), até do crítico
	if randi() % 1000 < alvo.flee2:
		dano = 0
		golpe = Golpe.DESVIOU
	return {'dano': dano, 'golpe': golpe}


## O dano depois da defesa do alvo (player_defense_type e monster_defense_type
## 0): o [param def] tira em %, e a vitalidade, 80% do [param def2] e mais um
## sorteio que só existe com 40 de [param vit] ou mais. Os três diminuem com
## os [param outros] atacantes (o vit_penaly).
static func _defesa(dano: int, def: int, def2: int, vit: int, outros: int) -> int:
	def = penalidade(def, outros, PENALIDADE_DEFESA, 0)
	def2 = penalidade(def2, outros, PENALIDADE_DEFESA, 1)
	vit = penalidade(vit, outros, PENALIDADE_DEFESA, 1)
	var tDef := def2 * 8 / 10
	var vitBonusMax := (vit / 20) * (vit / 20) - 1
	return dano * (100 - def) / 100 - tDef - (0 if vitBonusMax < 1 else randi() % (vitBonusMax + 1))


## O [param valor] (esquiva ou defesa) de quem apanha de [param outros]
## atacantes além deste: do PENALIDADE_ATACANTES-ésimo em diante, cada um tira
## [param porCento]%. Não fica abaixo de [param minimo].
static func penalidade(valor: int, outros: int, porCento: int, minimo: int) -> int:
	var atacantes := outros + 1
	if atacantes < PENALIDADE_ATACANTES:
		return valor
	return maxi(valor * (100 - (atacantes - (PENALIDADE_ATACANTES - 1)) * porCento) / 100, minimo)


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
