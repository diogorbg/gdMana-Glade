class_name Revanche
## A revanche (docs/combate.md, "A revanche"): o monstro que mata o jogador fica
## com uma parte da exp e do gold dele, até o jogador vencer a mesma espécie. O
## comum e o em fúria são espécies à parte. Nada se perde com o tempo, só ao cair de
## novo para a mesma espécie.

## A variável do jogador com o que cada espécie guarda: o var_to_str de
## {chave: [exp, gold]} ('' = nada).
const VAR := 'revanche'
## A morte só custa a partir deste nível: esta % da exp que o nível pede e esta %
## do gold que o jogador leva.
const NIVEL := 20
const EXP_POR_CENTO := 10
const GOLD_POR_CENTO := 10
## Do que a espécie já guardava, a % que se perde de vez quando ela mata de novo.
const PERDA_POR_CENTO := 10

## A espécie na VAR: a classe, negativa em fúria.
static func chaveDe(mob: Mob) -> int:
	return -mob.mobClass if mob.furious else mob.mobClass

## {chave: [exp, gold]} de cada espécie que guarda algo do jogador.
static func pendentes(p: PlayerServer) -> Dictionary:
	var texto: String = p.getVar(VAR)
	return str_to_var(texto) if texto else {}

static func _guardar(p: PlayerServer, tudo: Dictionary) -> void:
	p.setVar(VAR, var_to_str(tudo) if tudo else '')

## "Verme" ou "Verme em fúria".
static func nomeDe(chave: int) -> String:
	var nome := Registry.getMob(absi(chave)).name
	return nome + ' em fúria' if chave < 0 else nome

## "120 de exp e 30 GP", sem a parte que é 0.
static func _quanto(xp: int, gold: int) -> String:
	var partes := PackedStringArray()
	if xp: partes.append('%d de exp' % xp)
	if gold: partes.append('%d GP' % gold)
	return ' e '.join(partes)

## O que a morte custa (PlayerServer.setupDeathPenalty): só a de um monstro
## custa, e só o que o jogador tem (a exp não desce o nível).
static func perder(p: PlayerServer, mob: Mob) -> void:
	if not mob or p.baseLevel < NIVEL: return
	@warning_ignore("integer_division")
	var xp := mini(p.nextBaseExp() * EXP_POR_CENTO / 100, p.baseExp)
	@warning_ignore("integer_division")
	var gold := p.countItem(Enums.Item.gold) * GOLD_POR_CENTO / 100
	var tudo := pendentes(p)
	var chave := chaveDe(mob)
	var antes: Array = tudo.get(chave, [0, 0])
	# quem insiste perde mesmo sem ter mais nada para deixar
	@warning_ignore("integer_division")
	var xpPerdida: int = antes[0] * PERDA_POR_CENTO / 100
	@warning_ignore("integer_division")
	var goldPerdido: int = antes[1] * PERDA_POR_CENTO / 100
	if not (xp or gold or xpPerdida or goldPerdido): return
	p.baseExp -= xp
	if gold: p.delItem(Enums.Item.gold, gold)
	tudo[chave] = [antes[0] - xpPerdida + xp, antes[1] - goldPerdido + gold]
	_guardar(p, tudo)
	var nome := nomeDe(chave)
	if xpPerdida or goldPerdido:
		p.message('Você caiu de novo para %s: perdeu de vez %s.' % [nome, _quanto(xpPerdida, goldPerdido)])
	if xp or gold:
		p.message('%s ficou com %s. Vença-o para recuperar! Se cair de novo para ele, %d%% do que ele guarda se perde.' % [nome, _quanto(xp, gold), PERDA_POR_CENTO])

## Na recompensa da morte do monstro: devolve o que a espécie guarda a quem
## causou pelo menos metade do dano (o dos servos conta para o dono).
static func recuperar(p: PlayerServer, mob: Mob) -> void:
	var tudo := pendentes(p)
	var chave := chaveDe(mob)
	if chave not in tudo: return
	var total := 0
	for dano: int in mob.status.damageLog.values(): total += dano
	if mob.status.damageLog.get(p.get_instance_id(), 0) * 2 < total:
		p.message('A revanche não valeu: menos de metade do dano foi seu.')
		return
	var xp: int = tudo[chave][0]
	var gold: int = tudo[chave][1]
	# o gold que passaria do máximo continua com a espécie
	var cabe := clampi(Registry.getItem(Enums.Item.gold).maxStack() - p.countItem(Enums.Item.gold), 0, gold)
	if cabe < gold: tudo[chave] = [0, gold - cabe]
	else: tudo.erase(chave)
	_guardar(p, tudo)
	if cabe: p.addItem(Enums.Item.gold, cabe)
	if xp or cabe: p.message('Revanche! Você recuperou %s.' % _quanto(xp, cabe))
	# um nível por vez: o getExp corta a exp que passaria de dois
	while xp > 0:
		var parte := clampi(p.nextBaseExp() - p.baseExp, 0, xp) if p.nextBaseExp() else xp
		p.getExp(parte)
		xp -= parte
