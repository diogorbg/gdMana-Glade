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

## O id do ovo é OVO_BASE + a classe do monstro (server-data/db/items.tsv).
const OVO_BASE := 8000
## O companheiro sobe até NIVEIS_MAX níveis acima do da classe, e cada um dá
## CRESCIMENTO[atributo] % a mais nele, sobre o da classe: no máximo, o ataque
## 4x e a vida 2,5x. Os outros não mudam.
const NIVEIS_MAX := 30
const CRESCIMENTO: Dictionary[MobStatus.Stat, int] = {
	MobStatus.Stat.MAX_HP: 5, MobStatus.Stat.ATK1: 10, MobStatus.Stat.ATK2: 10}
## A parte da exp do dono que vai para cada espécie de companheiro, em % (o
## hom_bonus_exp_from_master do Hercules).
const EXP_DO_DONO := 10

## A variável do jogador com a exp do companheiro da classe [param classe].
static func varExp(classe: int) -> String:
	return 'expOvo%d' % classe

## A exp do companheiro da classe [param classe] de [param dono] (0 sem um ovo
## da classe, como o servo sem tempo de um script).
static func expDe(dono: PlayerServer, classe: int) -> int:
	return dono.getVar(varExp(classe)) if Registry.varDef(varExp(classe)) else 0

## O item [param item] é um ovo de monstro?
static func ehOvo(item: int) -> bool:
	return ItemUse.scriptOf(item) is ITEM_OvoMonstro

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
## classe, mais os da tabela do jogador que a exp paga, até NIVEIS_MAX.
static func nivel(classe: int, xp: int) -> int:
	return _subir(classe, xp).x

## Quanto da exp do próximo nível a exp [param xp] já tem, em % (100 no máximo).
static func progresso(classe: int, xp: int) -> int:
	var lvSobra := _subir(classe, xp)
	var tabela := PlayerServer.expTable
	var lv := lvSobra.x
	if lv >= Registry.getMob(classe).level + NIVEIS_MAX or lv > tabela.size() or tabela[lv - 1] <= 0: return 100
	@warning_ignore("integer_division")
	return lvSobra.y * 100 / tabela[lv - 1]

## O nível e a exp que sobra nele.
static func _subir(classe: int, xp: int) -> Vector2i:
	var base := Registry.getMob(classe).level
	var lv := base
	var tabela := PlayerServer.expTable
	while lv < base + NIVEIS_MAX and lv <= tabela.size() and tabela[lv - 1] > 0 and xp >= tabela[lv - 1]:
		xp -= tabela[lv - 1]
		lv += 1
	return Vector2i(lv, xp)

## O atributo [param s] do companheiro da classe [param classe] no nível
## [param lv], sem as mutações.
static func atributo(classe: int, lv: int, s: MobStatus.Stat) -> int:
	var res := Registry.getMob(classe)
	@warning_ignore("integer_division")
	return MobStatus.baseOf(res, s) * (100 + CRESCIMENTO.get(s, 0) * (lv - res.level)) / 100

## A exp do nível máximo do companheiro da classe [param classe].
static func expMax(classe: int) -> int:
	var base := Registry.getMob(classe).level
	var tabela := PlayerServer.expTable
	var total := 0
	for lv in range(base, mini(base + NIVEIS_MAX, tabela.size() + 1)):
		if tabela[lv - 1] <= 0: break
		total += tabela[lv - 1]
	return total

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
	for s in CRESCIMENTO:
		st.stats[s] = atributo(mob.mobClass, lv, s)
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
	alternar(player, usedItem - OVO_BASE)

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
