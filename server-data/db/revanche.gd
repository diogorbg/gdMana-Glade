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

## "Verme" ou "Verme em fúria", no idioma do jogador.
static func nomeDe(p: PlayerServer, chave: int) -> String:
	var nome := Registry.getMob(absi(chave)).name
	# %s em fúria
	return p.l("Furious %s") % nome if chave < 0 else nome

## "1.200 de exp e 30 GP", sem a parte que é 0.
static func _quanto(p: PlayerServer, xp: int, gold: int) -> String:
	# %s de exp
	var textoXp := p.l("%s exp") % ScriptLang.formatNumber(xp, p.lang)
	var textoGold := '%s GP' % ScriptLang.formatNumber(gold, p.lang)
	# %s e %s
	if xp and gold: return p.l("%s and %s") % [textoXp, textoGold]
	return textoXp if xp else textoGold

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
	var nome := nomeDe(p, chave)
	if xpPerdida or goldPerdido:
		# Você caiu de novo para %s: perdeu de vez %s.
		p.message(p.l("You fell to %s again: you lost %s for good.") % [nome, _quanto(p, xpPerdida, goldPerdido)])
	if xp or gold:
		# %s ficou com %s. Vença-o para recuperar! Se cair de novo para ele, %d%% do que ele guarda se perde.
		p.message(p.l("%s took %s. Defeat it to get it back! If you fall to it again, %d%% of what it holds is lost.") % [nome, _quanto(p, xp, gold), PERDA_POR_CENTO])

## Na recompensa da morte do monstro: devolve o que a espécie guarda a quem
## causou pelo menos metade do dano (o dos servos conta para o dono).
static func recuperar(p: PlayerServer, mob: Mob) -> void:
	var tudo := pendentes(p)
	var chave := chaveDe(mob)
	if chave not in tudo: return
	var total := 0
	for dano: int in mob.status.damageLog.values(): total += dano
	if mob.status.damageLog.get(p.get_instance_id(), 0) * 2 < total:
		# A revanche não valeu: menos de metade do dano foi seu.
		p.message(p.l("The rematch did not count: less than half of the damage was yours."))
		return
	var xp: int = tudo[chave][0]
	var gold: int = tudo[chave][1]
	# o gold que passaria do máximo continua com a espécie
	var cabe := clampi(Registry.getItem(Enums.Item.gold).maxStack() - p.countItem(Enums.Item.gold), 0, gold)
	if cabe < gold: tudo[chave] = [0, gold - cabe]
	else: tudo.erase(chave)
	_guardar(p, tudo)
	if cabe: p.addItem(Enums.Item.gold, cabe)
	# Revanche! Você recuperou %s.
	if xp or cabe: p.message(p.l("Rematch! You got back %s.") % _quanto(p, xp, cabe))
	# um nível por vez: o getExp corta a exp que passaria de dois
	while xp > 0:
		var parte := clampi(p.nextBaseExp() - p.baseExp, 0, xp) if p.nextBaseExp() else xp
		p.getExp(parte)
		xp -= parte
