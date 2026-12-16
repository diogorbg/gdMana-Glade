class_name ITEM_OvoMonstro extends NpcBase

# Mana Glade (TMW-BR), sem original.
# Description:
#    A monster egg calls its monster as a companion, who follows and fights
#    for the player with no time limit. The egg is not spent.
# Descrição:
#    O ovo de um monstro chama o monstro dele como companheiro, que segue o
#    jogador e luta por ele sem tempo para acabar. O ovo não se gasta. As regras
#    (o limite pelo Vinculum, a troca, a velocidade, a exp): docs/combate.md,
#    "Servos".

## A parte da exp do dono que vai para cada espécie de companheiro, em % (o
## hom_bonus_exp_from_master do Hercules).
const EXP_DO_DONO := 10
## As colunas do mobsDruida.tsv com o atributo no nível máximo.
const COLUNAS: Dictionary[String, MobStatus.Stat] = {
	'vidaMax': MobStatus.Stat.MAX_HP, 'ataqueMax': MobStatus.Stat.ATK2,
	'defesaMax': MobStatus.Stat.DEF, 'dexMax': MobStatus.Stat.DEX}

## As espécies do mobsDruida.tsv pela classe: {ovo, niveis, finais: {Stat: valor}}.
static var _especies: Dictionary[int, Dictionary] = {}
## A classe de cada ovo.
static var _classes: Dictionary[int, int] = {}

## Lê as linhas do mobsDruida.tsv (pelo GameDb, depois dos monstros). A linha
## com erro fica de fora, com o erro no Output.
static func setup(rows: Array[Dictionary]) -> void:
	_especies.clear()
	_classes.clear()
	for row in rows:
		var mob: String = row.get('mob', '')
		var niveis: String = row.get('niveis', '')
		var classe := mob.to_int() if mob.is_valid_int() else -1
		var ovo: int = Item.get(row.get('ovo', ''), -1)
		var erro := ''
		if not Registry.getMob(classe): erro = 'monstro desconhecido'
		elif ovo < 0: erro = 'ovo desconhecido'
		elif _especies.has(classe): erro = 'monstro repetido'
		elif _classes.has(ovo): erro = 'ovo repetido'
		var finais: Dictionary[MobStatus.Stat, int] = {}
		for coluna in COLUNAS:
			var v: String = row.get(coluna, '')
			if v.is_valid_int(): finais[COLUNAS[coluna]] = v.to_int()
			elif v: erro = '%s não é um número' % coluna
		if niveis and not niveis.is_valid_int(): erro = 'niveis não é um número'
		if erro:
			ManaLog.error('mobsDruida.tsv: %s: %s' % [erro, row])
			continue
		_especies[classe] = {'ovo': ovo, 'niveis': maxi(niveis.to_int(), 0), 'finais': finais}
		_classes[ovo] = classe

## Os ovos da tabela.
static func ovos() -> Array[int]:
	var out: Array[int] = []
	out.assign(_classes.keys())
	return out

## A classe do monstro do ovo [param ovo] (-1 se não é um ovo).
static func classeDo(ovo: int) -> int:
	return _classes.get(ovo, -1)

## O ovo da classe [param classe] (-1 se ela não tem).
static func ovoDa(classe: int) -> int:
	return _especies[classe].ovo if _especies.has(classe) else -1

## O nível máximo do companheiro da classe [param classe].
static func nivelMax(classe: int) -> int:
	return Registry.getMob(classe).level + _especies.get(classe, {}).get('niveis', 0)

## A variável do jogador com a exp do companheiro da classe [param classe].
static func varExp(classe: int) -> String:
	return 'expOvo%d' % classe

## A exp do companheiro da classe [param classe] de [param dono] (0 sem um ovo
## da classe, como o servo sem tempo de um script).
static func expDe(dono: PlayerServer, classe: int) -> int:
	return dono.getVar(varExp(classe)) if Registry.varDef(varExp(classe)) else 0

## O item [param item] é um ovo de monstro?
static func ehOvo(item: int) -> bool:
	return _classes.has(item)

static func ehCompanheiro(mob: Mob) -> bool:
	return mob.master != null and not mob.endsAt

## O companheiro da classe [param classe] de [param dono] está fora?
static func estaFora(dono: PlayerServer, classe: int) -> bool:
	return companheiros(dono).any(func(m: Mob) -> bool: return m.mobClass == classe)

## Os companheiros de [param dono] no mapa dele.
static func companheiros(dono: PlayerServer) -> Array[Mob]:
	var out: Array[Mob] = []
	var mapa := dono.get_parent() as Map
	if mapa:
		for m in mapa.servantsOf(dono):
			if ehCompanheiro(m): out.append(m)
	return out

## O nível do companheiro da classe [param classe] com a exp [param xp]: o da
## classe, mais os da tabela do jogador que a exp paga, até o nivelMax.
static func nivel(classe: int, xp: int) -> int:
	return _subir(classe, xp).x

## Quanto da exp do próximo nível a exp [param xp] já tem, em % (100 no máximo).
static func progresso(classe: int, xp: int) -> int:
	var lvSobra := _subir(classe, xp)
	var tabela := PlayerServer.expTable
	var lv := lvSobra.x
	if lv >= nivelMax(classe) or lv > tabela.size() or tabela[lv - 1] <= 0: return 100
	@warning_ignore("integer_division")
	return lvSobra.y * 100 / tabela[lv - 1]

## O nível e a exp que sobra nele.
static func _subir(classe: int, xp: int) -> Vector2i:
	var lv := Registry.getMob(classe).level
	var lvMax := nivelMax(classe)
	var tabela := PlayerServer.expTable
	while lv < lvMax and lv <= tabela.size() and tabela[lv - 1] > 0 and xp >= tabela[lv - 1]:
		xp -= tabela[lv - 1]
		lv += 1
	return Vector2i(lv, xp)

## O atributo [param s] do companheiro da classe [param classe] no nível
## [param lv], sem as mutações: em linha reta do da classe até o do
## mobsDruida.tsv no nivelMax. O atk1 segue a proporção do atk2.
static func atributo(classe: int, lv: int, s: MobStatus.Stat) -> int:
	var res := Registry.getMob(classe)
	var base := MobStatus.baseOf(res, s)
	var alvo := MobStatus.Stat.ATK2 if s == MobStatus.Stat.ATK1 else s
	if not evolui(classe, alvo): return base
	var esp: Dictionary = _especies[classe]
	var de := MobStatus.baseOf(res, alvo)
	@warning_ignore("integer_division")
	var valor: int = de + (esp.finais[alvo] - de) * clampi(lv - res.level, 0, esp.niveis) / esp.niveis
	if s == MobStatus.Stat.ATK1:
		@warning_ignore("integer_division")
		return base * valor / de if de > 0 else 0
	return valor

## O atributo [param s] da classe [param classe] muda com o nível?
static func evolui(classe: int, s: MobStatus.Stat) -> bool:
	if s == MobStatus.Stat.ATK1: s = MobStatus.Stat.ATK2
	var esp: Dictionary = _especies.get(classe, {})
	return esp.get('niveis', 0) > 0 and esp.finais.has(s)

## A exp do nível máximo do companheiro da classe [param classe].
static func expMax(classe: int) -> int:
	var base := Registry.getMob(classe).level
	var tabela := PlayerServer.expTable
	var total := 0
	for lv in range(base, mini(nivelMax(classe), tabela.size() + 1)):
		if tabela[lv - 1] <= 0: break
		total += tabela[lv - 1]
	return total

## Os números do ovo na dica (PlayerServer.setupItemFields, pelo GameDb): o
## nível do companheiro, a % do próximo e o máximo. O texto é do itemfields.xml.
static func campos(dono: PlayerServer, item: int) -> Dictionary[String, int]:
	var classe := classeDo(item)
	if classe < 0: return {}
	var xp := expDe(dono, classe)
	var lv := nivel(classe, xp)
	var out: Dictionary[String, int] = {'companionLevel': lv, 'companionMaxLevel': nivelMax(classe)}
	if lv < nivelMax(classe): out.companionProgress = progresso(classe, xp)
	return out

## O ajuste de cada servo ao nascer (Mob.setupServant): o companheiro anda no
## passo do dono e tem o status do nível dele.
static func preparar(mob: Mob) -> void:
	if not ehCompanheiro(mob): return
	mob.status.stats[MobStatus.Stat.SPEED] = PlayerServer.WALK_STEP
	_crescer(mob)

## O status de [param mob] no nível do companheiro; a vida ganha o que o máximo
## ganhou.
static func _crescer(mob: Mob) -> void:
	var st := mob.status
	var lv := nivel(mob.mobClass, expDe(mob.master, mob.mobClass))
	var antes := st.maxHp
	for s: MobStatus.Stat in MobStatus.Stat.values():
		if evolui(mob.mobClass, s): st.stats[s] = atributo(mob.mobClass, lv, s)
	st.stats[MobStatus.Stat.LV] = lv
	st.recalc()
	st.hp = clampi(st.hp + st.maxHp - antes, 1, st.maxHp)

## A exp [param xp] para os companheiros da classe [param classe] (pelo GameDb):
## soma na variável e, se subiu de nível, os que estão fora crescem e o dono
## é avisado.
func _onExp(classe: int, xp: int):
	var v := varExp(classe)
	var antes: int = player.getVar(v)
	var lvAntes := nivel(classe, antes)
	player.setVar(v, mini(antes + xp, expMax(classe)))
	player.refreshItemFields(ovoDa(classe))
	var lv := nivel(classe, player.getVar(v))
	if lv == lvAntes: return
	for m in companheiros(player):
		if m.mobClass == classe: _crescer(m)
	# %s chegou ao nível %d!
	player.message(l("%s reached level %d!") % [Registry.getMob(classe).name, lv])

func _onUse():
	var lv := getSkillLv(Skill.vinculum)
	if lv <= 0:
		# Só quem conhece o Vinculum consegue chamar o que há no ovo.
		player.message(l("Only those who know Vinculum can call what is inside the egg."))
		return
	alternar(player, classeDo(usedItem))

## Chama o companheiro da classe [param classe] de [param dono] (sem vaga no
## Vinculum, troca pelo mais antigo) ou, se ele já está fora, o guarda: cada
## espécie tem um só. Quem chama confere o Vinculum.
static func alternar(dono: PlayerServer, classe: int) -> void:
	var fora := companheiros(dono)
	for m in fora:
		if m.mobClass == classe:
			m.remove()
			return
	var mapa := dono.get_parent() as Map
	if not mapa: return
	while fora.size() >= dono.getSkillLv(Skill.vinculum):
		fora.pop_front().remove()
	mapa.summon(dono, classe, Map.FOREVER)
