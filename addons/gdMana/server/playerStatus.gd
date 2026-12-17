class_name PlayerStatus extends PlayerBase
## Os atributos, o nível, a exp e o status calculado do jogador (o
## pc_calcstatus). Uma camada do PlayerServer (ver PlayerBase).

@export_group('Atributos')
## Nível do personagem (o BaseLevel do eAthena). Sobe com a exp (getExp, pela
## tabela do setupLevels), e o script ou a cena também podem mudar. Mudar
## recalcula o status. Como os outros valores desta seção, mudar avisa o
## cliente (statusChanged; o nível avisa também o NEXT_BASE_EXP).
@export_range(1, 255) var baseLevel := 1:
	set(value):
		if value == baseLevel: return
		baseLevel = value
		statusChanged.emit(Stat.BASE_LEVEL, value)
		statusChanged.emit(Stat.NEXT_BASE_EXP, nextBaseExp())
		_recalcStatus()
## Os atributos base (o status.str... do eAthena), sem os bônus. Começam em 5:
## lá, o personagem novo reparte 30 pontos, de 1 a 9 em cada. Mudar qualquer
## um recalcula o status. Ver readParam().
@export_range(1, 99) var strength := 5:
	set(value):
		if value == strength: return
		strength = value
		_paramChanged(Stat.STR, value)
@export_range(1, 99) var agility := 5:
	set(value):
		if value == agility: return
		agility = value
		_paramChanged(Stat.AGI, value)
@export_range(1, 99) var vitality := 5:
	set(value):
		if value == vitality: return
		vitality = value
		_paramChanged(Stat.VIT, value)
@export_range(1, 99) var intelligence := 5:
	set(value):
		if value == intelligence: return
		intelligence = value
		_paramChanged(Stat.INT, value)
@export_range(1, 99) var dexterity := 5:
	set(value):
		if value == dexterity: return
		dexterity = value
		_paramChanged(Stat.DEX, value)
@export_range(1, 99) var luck := 5:
	set(value):
		if value == luck: return
		luck = value
		_paramChanged(Stat.LUK, value)
## A exp do nível (o BaseExp do eAthena). Ver getExp(). A da profissão é a
## variável PlayerSession.JOB_EXP_VAR.
@export var baseExp := 0:
	set(value):
		if value == baseExp: return
		baseExp = value
		statusChanged.emit(Stat.BASE_EXP, value)
## Os pontos para subir os atributos (o StatusPoint do eAthena): cada nível
## novo dá (nível + 14) / 4. Ver statusUp().
@export var statusPoint := 0:
	set(value):
		if value == statusPoint: return
		statusPoint = value
		statusChanged.emit(Stat.STATUS_POINT, value)
@export_group('')

# O status calculado (o pc_calcstatus do eAthena, ver calcStatus()): sai do
# nível, dos atributos e do equipamento. Não mude direto, porque o próximo
# calcStatus() desfaz. Os nomes são os da map_session_data de lá.

## Vida e mana máximas (mudar avisa o cliente: statusChanged).
var maxHp := 1:
	set(value):
		if value == maxHp: return
		maxHp = value
		statusChanged.emit(Stat.MAX_HP, value)
var maxSp := 1:
	set(value):
		if value == maxSp: return
		maxSp = value
		statusChanged.emit(Stat.MAX_SP, value)
## Ataque do equipamento (o watk): a soma do ItemRes.atk das armas e roupas.
var watk := 0
## Ataque dos atributos (o base_atk): força + (força / 10)² + destreza / 5 +
## sorte / 5. Com arco, a força e a destreza trocam de papel.
var baseAtk := 1
## Defesa do equipamento (o def: a soma do ItemRes.def) e a da vitalidade (o def2).
var def := 0
var def2 := 1
## Acerto (o hit: destreza + nível) e esquiva (o flee: agilidade + nível).
var hit := 1
var flee := 1
## Esquiva perfeita (o flee2: sorte + 10), em décimos de %.
var flee2 := 10
## Chance de crítico (o critical: sorte × 3 + 10, mais destreza × 1,5 sem
## arco), em décimos de %. No golpe, o eAthena tira a sorte dela de novo
## (o battle_get_critical).
var critical := 10
## Alcance do ataque, em tiles (o attackrange: o ItemRes.range da arma, e no
## mínimo 1). Mudar avisa o cliente (statusChanged).
var attackRange := 1:
	set(value):
		if value == attackRange: return
		attackRange = value
		statusChanged.emit(Stat.ATTACK_RANGE, value)
## O tipo da arma na mão (o status.weapon: o ItemRes.view dela; 0 = sem arma).
var weaponType := 0
## Velocidade de ataque (o aspd), em ms: o tempo do golpe (amotion) e metade
## do tempo entre dois golpes (adelay, o battle_get_adelay).
var aspd := 0
var amotion := 0
var adelay := 0
## Quanto tempo o golpe recebido segura o jogador (o dmotion), em ms.
var dmotion := 0
## O ataque da flecha equipada (o arrow_atk: o ItemRes.atk dela), que só conta
## com arco. O acerto, o crítico e o alcance da flecha (arrow_hit, arrow_cri,
## arrow_range) vêm do equipScript, que ainda não roda (no TMW-BR, as flechas
## não têm script).
var arrowAtk := 0
## A vida e a mana que voltam sozinhas a cada vez (o nhealhp e o nhealsp; ver
## _naturalHeal()).
var nhealHp := 1
var nhealSp := 1

## O peso máximo do inventário (o max_weight): a base do jogo + força × 300.
## Mudar avisa o cliente (statusChanged).
var maxWeight := _calcMaxWeight():
	set(value):
		if value == maxWeight: return
		maxWeight = value
		statusChanged.emit(Stat.MAX_WEIGHT, value)

## O peso que se carrega sem contar a força. No TMW-BR, os 20000 do
## job_db1.txt e mais 1000 fixos no pc_calcstatus.
const SETTING_BASE_WEIGHT := 'gdmana/items/base_weight'
const DEFAULT_BASE_WEIGHT := 21000
const WEIGHT_PER_STRENGTH := 300

func _calcMaxWeight() -> int:
	return int(ProjectSettings.get_setting(SETTING_BASE_WEIGHT, DEFAULT_BASE_WEIGHT)) + strength * WEIGHT_PER_STRENGTH

## Os dados da classe do personagem, do job_db1.txt do TMW-BR: a classe 0
## (Novice), a única do TMW. O hp_coefficient (0) entra no _hpSigma().
const JOB_HP_COEFFICIENT := 0
const JOB_HP_COEFFICIENT2 := 500
const JOB_SP_COEFFICIENT := 100
## A velocidade de ataque base (o aspd_base), em ms, por tipo de arma (o
## ItemRes.view: 0 = sem arma, 1 = adaga, 3 = espada de duas mãos, 11 = arco...).
const JOB_ASPD_BASE: Array[int] = [650, 700, 750, 600, 2000, 2000, 800, 2000, 700, 700, 650, 900, 2000, 2000, 2000, 2000, 2000]
## Do battle_athena.conf do TMW-BR: max_hp, max_sp e max_aspd (190 lá, que o
## servidor guarda como 2000 - 190 × 10 = 100 ms, o golpe mais rápido).
const MAX_HP := 32500
const MAX_SP := 32500
const MIN_ASPD := 100

## readparam do eAthena, para os atributos: o valor base, sem os bônus (como lá).
##   if player.readParam(Param.STR) >= 90: ...
func readParam(param: Param) -> int:
	match param:
		Param.STR: return strength
		Param.AGI: return agility
		Param.VIT: return vitality
		Param.INT: return intelligence
		Param.DEX: return dexterity
		Param.LUK: return luck
	_error('readParam: %s não é um PlayerServer.Param.' % param)
	return 0

## Se os atributos base chegam aos mínimos da skill no nível [param lv]
## (Registry.skillStatsAt; 0 = o nível que o jogador tem, ou 1 se não tem).
## A magia da skill os confere a cada lançamento.
func hasSkillStats(skill: int, lv := 0) -> bool:
	if lv < 1: lv = maxi(skills.get(skill, 0), 1)
	var stats := Registry.skillStatsAt(skill, lv)
	for stat: Stat in stats:
		if readParam((stat - Stat.STR) as Param) < stats[stat]: return false
	return true

## Se o jogador pode ativar a skill ou subir um nível dela: a skill de que ela
## depende (Registry.skillRequires) com nível 1 ou mais, os atributos mínimos
## do próximo nível e o nível abaixo do máximo. Quem ativa é o script, com o setSkill.
func canLearnSkill(skill: int) -> bool:
	var required: int = Registry.skillRequires.get(skill, 0)
	if required and skills.get(required, 0) < 1: return false
	var lv: int = skills.get(skill, 0)
	var maxLevel := Registry.skillMaxLevel(skill)
	if maxLevel and lv >= maxLevel: return false
	return hasSkillStats(skill, lv + 1)

## O maior valor de um atributo base (o max_parameter do battle_athena.conf).
const MAX_PARAMETER := 99

## A exp que cada nível pede para o próximo (o exp.txt): o índice é o
## nível - 1, e 0 = o último nível. Vazia (o jogo não chamou o setupLevels),
## ninguém sobe de nível.
static var expTable := PackedInt64Array()
## Os pontos de atributo de cada nível (o statpoint.txt; índice = nível - 1),
## que o resetStatus() devolve.
static var statPointTable := PackedInt32Array()

## O pc_readdb e o pc_statpointdb do eAthena: lê as tabelas de nível do jogo,
## um número por linha. Do exp.txt do eAthena (14 colunas, uma por classe),
## vale só a 1ª, a do Novice. O jogo chama uma vez, ao iniciar (como o
## Registry.setup).
##   PlayerServer.setupLevels('res://db/exp.txt', 'res://db/statpoint.txt')
static func setupLevels(expTxt: String, statPointTxt: String) -> void:
	expTable.clear()
	for line in _readLines(expTxt):
		if line.begins_with('//'): continue
		expTable.append(int(line.get_slice(',', 0)))
	statPointTable.clear()
	for line in _readLines(statPointTxt):
		statPointTable.append(int(line))

static func _readLines(path: String) -> PackedStringArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		ManaLog.error('PlayerServer.setupLevels: arquivo não encontrado: %s' % path)
		return PackedStringArray()
	return file.get_as_text().replace('\r', '').split('\n', false)

## A exp que falta acumular no nível atual para subir (o pc_nextbaseexp, o
## readparam(NextBaseExp)). 0 = o último nível (ou sem tabela).
func nextBaseExp() -> int:
	if baseLevel < 1 or baseLevel > expTable.size(): return 0
	return expTable[baseLevel - 1]

## A do nível seguinte (o pc_nextbaseafter).
func _nextBaseAfter() -> int:
	if baseLevel < 1 or baseLevel >= expTable.size(): return 0
	return expTable[baseLevel]

## getexp do eAthena (o pc_gainexp), só a exp do nível (a da profissão é
## regra do jogo, docs/combate.md, "Recompensa"): soma [param base] e sobe
## quantos níveis a exp alcançar (o pc_checkbaselevelup). Como o
## multi_level_up do TMW-BR é "no", a exp que chegaria à do nível seguinte
## perde 10% até não chegar mais (a conta de lá, que compara a exp acumulada
## com a do nível seguinte). O jogador morto não ganha nada.
func getExp(base: int) -> void:
	if isDead():
		return
	var antes := baseExp
	var after := _nextBaseAfter()
	while base > 0 and after > 0 and baseExp + base >= after and baseExp <= nextBaseExp():
		base = int(base * 0.9)
	baseExp = maxi(baseExp + base, 0)
	debugVar('%s: exp %d -> %d' % [playerName, antes, baseExp])
	if base > 0: expGained.emit(base)
	while _checkBaseLevelUp(): pass

## O pc_checkbaselevelup: com a exp do nível, sobe um: a exp dele sai, o
## jogador ganha os pontos de atributo, a vida e a mana enchem e o cliente
## recebe o leveledUp. Devolve se subiu.
func _checkBaseLevelUp() -> bool:
	var next := nextBaseExp()
	if next <= 0 or baseExp < next: return false
	baseExp -= next
	baseLevel += 1 # o setter recalcula o status
	@warning_ignore("integer_division")
	statusPoint += (baseLevel + 14) / 4
	hp = maxHp
	sp = maxSp
	debugVar('%s subiu para o nível %d (%d pontos de atributo)' % [playerName, baseLevel, statusPoint])
	leveledUp.emit(baseLevel)
	return true

## Quantos pontos (statusPoint) o próximo +1 em `param` custa (o
## pc_need_status_point): (valor + 9) / 10 + 1, ou seja, 2 do 1 ao 10, 3 do 11 ao 20...
func statusUpCost(param: Param) -> int:
	@warning_ignore("integer_division")
	return (readParam(param) + 9) / 10 + 1

## statusup do eAthena (o pc_statusup): sobe 1 no atributo `param`, pagando o
## statusUpCost() com os statusPoint. Devolve false se faltam pontos ou se o
## atributo já está em MAX_PARAMETER. Recalcula o status.
##   player.statusUp(Param.VIT)
func statusUp(param: Param) -> bool:
	var value := readParam(param)
	var cost := statusUpCost(param)
	if cost > statusPoint or value >= MAX_PARAMETER:
		debugVar('%s: statusUp de %s ignorado (custa %d, tem %d pontos; valor %d)' % [
			playerName, Param.find_key(param), cost, statusPoint, value])
		return false
	statusPoint -= cost
	_setParam(param, value + 1)
	debugVar('%s: %s %d -> %d (%d pontos restantes)' % [playerName, Param.find_key(param), value, value + 1, statusPoint])
	return true

## resetstatus do eAthena (o pc_resetstate): os atributos voltam a 1, e os
## pontos passam a ser os do nível no statpoint.txt (statPointTable; sem ele,
## ficam como estão). Depois, baixa ou desativa as skills que perderam os
## atributos (dropUnmetSkills) e as devolve.
func resetStatus() -> Array[int]:
	if baseLevel <= statPointTable.size():
		statusPoint = statPointTable[baseLevel - 1]
	for param: Param in Param.values():
		_setParam(param, 1)
	debugVar('%s: atributos zerados (%d pontos)' % [playerName, statusPoint])
	return dropUnmetSkills()

## Baixa as skills ao maior nível cujos atributos mínimos o jogador tem
## (0 = desativa) e desativa, em cadeia, as que dependem de uma desativada.
## Devolve as que mudaram.
func dropUnmetSkills() -> Array[int]:
	var dropped: Array[int] = []
	var changed := true
	while changed:
		changed = false
		for skill: int in skills.keys():
			var required: int = Registry.skillRequires.get(skill, 0)
			var lv: int = 0 if required and skills.get(required, 0) < 1 else skills[skill]
			while lv > 0 and not hasSkillStats(skill, lv): lv -= 1
			if lv == skills[skill]: continue
			setSkill(skill, lv)
			if skill not in dropped: dropped.append(skill)
			changed = true
	return dropped

func _setParam(param: Param, value: int) -> void:
	match param:
		Param.STR: strength = value
		Param.AGI: agility = value
		Param.VIT: vitality = value
		Param.INT: intelligence = value
		Param.DEX: dexterity = value
		Param.LUK: luck = value

## Um atributo mudou: avisa o cliente (o valor e o custo) e recalcula.
func _paramChanged(type: Stat, value: int) -> void:
	statusChanged.emit(type, value)
	statusChanged.emit(PlayerSession.costOf(type), _costToSend(type))
	_recalcStatus()

## O *_COST do cliente: o statusUpCost, ou 0 no MAX_PARAMETER.
func _costToSend(type: Stat) -> int:
	var param := (type - Stat.STR) as Param
	return 0 if readParam(param) >= MAX_PARAMETER else statusUpCost(param)

## O nível ou um atributo mudou: recalcula, se o jogador já está pronto (na
## carga da cena, quem calcula é o _ready, depois de todos os valores).
func _recalcStatus() -> void:
	if is_node_ready(): calcStatus()

@warning_ignore_start("integer_division")
## pc_calcstatus do eAthena do TMW-BR: recalcula o status (maxHp, watk, hit,
## aspd...) pelo nível, pelos atributos e pelo equipamento. Roda sozinho no
## _ready, ao mudar um atributo ou o nível e ao equipar ou tirar um item.
## As contas são as de lá, só do caminho que o TMW-BR percorre: sem
## habilidades, sem estados (veneno, bênção...), sem refino e sem cartas.
## Ainda faltam os bônus do equipScript (os atributos são só os base, e a
## flecha só tem o ataque) e a magia (matk, mdef).
func calcStatus() -> void:
	maxWeight = _calcMaxWeight()
	# o equipamento: cada item conta uma vez (a arma de duas mãos ocupa duas
	# posições), e a flecha fica de fora (ela soma ao arrowAtk)
	watk = 0
	def = 0
	var range_ := 0
	arrowAtk = 0
	for item in _equippedItems():
		var res := Registry.getItem(item)
		if not res: continue
		if res.loc & ItemRes.Loc.AMMO:
			arrowAtk += res.atk
			continue
		def += res.def
		if res.type == ItemRes.Type.WEAPON:
			watk += res.atk
			range_ += res.range
		elif res.type == ItemRes.Type.ARMOR:
			watk += res.atk
	def = maxi(def, 0)
	attackRange = maxi(range_, 1)
	var weapon := Registry.getItem(equipment.get(ItemRes.Loc.WEAPON, 0))
	weaponType = weapon.view if weapon else 0

	# com arco (11), instrumento (13) e chicote (14), a força e a destreza trocam;
	# com cajado (Battle.STAFF, regra do jogo), a inteligência faz o papel da força
	var str_ := strength
	var dex_ := dexterity
	critical = 0
	if weaponType in [11, 13, 14]:
		str_ = dexterity
		dex_ = strength
	else:
		if weaponType == Battle.STAFF: str_ = intelligence
		critical += (dex_ * 3) >> 1
	var dstr := str_ / 10
	baseAtk = maxi(str_ + dstr * dstr + dex_ / 5 + luck / 5, 1)
	hit = maxi(dexterity + baseLevel, 1)
	flee = maxi(agility + baseLevel, 1)
	def2 = maxi(vitality, 1)
	flee2 = maxi(luck + 10, 10)
	critical = maxi(critical + luck * 3 + 10, 10)

	# o tipo de arma acima de 16 é de duas armas, uma em cada mão: o TMW-BR não tem
	var aspdBase: int = JOB_ASPD_BASE[weaponType] if weaponType < JOB_ASPD_BASE.size() else JOB_ASPD_BASE[0]
	if weaponType == Battle.STAFF: aspdBase = aspdBase * Battle.STAFF_DELAY_RATE / 100
	aspd = maxi(aspdBase - (agility * 4 + dexterity) * aspdBase / 1000, MIN_ASPD)
	amotion = aspd
	adelay = aspd * 2
	dmotion = maxi(800 - agility * 4, 400)

	maxHp = clampi((3500 + baseLevel * JOB_HP_COEFFICIENT2 + _hpSigma(baseLevel)) / 100 * (100 + vitality) / 100, 1, MAX_HP)
	maxSp = (JOB_SP_COEFFICIENT * baseLevel + 1000) / 100 * (100 + intelligence) / 100
	# assim mesmo no original: a mana negativa também vira o máximo
	if maxSp < 0 or maxSp > MAX_SP: maxSp = MAX_SP
	hp = mini(hp, maxHp)
	sp = mini(sp, maxSp)
	# o que volta sozinho a cada vez (o _naturalHeal)
	nhealHp = 1 + vitality / 5 + maxHp / 200
	nhealSp = 1 + intelligence / 6 + maxSp / 100
	if intelligence >= 120: nhealSp += ((intelligence - 120) >> 1) + 4

## O hp_sigma_val do eAthena (o pc_calc_sigma) no nível `level`: a vida que a
## classe ganha por nível, arredondada para baixo em centenas a cada nível.
static func _hpSigma(level: int) -> int:
	var k := 0
	for j in range(2, level + 1):
		k += JOB_HP_COEFFICIENT * j + 50
		k -= k % 100
	return k
@warning_ignore_restore("integer_division")

## O nível, a exp e os atributos base (ver PlayerBase.toData).
func toData() -> Dictionary:
	var data := super()
	data.merge({baseLevel = baseLevel, baseExp = baseExp, statusPoint = statusPoint,
		strength = strength, agility = agility, vitality = vitality,
		intelligence = intelligence, dexterity = dexterity, luck = luck})
	return data

func fromData(data: Dictionary) -> bool:
	if not super(data): return false
	for key: String in ['baseLevel', 'baseExp', 'statusPoint',
			'strength', 'agility', 'vitality', 'intelligence', 'dexterity', 'luck']:
		if key in data: set(key, int(data[key]))
	return true

## Todos os valores do statusChanged, para o cliente que acabou de entrar.
func statList() -> Dictionary[int, int]:
	return {Stat.HP: hp, Stat.MAX_HP: maxHp, Stat.SP: sp, Stat.MAX_SP: maxSp,
		Stat.BASE_LEVEL: baseLevel, Stat.BASE_EXP: baseExp, Stat.NEXT_BASE_EXP: nextBaseExp(),
		Stat.STATUS_POINT: statusPoint, Stat.STR: strength, Stat.AGI: agility,
		Stat.VIT: vitality, Stat.INT: intelligence, Stat.DEX: dexterity, Stat.LUK: luck,
		Stat.ATTACK_RANGE: attackRange, Stat.MAX_WEIGHT: maxWeight,
		Stat.STR_COST: _costToSend(Stat.STR), Stat.AGI_COST: _costToSend(Stat.AGI),
		Stat.VIT_COST: _costToSend(Stat.VIT), Stat.INT_COST: _costToSend(Stat.INT),
		Stat.DEX_COST: _costToSend(Stat.DEX), Stat.LUK_COST: _costToSend(Stat.LUK)}

## O status calculado, para depuração.
func listStatus() -> void:
	print_rich('[color=#a1ffe0]%s: nível %d (exp %d/%d, profissão %d, exp %d) · for %d agi %d vit %d int %d des %d sor %d (%d pontos)[/color]' % [
		playerName, baseLevel, baseExp, nextBaseExp(), getVar(PlayerSession.JOB_LEVEL_VAR), getVar(PlayerSession.JOB_EXP_VAR), strength, agility, vitality, intelligence, dexterity, luck, statusPoint])
	print_rich('[color=#a1ffe0]  hp %d/%d (+%d) · sp %d/%d (+%d) · atk %d + %d (flecha %d) · def %d + %d · hit %d · flee %d (%d) · crítico %d · alcance %d · arma %d · aspd %d · dmotion %d[/color]' % [
		hp, maxHp, nhealHp, sp, maxSp, nhealSp, baseAtk, watk, arrowAtk, def, def2, hit, flee, flee2, critical, attackRange, weaponType, aspd, dmotion])
