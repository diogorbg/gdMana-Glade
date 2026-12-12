extends Node

## As magias do skillCasts.tsv (Spell) e o maxLevel, o requires e o stats do skills.tsv: a leitura da tabela, as fórmulas pelo
## nível da skill, o que impede o lançamento (checkCast), o lançamento do #lum
## (cast), o do #versi (num monstro, com o monTransform) e os erros de linha.
## Termina com "N verificação(ões) ok" ou as falhas, e sai sozinha. Ver
## docs/cenas-de-teste.md.
##   godot --headless --path . res://testes/testeMagias.tscn

const I := Enums.Item
const S := Enums.Skill
const Fail := Spell.Fail

var falhas := PackedStringArray()
var verificacoes := 0

func _ready() -> void:
	var map := Map.new()
	map.name = '007'
	add_child(map)
	var p := PlayerServer.new()
	p.name = 'p1'
	p.playerName = 'Maga'
	map.add_child(p)

	_tabela()
	_formulas(p)
	_lancar(p)
	_lum(map)
	_larva(map)
	await _lista(map)
	_erros()
	_requires()
	_atributos()
	await _grimorio(map)

	print()
	if falhas.is_empty():
		print_rich('[color=green]%d verificação(ões) ok[/color]' % verificacoes)
	else:
		print_rich('[color=red]%d falha(s):[/color]\n  %s' % [falhas.size(), '\n  '.join(falhas)])
	map.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if falhas else 0)

func _tabela() -> void:
	var keys := Spell.all().map(func(s: Spell) -> String: return s.key)
	checa(keys == ['cavaleiroForca', 'magoFogo', 'necromanteEsqueleto', 'druidaCurar', 'druidaForma',
		'ninjaPoison', 'paladinoAnjo', 'ninjaTeleporte'], 'as 7 magias de classe e o #versi, na ordem: %s' % [keys])
	var flame := Spell.byWord('#flame')
	checa(flame and flame.key == 'magoFogo' and flame.skill == S.mago and flame.level == 1
		and flame.target == Spell.Target.OTHER_PLAYER, 'byWord(#flame)')
	checa(flame.catalysts == {I.grimoriumPurpura: 1} and flame.components.is_empty(), 'o grimório é catalisador')
	var doku := Spell.find('ninjaPoison')
	checa(doku.components == {I.frascoVazio: 1, I.ervaMauva: 15, I.ferraoEscorpiao: 3}, 'os componentes: %s' % doku.components)
	checa(Spell.find('ninjaTeleporte').level == 4, '#traslar pede ninja 4')
	checa(Spell.find('druidaCurar').target == Spell.Target.PLAYER, '#lum pode curar o próprio lançador')
	checa(Spell.find('druidaCurar').skill == S.lum, '#lum usa a skill lum, e não a classe')
	checa(Spell.byWord('#nada') == null and Spell.find('nada') == null, 'magia que não existe: null')

func _formulas(p: PlayerServer) -> void:
	var flame := Spell.byWord('#flame')
	p.setSkill(S.mago, 1)
	checa(flame.levelOf(p) == 1 and flame.manaCost(p) == p.maxSp and flame.castDelay(p) == 60000
		and flame.rangeOf(p) == 2, 'mago 1: mana %d (máx. %d), recarga %d, alcance %d' % [
		flame.manaCost(p), p.maxSp, flame.castDelay(p), flame.rangeOf(p)])
	p.setSkill(S.mago, 3)
	checa(flame.manaCost(p) == p.maxSp / 3 and flame.castDelay(p) == 20000 and flame.rangeOf(p) == 6,
		'mago 3: mana %d, recarga %d, alcance %d' % [flame.manaCost(p), flame.castDelay(p), flame.rangeOf(p)])
	var hulk := Spell.byWord('#hulk')
	p.setSkill(S.cavaleiro, 1)
	checa(hulk.manaCost(p) == p.maxSp / 2 and hulk.rangeOf(p) == -1, '#hulk: maxSp / (lv + 1), sem limite de alcance')
	var doku := Spell.byWord('#tsukuru-doku')
	checa(doku.manaCost(p) == 0 and doku.castDelay(p) == 0, 'sem fórmula: sem custo e sem recarga')
	p.setSkill(S.cavaleiro, 0)

func _lancar(p: PlayerServer) -> void:
	var flame := Spell.byWord('#flame')
	p.setSkill(S.mago, 0)
	checa(flame.checkCast(p) == Fail.SKILL, 'sem a skill: SKILL')
	p.setSkill(S.mago, 1)
	checa(flame.checkCast(p) == Fail.CATALYST, 'sem o grimório: CATALYST')
	p.addItem(I.grimoriumPurpura)
	p.sp = p.maxSp
	checa(p.getSkillLv(S.trades) == 1, 'o personagem novo tem o trades (o start do skills.tsv)')
	p.setSkill(S.trades, 0)
	checa(flame.checkCast(p) == Fail.REQUIRE, 'sem trades (preso): REQUIRE')
	p.setSkill(S.trades, 1)
	checa(flame.checkCast(p) == Fail.OK, 'com tudo: OK')
	p.sp = p.maxSp - 1
	checa(flame.checkCast(p) == Fail.MANA, 'sem a mana toda (mago 1): MANA')
	checa(p.countItem(I.grimoriumPurpura) == 1, 'conferir não gasta nada')

	var doku := Spell.byWord('#tsukuru-doku')
	p.setSkill(S.ninja, 1)
	p.addItem(I.grimoriumRubro)
	p.addItem(I.frascoVazio)
	p.addItem(I.ferraoEscorpiao, 3)
	p.addItem(I.ervaMauva, 14)
	checa(doku.checkCast(p) == Fail.COMPONENT, '14 ervas de 15: COMPONENT')
	p.addItem(I.ervaMauva)
	checa(doku.checkCast(p) == Fail.OK, 'com as 15: OK, mesmo sem mana (custo 0)')

	var traslar := Spell.byWord('#traslar')
	p.addItem(I.cartaNinja)
	p.sp = p.maxSp
	p.setSkill(S.ninja, 3)
	checa(traslar.checkCast(p) == Fail.SKILL, 'ninja 3 não lança #traslar: SKILL')
	p.setSkill(S.ninja, 4)
	checa(traslar.checkCast(p) == Fail.OK, 'ninja 4: OK')
	checa(Registry.skillMaxLevel(S.ninja) == 5 and Registry.skillMaxLevel(S.partyes) == 2,
		'o maxLevel do skills.tsv')
	ErrosEsperados.inicio()
	checa(p.setSkill(S.ninja, 6) == 4 and p.getSkillLv(S.ninja) == 4, 'ninja 6 passa do máximo: fica 4')
	checa(ErrosEsperados.fim(['acima do máximo de ninja (5)']), 'e avisa')

## A coluna requires do skills.tsv e a árvore de uma classe, com uma tabela de
## mentira (a do jogo volta no fim).
func _requires() -> void:
	checa(Registry.skillNames.get(S.druida) == 'Druid' and Registry.skillRequires == {S.lum: S.druida, S.versipellis: S.druida, S.vinculum: S.druida}
		and Registry.skillTree(S.druida) == [S.druida, S.lum, S.versipellis, S.vinculum], 'o name do skills.tsv, e o lum, o versipellis e o vinculum dependem do druida')
	ErrosEsperados.inicio()
	Registry.setupSkills(S, [
		{'id': S.druida, 'key': 'druida', 'name': 'Druid', 'requires': ''},
		{'id': S.mago, 'key': 'mago', 'name': 'Mage', 'requires': 'ninja'},
		{'id': S.ninja, 'key': 'ninja', 'name': 'Ninja', 'requires': 'druida'},
		{'id': S.cavaleiro, 'key': 'cavaleiro', 'name': 'Knight', 'requires': 'nada'},
	])
	checa(Registry.skillRequires == {S.mago: S.ninja, S.ninja: S.druida},
		'requires: o key vira o id; o que não existe fica de fora: %s' % Registry.skillRequires)
	checa(ErrosEsperados.fim(["requires 'nada' não é uma skill"]), 'e avisa')
	checa(Registry.skillTree(S.druida) == [S.druida, S.ninja, S.mago], 'a árvore do druida, pelos dois níveis')
	checa(Registry.skillTree(S.mago) == [S.mago], 'a árvore de uma folha é só ela')
	Registry.setupSkills(S, TsvTable.rowsOf('res://server-data/db/skills.tsv'))

## O cast: o alvo pelo nome, o alcance, a recarga, o gasto e o effect.
func _lum(map: Map) -> void:
	var d := _jogador(map, 'Druida')
	var ferido := _jogador(map, 'Ferido')
	var lum := Spell.byWord('#lum')
	d.setSkill(S.trades, 1)
	d.setSkill(S.druida, 1)
	d.setSkill(S.lum, 1)
	d.addItem(I.grimoriumVerde)
	d.sp = d.maxSp
	d.hp = 1
	checa(lum.checkCast(d) == Fail.STATS, 'sem INT 10 e VIT 20: STATS')
	d.intelligence = 10
	d.vitality = 20
	d.calcStatus()
	d.sp = d.maxSp
	checa(d.castSpell('#lum') and d.hp == d.maxHp, '#lum sem alvo cura o próprio druida (%d/%d)' % [d.hp, d.maxHp])
	checa(d.sp == 0 and d.countItem(I.grimoriumVerde) == 1, 'lum 1 gasta a mana toda, e o grimório fica')
	checa(d.castUntil - Time.get_ticks_msec() > 59000, 'e espera 60 s')
	d.sp = d.maxSp
	checa(lum.cast(d, d) == Fail.DELAY and d.sp == d.maxSp, 'antes disso: DELAY, sem gastar')
	d.castUntil = 0
	d.setSkill(S.lum, 3)
	checa(lum.checkCast(d) == Fail.STATS, 'lum 3 pede INT 20 e VIT 30: STATS')
	d.intelligence = 20
	d.vitality = 30
	d.calcStatus()
	d.sp = d.maxSp
	ferido.hp = 1
	ferido.cell = d.cell + Vector2i(7, 0)
	checa(lum.cast(d, ferido) == Fail.RANGE and ferido.hp == 1, 'lum 3 (alcance 6), a 7 tiles: RANGE')
	ferido.cell = d.cell + Vector2i(6, 6)
	checa(d.castSpell('#lum', 'Ferido') and ferido.hp == ferido.maxHp, 'a 6 tiles, pelo nome: cura o outro')
	checa(d.sp == d.maxSp - d.maxSp / 3, 'lum 3 gasta um terço da mana (%d/%d)' % [d.sp, d.maxSp])
	d.castUntil = 0
	d.hp = 1
	checa(d.castSpell('#lum', 'Ninguém') and d.hp == d.maxHp, 'nome que não está no mapa: o próprio druida')
	d.castUntil = 0
	ferido.takeDamage(ferido.hp)
	checa(d.castSpell('#lum', 'Ferido') and ferido.isDead(), 'o morto não é curado')

	var flame := Spell.byWord('#flame')
	d.setSkill(S.mago, 1)
	d.addItem(I.grimoriumPurpura)
	d.castUntil = 0
	d.sp = d.maxSp
	checa(flame.cast(d, d) == Fail.TARGET, '#flame no próprio lançador: TARGET')
	ferido.cell = d.cell + Vector2i(1, 0)
	ErrosEsperados.inicio()
	checa(flame.cast(d, ferido) == Fail.EFFECT and d.sp == d.maxSp and d.castUntil == 0,
		'o injure ainda não existe: EFFECT, sem gastar')
	checa(ErrosEsperados.fim(["usa 'injure', que ainda não existe"]), 'e avisa')
	checa('instaHeal' in Spell.commandNames() and 'monTransform' in Spell.commandNames()
		and 'spawn' in Spell.commandNames() and 'skill' not in Spell.commandNames(),
		'os comandos: %s' % [Spell.commandNames()])
	d.free()
	ferido.free()

## O #versi: o monstro como alvo, pelo nome, e o monTransform do effect.
func _larva(map: Map) -> void:
	var d := _jogador(map, 'Druida')
	var outro := _jogador(map, 'Outro')
	var larva := Spell.byWord('#versi')
	checa(larva.target == Spell.Target.MOB and larva.skill == S.versipellis, '#versi: skill versipellis, alvo mob')
	d.setSkill(S.trades, 1)
	d.setSkill(S.druida, 1)
	d.setSkill(S.versipellis, 1)
	d.addItem(I.grimoriumVerde)
	# o versipellis 2 pede INT 15 e VIT 25
	d.intelligence = 15
	d.vitality = 25
	d.sp = d.maxSp
	d.cell = Vector2i(10, 10)
	outro.cell = Vector2i(10, 11)
	var perto: Mob = map.monster(11, 10, 1008)[0]
	var longe: Mob = map.monster(14, 10, 1008)[0]
	var motivos := []
	d.spellFailed.connect(func(palavra: String, motivo: Fail) -> void: motivos.append([palavra, motivo]))
	checa(not d.castSpell('#versi') and d.sp == d.maxSp, 'sem nome: o próprio druida não serve (TARGET), sem gastar')
	checa(not d.castSpell('#versi', 'Outro') and d.transformMob == 0, 'o nome de um jogador: TARGET')
	checa(not d.castSpell('#versi', 'Escorpião') and d.transformMob == 0, 'nenhum monstro com o nome no mapa: TARGET')
	checa(motivos.size() == 3 and motivos[0] == ['#versi', Fail.TARGET], 'cada um avisa no spellFailed: %s' % [motivos])
	var antes := Time.get_ticks_msec()
	checa(d.castSpell('#versi', 'limo vermelho') and d.transformMob == 1008,
		'pelo nome, sem diferenciar maiúsculas, o mais perto (o outro está fora do alcance 2)')
	checa(motivos.size() == 3, 'a que sai não avisa')
	checa(d.transformHpLeft == d.maxHp * 30 / 100 and d.transformEnds - antes >= 5 * Spell.Context.MIN,
		'versipellis 1: 5 min (o MIN do effect), e acaba depois de perder 30%% da vida (%d de %d)' % [d.transformHpLeft, d.maxHp])
	checa(d.sp == d.maxSp - d.maxSp / 2 and d.countItem(I.grimoriumVerde) == 1, 'gasta metade da mana, e o grimório fica')
	d.monTransformEnd()
	d.castUntil = 0
	d.sp = d.maxSp
	perto.remove()
	checa(larva.cast(d, perto) == Fail.TARGET, 'o monstro morto: TARGET')
	checa(not d.castSpell('#versi', 'Limo Vermelho') and d.transformMob == 0, 'só o de longe, a 4 tiles: RANGE')
	d.setSkill(S.versipellis, 2)
	checa(d.castSpell('#versi', 'Limo Vermelho') and d.transformHpLeft == d.maxHp * 40 / 100,
		'versipellis 2 (alcance 4): alcança, e aguenta 40%% da vida')
	d.monTransformEnd()
	d.castUntil = 0
	d.sp = d.maxSp
	var escorpiao: Mob = map.monster(13, 10, 1003)[0]
	var id := escorpiao.id
	checa(d.castSpell('#versi', '', id) and d.transformMob == 1003, 'pelo id: esse monstro')
	d.monTransformEnd()
	d.castUntil = 0
	d.sp = d.maxSp
	escorpiao.remove()
	checa(not d.castSpell('#versi', 'Limo Vermelho', id) and d.transformMob == 0 and d.sp == d.maxSp,
		'o id de quem não está mais: TARGET, sem trocar pelo nome')
	d.hp = 1
	d.setSkill(S.lum, 1)
	checa(not d.castSpell('#lum', '', longe.id) and d.hp == 1, 'o id de um monstro numa magia de jogador: TARGET')
	longe.remove()
	d.free()
	outro.free()

## O que vai ao cliente: o spellList e o spellsChanged.
func _lista(map: Map) -> void:
	var d := _jogador(map, 'Druida')
	var avisos: Array[Dictionary] = []
	d.spellsChanged.connect(func(m: Dictionary[String, SpellInfo]) -> void: avisos.append(m))
	checa(d.spellList().is_empty(), 'sem skills de magia, a lista é vazia')
	d.setSkill(S.lum, 1)
	d.setSkill(S.mago, 1)
	var lum := d.spellList().get('#lum') as SpellInfo
	checa(d.spellList().keys() == ['#lum'], 'o #lum entra, e o #flame não (o injure ainda não existe)')
	checa(lum.missingItems({}) == {I.grimoriumVerde: 1} and lum.missingItems({I.grimoriumVerde: 1}).is_empty(), 'e o item que ela pede')
	checa(lum.skill == S.lum and lum.target == SpellInfo.Target.PLAYER and lum.mana == d.maxSp
		and lum.castDelay == 60000 and lum.range == 2, 'com a skill, o alvo e os números do lum 1')
	for i in 3: await get_tree().process_frame
	checa(avisos.size() == 1 and avisos[0].has('#lum'), 'as duas mudanças dão um aviso só (%d)' % avisos.size())
	d.sp = 0
	d.hp = 1
	for i in 3: await get_tree().process_frame
	checa(avisos.size() == 1, 'a vida e a mana não avisam')
	d.intelligence = 50
	for i in 3: await get_tree().process_frame
	checa(avisos.size() == 2 and avisos[1]['#lum'].mana == d.maxSp and d.maxSp != lum.mana, 'a INT muda a mana máxima, e o custo chega novo')
	d.free()

func _jogador(map: Map, nome: String) -> PlayerServer:
	var p := PlayerServer.new()
	p.name = nome
	p.playerName = nome
	map.add_child(p)
	return p

## Cada linha ruim dá erro no read (e o setup recusa a repetida).
func _erros() -> void:
	var boa := {key = 'teste', word = '#teste', skill = 'mago', mana = 'caster.maxSp / lv',
		catalysts = '{Item.grimoriumPurpura: 1}', require = 'skill(Skill.trades) >= 1'}
	checa(Spell.new().read(boa) == '', 'a linha boa: %s' % Spell.new().read(boa))
	var ruins := {
		'sem key': {key = ''},
		'word com espaço': {word = '#a b'},
		'skill que não existe': {skill = 'pirata'},
		'level 0': {level = '0'},
		'level acima do máximo da skill': {level = '6'},
		'target que não existe': {target = 'todos'},
		'item que não existe': {catalysts = '{Item.nada: 1}'},
		'quantidade 0': {components = '{Item.osso: 0}'},
		'itens fora do formato': {components = 'Item.osso'},
		'fórmula que não se lê': {mana = 'caster.maxSp /'},
		'nome que não existe': {mana = 'caster.manaMaxima / lv'},
		'fórmula que não dá número': {castTime = '"rápido"'},
		'require que não dá bool': {require = 'skill(Skill.trades)'},
		'effect que não se lê': {effect = 'injure(target,'},
	}
	for caso: String in ruins:
		var linha := boa.duplicate()
		linha.merge(ruins[caso], true)
		var err := Spell.new().read(linha)
		checa(err != '', '%s: %s' % [caso, err])
	var todas := Spell.all()
	var repetida := Spell.new()
	repetida.read(boa.merged({word = '#flame'}, true))
	var comRepetida := todas.duplicate()
	comRepetida.append(repetida)
	ErrosEsperados.inicio()
	Spell.setup(comRepetida)
	checa(Spell.all().size() == 8 and Spell.byWord('#flame').key == 'magoFogo',
		'word repetida fica de fora')
	checa(ErrosEsperados.fim(["a magia 'teste' (#flame) repete"]), 'e avisa')
	Spell.setup(todas)

## Os atributos mínimos do skills.tsv (o lum pede INT 5 + 5 * lv e VIT 15 +
## 5 * lv) e quem pode ativar ou subir a skill (canLearnSkill: a skill pedida,
## os atributos do próximo nível e o máximo).
func _atributos() -> void:
	var inte := PlayerSession.Stat.INT
	var vit := PlayerSession.Stat.VIT
	checa(Registry.skillStatsAt(S.lum, 1) == {inte: 10, vit: 20} and Registry.skillStatsAt(S.lum, 3) == {inte: 20, vit: 30},
		'o stats do lum: %s e %s' % [Registry.skillStatsAt(S.lum, 1), Registry.skillStatsAt(S.lum, 3)])
	checa(Registry.skillStatsAt(S.druida, 1) == {}, 'o druida não pede atributos')
	checa(Registry.readStats('{INT: 10, VIT: 20}') is Expression, '{INT: 10, VIT: 20} se lê')
	checa(Registry.readStats('{INT: 5 * lv}', 3) is Expression, '{INT: 5 * lv} se lê')
	for ruim in ['{SORTE: 1}', '{INT: 0}', 'INT 10', '{INT: "dez"}', '{HP: 10}', '{INT: lv - 1}']:
		checa(Registry.readStats(ruim) is String, '%s: %s' % [ruim, Registry.readStats(ruim)])
	checa(Registry.readStats('{INT: 3 - lv}', 3) is String, 'o erro num nível depois do 1: %s' % Registry.readStats('{INT: 3 - lv}', 3))
	var p := PlayerServer.new()
	checa(not p.canLearnSkill(S.lum), 'sem a classe druida, não ativa o lum')
	p.setSkill(S.druida, 1)
	checa(not p.canLearnSkill(S.lum), 'druida com INT 5 e VIT 5: não ativa')
	p.intelligence = 10
	checa(not p.canLearnSkill(S.lum), 'só com a INT: não ativa')
	p.vitality = 20
	checa(p.canLearnSkill(S.lum), 'com a INT e a VIT: ativa')
	checa(p.canLearnSkill(S.mago) and not p.canLearnSkill(S.druida), 'sem pedidos, abaixo do máximo: ativa (o druida já está no 1 de 1)')
	p.setSkill(S.lum, 1)
	checa(not p.canLearnSkill(S.lum), 'lum 1 com INT 10 e VIT 20: não sobe para o 2 (INT 15, VIT 25)')
	p.intelligence = 15
	p.vitality = 25
	checa(p.canLearnSkill(S.lum) and p.hasSkillStats(S.lum) and not p.hasSkillStats(S.lum, 3), 'com eles, sobe')
	p.intelligence = 20
	p.vitality = 30
	p.setSkill(S.lum, 3)
	checa(not p.canLearnSkill(S.lum), 'no nível máximo (3): não sobe mais')
	checa(p.dropUnmetSkills().is_empty() and p.getSkillLv(S.lum) == 3, 'com os atributos, nada muda')
	p.intelligence = 17
	checa(p.dropUnmetSkills() == [S.lum] and p.getSkillLv(S.lum) == 2, 'com INT 17, o lum baixa para o 2')
	checa(p.resetStatus() == [S.lum] and p.getSkillLv(S.lum) == 0 and p.getSkillLv(S.druida) == 1
		and p.intelligence == 1, 'o resetStatus desativa o lum (pede atributos) e deixa o druida')
	p.intelligence = 10
	p.vitality = 20
	p.setSkill(S.lum, 1)
	p.setSkill(S.druida, 0)
	checa(p.dropUnmetSkills() == [S.lum], 'sem o druida, o lum que depende dele também sai')
	p.free()

## O link do Grimorium Verde: só aparece com o druida e os atributos do
## próximo nível do lum, e ativa o lum no nível 1 ou o sobe.
func _grimorio(map: Map) -> void:
	var p := _jogador(map, 'Leitor')
	p.addItem(I.grimoriumVerde)
	p.setSkill(S.druida, 1)
	var sim := await p.simulateItem(I.grimoriumVerde, ['op:subir_lum'])
	checa(sim.error.begins_with('a página não tem o link') and p.getSkillLv(S.lum) == 0,
		'sem INT 10 e VIT 20, o grimório não tem o Ativar: %s' % sim.error)
	p.intelligence = 10
	p.vitality = 20
	sim = await p.simulateItem(I.grimoriumVerde, ['op:subir_lum'])
	checa(sim.ok and p.getSkillLv(S.lum) == 1, 'com eles, o Ativar dá o lum 1: %s' % sim.error)
	var paginas := Array(sim.transcript).filter(func(t: String) -> bool: return t.begins_with('[page]'))
	checa(paginas.size() == 2 and 'op:subir_lum' in paginas[0] and 'op:subir_lum' not in paginas[1],
		'e a página volta, já sem o link (o lum 2 pede INT 15 e VIT 25)')
	p.intelligence = 15
	p.vitality = 25
	sim = await p.simulateItem(I.grimoriumVerde, ['op:subir_lum'])
	checa(sim.ok and p.getSkillLv(S.lum) == 2, 'com INT 15 e VIT 25, o Subir dá o lum 2: %s' % sim.error)
	p.queue_free()

func checa(ok: bool, oQue: String) -> void:
	verificacoes += 1
	if ok: print_rich('  [color=green]ok[/color]  %s' % oQue)
	else:
		falhas.append(oQue)
		print_rich('  [color=red]FALHOU[/color]  %s' % oQue)
