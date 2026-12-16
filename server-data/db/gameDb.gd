@tool
class_name GameDb extends Node

## Os itens que se usam por um script (ITEM_*, um NPC sem mapa, em
## server-data/npcs/items/): os que conversam, esperam ou decidem. Os outros se
## usam pelos comandos do useScript, no items.tsv (ex.: itemHeal(15, 0)). Os
## ovos de monstro (ITEM_OvoMonstro) entram pelo mobsDruida.tsv.
## É var, e não const: o nome de uma classe global não conta como constante.
var useScripts: Dictionary[Enums.Item, Script] = {
	Enums.Item.croconut: ITEM_Croconut,
	Enums.Item.elixirSabedoria: ITEM_ElixirSabedoria,
	Enums.Item.grimoriumVerde: ITEM_GrimoriumVerde,
}

## Os Pontos de Monstro (os do Igor) são a exp ganha dividida por isto, de 1 a
## PONTOS_MAX por monstro. O 7 fica perto da tabela fixa do TMW-BR.
const EXP_POR_PONTO := 7
const PONTOS_MAX := 100

## A fúria (docs/combate.md, "O monstro em fúria"): a partir de FURIA_MORTES
## mortes da mesma espécie, com até FURIA_PAUSA ms entre elas, cada uma tem
## FURIA_CHANCE % de chamar o furioso.
const FURIA_MORTES := 30
const FURIA_CHANCE := 5
const FURIA_PAUSA := 120000
## O status dele: a vida, o ataque e a exp vezes isto, a destreza mais isto e,
## no máximo, estes ms por tile (o jogador anda a 150).
const FURIA_VIDA := 3
const FURIA_ATAQUE := 2.5
const FURIA_EXP := 4
const FURIA_DESTREZA := 30
const FURIA_PASSO := 200

## As linhas do mobsQuest.tsv pela classe do monstro: {quest, states, counter,
## count, aviso, map}.
var _mobsQuest: Dictionary[int, Array] = {}

# Entrega ao gdMana os enums e a tabela de itens do jogo, os monstros, as
# magias, as lojas, os scripts de uso, as variáveis, as regras da recompensa e dos
# servos, as tabelas de nível e as traduções dos scripts, e lê as contagens de
# caça e os companheiros do druida. É um autoload, então roda antes de qualquer mapa ou
# NPC.
func _init() -> void:
	Registry.setup(Enums.Quest, Enums.Item, ItemTable.ITEMS)
	Registry.setupSkills(Enums.Skill)
	Registry.setupEffects(Enums.Effect)
	# o TsvTable não é @tool: no editor, só um placeholder
	if not Engine.is_editor_hint():
		Registry.setupSkills(Enums.Skill, TsvTable.rowsOf('res://server-data/db/skills.tsv'))
		Registry.setupMobs(MobRes.readRows(TsvTable.rowsOf('res://server-data/db/mobs.tsv')))
		Spell.setup(Spell.readRows(TsvTable.rowsOf('res://server-data/db/skillCasts.tsv')))
		_mobsQuest = _lerMobsQuest(TsvTable.rowsOf('res://server-data/db/mobsQuest.tsv'))
		ITEM_OvoMonstro.setup(TsvTable.rowsOf('res://server-data/db/mobsDruida.tsv'))
		# uma tabela por moeda; a de outra, com a taxa: addTable(linhas, Item.x, taxa)
		Shop.addTable(TsvTable.rowsOf('res://server-data/db/shops.tsv'))
	for ovo in ITEM_OvoMonstro.ovos():
		useScripts[ovo] = ITEM_OvoMonstro
		Registry.declareVar(ITEM_OvoMonstro.varExp(ITEM_OvoMonstro.classeDo(ovo)), Registry.VarScope.OWNER, 0, 0)
	ItemUse.setup(useScripts)
	Registry.declareVar(ITEM_ElixirSabedoria.EXP_VAR, Registry.VarScope.OWNER, 0, 0)
	Registry.declareVar(Revanche.VAR, Registry.VarScope.SERVER, '')
	PlayerServer.setupDeathPenalty(Revanche.perder)
	Mob.setupReward(_recompensa)
	Mob.setupServant(ITEM_OvoMonstro.preparar)
	PlayerServer.setupItemFields(ITEM_OvoMonstro.campos)
	Mob.setupServantReward(_recompensaServo)
	Mob.setupFurious(_prepararFuria)
	# a exp de cada nível e os pontos de atributo, os do TMW-BR (db/ do eAthena)
	PlayerServer.setupLevels('res://server-data/db/exp.txt', 'res://server-data/db/statpoint.txt')
	# As falas dos NPCs (server-data/locale) e, para o getItemName(), os nomes dos
	# itens (locale, o .po do projeto).
	ScriptLang.setup(['res://server-data/locale', 'res://locale'])
	# os textos do page()
	ScriptPage.setup(['res://server-data/pages'])

## O que cada jogador ganha pela morte de um monstro (docs/combate.md,
## "Recompensa"): a exp do nível, dobrada enquanto dura o Elixir da Sabedoria,
## os Pontos de Monstro, as contagens do mobsQuest.tsv, a parte dos
## companheiros dos ovos (docs/combate.md, "Servos"), a revanche e a fúria.
func _recompensa(p: PlayerServer, mob: Mob, share: float) -> void:
	var ganho := mob.expFor(share)
	if p.getVar(ITEM_ElixirSabedoria.EXP_VAR) > 0:
		p.runEvent(ItemUse.scriptOf(Enums.Item.elixirSabedoria), &'_onExp', [ganho])
	else:
		p.getExp(ganho)
	if p.getQuest(Enums.Quest.mpQuest) == 1:
		p.setQuest(Enums.Quest.mobPt, p.getQuest(Enums.Quest.mobPt) + pontosDeMonstro(ganho))
	for linha: Dictionary in _mobsQuest.get(mob.spawn.mobClass, []):
		_contar(p, mob, linha)
	# uma parte para cada espécie de companheiro que está fora
	var especies := {}
	for c in ITEM_OvoMonstro.companheiros(p): especies[c.mobClass] = true
	@warning_ignore("integer_division")
	for classe: int in especies: _expDoOvo(p, classe, ganho * ITEM_OvoMonstro.EXP_DO_DONO / 100)
	Revanche.recuperar(p, mob)
	_contarFuria(p, mob)

## Conta a morte para a fúria e, na sorte, chama o furioso. A contagem é de cada
## jogador, uma por espécie, e não é salva. O furioso não conta, nem quem não pode ficar em fúria.
## A espécie furiosa que deve uma revanche não espera as FURIA_MORTES.
func _contarFuria(p: PlayerServer, mob: Mob) -> void:
	if mob.furious or not Mob.canBeFurious(mob.mobClass): return
	var agora := Time.get_ticks_msec()
	var especies: Dictionary = p.temp.get_or_add('furia', {})
	var furia: Dictionary = especies.get_or_add(mob.mobClass, {'mortes': 0, 'ate': 0})
	furia.mortes = 1 if agora > furia.ate else furia.mortes + 1
	furia.ate = agora + FURIA_PAUSA
	var lembra := -mob.mobClass in Revanche.pendentes(p)
	if (furia.mortes < FURIA_MORTES and not lembra) or randi() % 100 >= FURIA_CHANCE: return
	if not mob.map().furious(p, mob.mobClass): return
	especies.erase(mob.mobClass)
	p.message('Cuidado! %s em fúria!' % Registry.getMob(mob.mobClass).name)

func _prepararFuria(mob: Mob) -> void:
	var st := mob.status
	st.stats[MobStatus.Stat.MAX_HP] *= FURIA_VIDA
	st.stats[MobStatus.Stat.ATK1] = roundi(st.atk1 * FURIA_ATAQUE)
	st.stats[MobStatus.Stat.ATK2] = roundi(st.atk2 * FURIA_ATAQUE)
	st.stats[MobStatus.Stat.DEX] += FURIA_DESTREZA
	st.stats[MobStatus.Stat.SPEED] = mini(st.speed, FURIA_PASSO)
	st.xpBonus *= FURIA_EXP
	st.recalc()
	st.hp = st.maxHp

## O companheiro dos ovos ganha a exp da parte dele no dano (o dono ganha a
## dele também, no _recompensa).
func _recompensaServo(servo: Mob, mob: Mob, share: float) -> void:
	if ITEM_OvoMonstro.ehCompanheiro(servo): _expDoOvo(servo.master, servo.mobClass, mob.expFor(share))

## Sem um ovo da classe (o servo sem tempo de um script), nada.
func _expDoOvo(p: PlayerServer, classe: int, xp: int) -> void:
	var ovo := ItemUse.scriptOf(ITEM_OvoMonstro.ovoDa(classe))
	if xp > 0 and ovo is ITEM_OvoMonstro: p.runEvent(ovo, &'_onExp', [classe, xp])

## Os Pontos de Monstro de uma exp [param ganho] (sem o Elixir da Sabedoria).
static func pontosDeMonstro(ganho: int) -> int:
	@warning_ignore("integer_division")
	return clampi(ganho / EXP_POR_PONTO, 1, PONTOS_MAX)

## Soma a morte ao counter, até o count, e avisa (Verme: 3/15) na primeira e a
## cada aviso, como o Tycoon e o Kreist do ML. Passado o count, não conta nem avisa.
func _contar(p: PlayerServer, mob: Mob, linha: Dictionary) -> void:
	if p.getQuest(linha.quest) not in linha.states: return
	if linha.map and String(mob.map().name) != linha.map: return
	var mortos := p.getQuest(linha.counter) + 1
	if mortos > linha.count: return
	p.setQuest(linha.counter, mortos)
	if mortos == linha.count:
		p.message(['Aeee... Já matei todos!', 'Ufa... Ainda bem que acabou!'].pick_random())
	elif mortos == 1 or mortos % linha.aviso == 0:
		p.message('%s: %d/%d' % [Registry.getMob(mob.spawn.mobClass).name, mortos, linha.count])

func _lerMobsQuest(rows: Array[Dictionary]) -> Dictionary[int, Array]:
	var out: Dictionary[int, Array] = {}
	for row in rows:
		var linha := {
			'quest': Enums.Quest.get(row.quest, -1),
			'states': Array(row.state.split(',', false)).map(func(s: String) -> int: return s.strip_edges().to_int()),
			'counter': Enums.Quest.get(row.counter, -1),
			'count': row.count.to_int(),
			'aviso': maxi(1, row.aviso.to_int()),
			'map': row.map,
		}
		if linha.quest < 0 or linha.counter < 0 or linha.states.is_empty() or not row.mob.is_valid_int():
			push_error('mobsQuest.tsv: linha inválida %s' % row)
			continue
		var mobClass: int = row.mob.to_int()
		if not out.has(mobClass): out[mobClass] = []
		out[mobClass].append(linha)
	return out

func listItems(items: Array[Enums.Item] = []) -> void:
	#print(TranslationServer.get_tool_locale())
	#print(tr('Gold'))
	if (not items.is_empty()):
		for id in items:
			var iName = Enums.Item.find_key(id)
			var item = ItemTable.ITEMS.get(id) as ItemRes
			print_rich("[color=#a1ffe0][%d.%s][/color]: '%s'" % [id, iName, tr(item.name)])
	else:
		for id in ItemTable.ITEMS:
			var iName = Enums.Item.find_key(id)
			var item = ItemTable.ITEMS.get(id) as ItemRes
			print_rich("[color=#a1ffe0][%d.%s][/color]: '%s'" % [id, iName, tr(item.name)])

func getItem(item: Enums.Item) -> ItemRes:
	return ItemTable.ITEMS.get(item)

func getItemId(item: ItemRes) -> Enums.Item:
	return ItemTable.ITEMS.find_key(item)

func getItemTag(item: Enums.Item) -> String:
	var iName = Enums.Item.find_key(item)
	return '[item=%d.%s]' % [item, iName]
