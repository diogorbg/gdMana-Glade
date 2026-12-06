extends Node

## As magias do spells.tsv (SpellRes): a leitura da tabela, as fórmulas pelo
## nível da skill, o que impede o lançamento (checkCast) e os erros de linha.
## Termina com "N verificação(ões) ok" ou as falhas, e sai sozinha. Ver
## docs/cenas-de-teste.md.
##   godot --headless --path . res://testes/testeMagias.tscn

const I := Enums.Item
const S := Enums.Skill
const Fail := SpellRes.Fail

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
	_erros()

	print()
	if falhas.is_empty():
		print_rich('[color=green]%d verificação(ões) ok[/color]' % verificacoes)
	else:
		print_rich('[color=red]%d falha(s):[/color]\n  %s' % [falhas.size(), '\n  '.join(falhas)])
	map.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if falhas else 0)

func _tabela() -> void:
	var keys := SpellRes.all().map(func(s: SpellRes) -> String: return s.key)
	checa(keys == ['cavaleiroForca', 'magoFogo', 'necromanteEsqueleto', 'druidaCurar', 'ninjaPoison',
		'paladinoAnjo', 'ninjaTeleporte'], 'as 7 magias de classe, na ordem: %s' % [keys])
	var flame := SpellRes.byWord('#flame')
	checa(flame and flame.key == 'magoFogo' and flame.skill == S.mago and flame.level == 1
		and flame.target == SpellRes.Target.OTHER_PLAYER, 'byWord(#flame)')
	checa(flame.catalysts == {I.grimoriumPurpura: 1} and flame.components.is_empty(), 'o grimório é catalisador')
	var doku := SpellRes.find('ninjaPoison')
	checa(doku.components == {I.frascoVazio: 1, I.ervaMauva: 15, I.ferraoEscorpiao: 3}, 'os componentes: %s' % doku.components)
	checa(SpellRes.find('ninjaTeleporte').level == 4, '#traslar pede ninja 4')
	checa(SpellRes.find('druidaCurar').target == SpellRes.Target.PLAYER, '#lum pode curar o próprio lançador')
	checa(SpellRes.byWord('#nada') == null and SpellRes.find('nada') == null, 'magia que não existe: null')

func _formulas(p: PlayerServer) -> void:
	var flame := SpellRes.byWord('#flame')
	p.setSkill(S.mago, 1)
	checa(flame.levelOf(p) == 1 and flame.manaCost(p) == p.maxSp and flame.castDelay(p) == 60000
		and flame.rangeOf(p) == 2, 'mago 1: mana %d (máx. %d), recarga %d, alcance %d' % [
		flame.manaCost(p), p.maxSp, flame.castDelay(p), flame.rangeOf(p)])
	p.setSkill(S.mago, 3)
	checa(flame.manaCost(p) == p.maxSp / 3 and flame.castDelay(p) == 20000 and flame.rangeOf(p) == 6,
		'mago 3: mana %d, recarga %d, alcance %d' % [flame.manaCost(p), flame.castDelay(p), flame.rangeOf(p)])
	var hulk := SpellRes.byWord('#hulk')
	p.setSkill(S.cavaleiro, 1)
	checa(hulk.manaCost(p) == p.maxSp / 2 and hulk.rangeOf(p) == -1, '#hulk: maxSp / (lv + 1), sem limite de alcance')
	var doku := SpellRes.byWord('#tsukuru-doku')
	checa(doku.manaCost(p) == 0 and doku.castDelay(p) == 0, 'sem fórmula: sem custo e sem recarga')
	p.setSkill(S.cavaleiro, 0)

func _lancar(p: PlayerServer) -> void:
	var flame := SpellRes.byWord('#flame')
	p.setSkill(S.mago, 0)
	checa(flame.checkCast(p) == Fail.SKILL, 'sem a skill: SKILL')
	p.setSkill(S.mago, 1)
	checa(flame.checkCast(p) == Fail.CATALYST, 'sem o grimório: CATALYST')
	p.addItem(I.grimoriumPurpura)
	p.sp = p.maxSp
	checa(flame.checkCast(p) == Fail.REQUIRE, 'sem trades (preso): REQUIRE')
	p.setSkill(S.trades, 1)
	checa(flame.checkCast(p) == Fail.OK, 'com tudo: OK')
	p.sp = p.maxSp - 1
	checa(flame.checkCast(p) == Fail.MANA, 'sem a mana toda (mago 1): MANA')
	checa(p.countItem(I.grimoriumPurpura) == 1, 'conferir não gasta nada')

	var doku := SpellRes.byWord('#tsukuru-doku')
	p.setSkill(S.ninja, 1)
	p.addItem(I.grimoriumRubro)
	p.addItem(I.frascoVazio)
	p.addItem(I.ferraoEscorpiao, 3)
	p.addItem(I.ervaMauva, 14)
	checa(doku.checkCast(p) == Fail.COMPONENT, '14 ervas de 15: COMPONENT')
	p.addItem(I.ervaMauva)
	checa(doku.checkCast(p) == Fail.OK, 'com as 15: OK, mesmo sem mana (custo 0)')

	var traslar := SpellRes.byWord('#traslar')
	p.addItem(I.cartaNinja)
	p.sp = p.maxSp
	p.setSkill(S.ninja, 3)
	checa(traslar.checkCast(p) == Fail.SKILL, 'ninja 3 não lança #traslar: SKILL')
	p.setSkill(S.ninja, 4)
	checa(traslar.checkCast(p) == Fail.OK, 'ninja 4: OK')

## Cada linha ruim dá erro no read (e o setup recusa a repetida).
func _erros() -> void:
	var boa := {key = 'teste', word = '#teste', skill = 'mago', mana = 'caster.maxSp / lv',
		catalysts = '{Item.grimoriumPurpura: 1}', require = 'skill(Skill.trades) >= 1'}
	checa(SpellRes.new().read(boa) == '', 'a linha boa: %s' % SpellRes.new().read(boa))
	var ruins := {
		'sem key': {key = ''},
		'word com espaço': {word = '#a b'},
		'skill que não existe': {skill = 'pirata'},
		'level 0': {level = '0'},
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
		var err := SpellRes.new().read(linha)
		checa(err != '', '%s: %s' % [caso, err])
	var todas := SpellRes.all()
	var repetida := SpellRes.new()
	repetida.read(boa.merged({word = '#flame'}, true))
	var comRepetida := todas.duplicate()
	comRepetida.append(repetida)
	SpellRes.setup(comRepetida)
	checa(SpellRes.all().size() == 7 and SpellRes.byWord('#flame').key == 'magoFogo',
		'word repetida fica de fora (erro esperado)')
	SpellRes.setup(todas)

func checa(ok: bool, oQue: String) -> void:
	verificacoes += 1
	if ok: print_rich('  [color=green]ok[/color]  %s' % oQue)
	else:
		falhas.append(oQue)
		print_rich('  [color=red]FALHOU[/color]  %s' % oQue)
