extends Node

## Salvar e carregar o jogador pelo PlayerStore, com o TextPlayerStore: salva
## um jogador, mostra o arquivo, carrega num jogador novo e compara. Termina
## com "N verificação(ões) ok" ou as falhas, e sai sozinha. Ver
## docs/cenas-de-teste.md.
##   godot --headless --path . res://testes/testeSalvar.tscn

const Q := Enums.Quest
const I := Enums.Item
const S := Enums.Skill
const E := Enums.Effect
const Look := PlayerSession.Look
## Um texto com o que o ConfigFile precisa escapar.
const TEXTO := 'Porto "Velho" [007]\nlinha 2; = \\ fim'
const PASTA := 'user://teste-salvar'

var falhas := PackedStringArray()
var verificacoes := 0

func _ready() -> void:
	var store := TextPlayerStore.new(PASTA)
	for playerName in store.playerNames():
		store.erasePlayer(playerName)
	var map := Map.new()
	map.name = '007'
	add_child(map)

	var a := _jogador('a', 'Ana Maria')
	a.sex = PlayerServer.Sex.MALE
	a.lang = 'pt_BR'
	a.cell = Vector2i(10, 12)
	map.add_child(a)
	a.baseLevel = 10
	a.strength = 12
	a.baseExp = 50
	a.statusPoint = 7
	a.setQuest(Q.generalNarrator, 3)
	a.setQuestTime(Q.generalNarrator, 1700000000)
	checa(a.setQuestText(Q.porto, TEXTO) == TEXTO and a.getQuestText(Q.porto) == TEXTO, 'setQuestText/getQuestText')
	checa(a.getQuest(Q.porto) == 0 and not a.hasQuest(Q.porto), 'o texto não mexe no valor')
	a.setQuestText(Q.cogumelo, 'apagar')
	a.delQuest(Q.cogumelo)
	checa(a.getQuestText(Q.cogumelo) == '', 'o delQuest apaga o texto')
	a.setQuestText(Q.trasgo, 'x')
	checa(a.setQuestText(Q.trasgo, '') == '' and Q.find_key(Q.trasgo) not in a.questTexts, "'' apaga o texto")
	_skills(a)
	_aparencia(a)
	_efeitos(a)
	a.addItem(I.croconut, 5)
	a.addItem(I.knife)
	checa(a.equip(I.knife), 'a faca equipa')
	a.savePoint('007-4', 101, 20)
	a.hp = 30

	checa(store.savePlayer(a) == OK, 'salva')
	print('\n--- %s ---\n%s---' % [ProjectSettings.globalize_path(store.pathOf(a.playerName)),
		FileAccess.get_file_as_string(store.pathOf(a.playerName))])
	checa(store.hasPlayer('Ana Maria'), 'hasPlayer')
	checa(store.playerNames() == PackedStringArray(['Ana Maria']), 'playerNames: %s' % store.playerNames())

	var b := _jogador('b', 'Ana Maria')
	checa(store.loadPlayer(b) == OK, 'carrega')
	checa(b.loadedMap == '007', 'o mapa salvo: %s' % b.loadedMap)
	map.add_child(b)
	var da := a.toData()
	_mesmosDados(da, b.toData())
	checa(b.isEquipped(I.knife), 'a faca continua equipada')
	checa(b.maxHp == a.maxHp and b.watk == a.watk, 'o status recalculado: hp %d, watk %d' % [b.maxHp, b.watk])
	checa(b.getQuestText(Q.porto) == TEXTO, 'o texto da quest volta igual')
	checa(b.hairStyle == 5 and b.hairColor == 11 and b.getVar('apelido') == 'Aninha', 'as variáveis voltam: %s' % b.vars)
	checa(b.effectValue(E.atkPot) == 60 and absi(b.effectTimeLeft(E.atkPot) - a.effectTimeLeft(E.atkPot)) < 1000,
		'o efeito volta com o tempo que faltava: %d ms' % b.effectTimeLeft(E.atkPot))
	ErrosEsperados.inicio()
	checa(not b.fromData(da), 'fromData recusa quem já está no mapa')
	checa(ErrosEsperados.fim(['b já está no mapa']), 'e avisa')
	var fim := []
	b.effectEnded.connect(func(effect: int) -> void: fim.append(effect))
	b.takeDamage(9999)
	checa(b.effects.is_empty() and fim == [E.atkPot], 'a morte acaba com os efeitos: %s' % [fim])
	checa(not b.scStart(E.atkPot, 1000, 60), 'o morto não recebe efeito')
	var morto := b.toData()
	checa(morto.hp == b.maxHp >> 1 and morto.map == '007-4' and morto.cell == Vector2i(101, 20),
		'o morto é salvo revivido no ponto de retorno (hp %d, %s %s)' % [morto.hp, morto.map, morto.cell])
	var velho := _jogador('g', 'Velho')
	ErrosEsperados.inicio()
	checa(velho.fromData({name = 'Velho', effects = {9999: [5000, 1], E.poison: [0, 1]}}) and velho.effects.is_empty(),
		'o efeito que saiu do jogo e o que acabou ficam de fora')
	checa(ErrosEsperados.fim(['efeito 9999']), 'e o que saiu do jogo avisa')
	var outra := _jogador('i', 'Outra')
	ErrosEsperados.inicio()
	checa(outra.fromData({name = 'Outra', vars = {'sumiu': 1, 'casado': 'sim'}}) and outra.vars == {'sumiu': 1},
		'a variável que saiu do jogo fica, e a de outro tipo sai')
	checa(ErrosEsperados.fim(['variável sumiu', 'casado = sim']), 'e as duas avisam')

	# o fim do arquivo e o .bak: o segundo save copia o primeiro, e o .cfg que
	# parou no meio (mesmo legível) carrega dele
	var cfg := store.pathOf(a.playerName)
	var texto := FileAccess.get_file_as_string(cfg)
	checa(texto.ends_with('\n%s\n' % TextPlayerStore.END), 'o arquivo termina com a linha do fim')
	FileAccess.open(cfg, FileAccess.WRITE).store_string(texto.replace('\n', '\r\n'))
	checa(not store.loadData('Ana Maria').is_empty(), 'o arquivo com CRLF carrega')
	checa(not FileAccess.file_exists(cfg + '.bak'), 'o primeiro save não tem .bak')
	a.baseLevel = 11
	checa(store.savePlayer(a) == OK and FileAccess.file_exists(cfg + '.bak'), 'o segundo save faz o .bak')
	texto = FileAccess.get_file_as_string(cfg)
	FileAccess.open(cfg, FileAccess.WRITE).store_string(texto.left(texto.find('[items]')))
	var bak := _jogador('f', 'Ana Maria')
	ErrosEsperados.inicio()
	checa(store.loadPlayer(bak) == OK and bak.baseLevel == 10 and bak.countItem(I.croconut) == 5,
		'o .cfg que parou antes de [items] carrega o .bak: nível %d' % bak.baseLevel)
	checa(ErrosEsperados.fim(['parou no meio', 'usei a cópia']), 'e avisa')
	var copia := ConfigFile.new()
	checa(store.savePlayer(a) == OK and copia.load(cfg + '.bak') == OK
		and copia.get_value('player', 'baseLevel') == 10, 'salvar sobre ele mantém o .bak')
	a.baseLevel = 10

	checa(store.loadPlayer(_jogador('c', 'Novo')) == ERR_DOES_NOT_EXIST, 'personagem novo')
	# 'A/B' e 'A_B' dão o mesmo arquivo: o segundo não apaga o primeiro
	checa(store.saveData('A/B', {name = 'A/B'}) == OK, 'salva A/B')
	ErrosEsperados.inicio()
	checa(store.saveData('A_B', {name = 'A_B'}) == ERR_ALREADY_EXISTS, 'A_B não sobrescreve A/B')
	checa(store.loadPlayer(_jogador('d', 'A_B')) == ERR_FILE_CORRUPT, 'A_B não carrega A/B')
	checa(ErrosEsperados.fim(["já é de 'A/B'", "é de 'A/B', não de 'A_B'"]), 'e os dois avisam')
	checa(store.erasePlayer('A/B') == OK and not store.hasPlayer('A/B'), 'apaga A/B')
	checa(store.saveData('Futuro', {version = 99, name = 'Futuro'}) == OK, 'salva a versão 99')
	ErrosEsperados.inicio()
	checa(store.loadPlayer(_jogador('e', 'Futuro')) == ERR_INVALID_DATA, 'a versão 99 não carrega')
	checa(ErrosEsperados.fim(['versão 99']), 'e avisa')
	store.erasePlayer('Futuro')

	a.baseLevel = 10
	_sqlite(a)

	print()
	if falhas.is_empty():
		print_rich('[color=green]%d verificação(ões) ok[/color]' % verificacoes)
	else:
		print_rich('[color=red]%d falha(s):[/color]\n  %s' % [falhas.size(), '\n  '.join(falhas)])
	map.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if falhas else 0)

## setSkill/getSkillLv e o sinal. Termina com mago 2 e trades 1, para o save.
func _skills(a: PlayerServer) -> void:
	var mudancas := []
	var anota := func(skill: int, antes: int, depois: int) -> void: mudancas.append([skill, antes, depois])
	a.skillChanged.connect(anota)
	checa(a.skills == {S.emoticons: 1, S.trades: 1}, 'o personagem novo começa com o start do skills.tsv: %s' % a.skills)
	a.setSkill(S.emoticons, 0)
	a.setSkill(S.trades, 0)
	mudancas.clear()
	checa(a.getSkillLv(S.mago) == 0, 'sem a skill, nível 0')
	checa(a.setSkill(S.mago, 1) == 1 and a.getSkillLv(S.mago) == 1, 'setSkill dá a skill')
	a.setSkill(S.mago, 1)
	checa(a.setSkill(S.mago, 2) == 2 and a.skills == {S.mago: 2}, 'setSkill muda o nível: %s' % a.skills)
	ErrosEsperados.inicio()
	checa(a.setSkill(S.mago, -1) == 2 and a.getSkillLv(S.mago) == 2, 'nível negativo não muda')
	checa(a.setSkill(9999, 1) == 0 and a.getSkillLv(9999) == 0 and 9999 not in a.skills, 'skill fora do enum')
	checa(ErrosEsperados.fim(['nível negativo', 'setSkill: skill 9999', 'getSkillLv: skill 9999']), 'e os três avisam')
	a.setSkill(S.trades, 1)
	checa(a.setSkill(S.trades, 0) == 0 and S.trades not in a.skills, 'nível 0 tira a skill')
	a.setSkill(S.trades, 1)
	checa(mudancas == [[S.mago, 0, 1], [S.mago, 1, 2], [S.trades, 0, 1], [S.trades, 1, 0], [S.trades, 0, 1]],
		'skillChanged só quando muda: %s' % [mudancas])
	a.skillChanged.disconnect(anota)

## setLook/getLook, as variáveis do jogo e o varChanged. Termina com o cabelo 5,
## cor 11, casado 1 e o apelido, para o save.
func _aparencia(a: PlayerServer) -> void:
	Registry.declareVar('casado', Registry.VarScope.PUBLIC, 0, 0, 1)
	Registry.declareVar('apelido', Registry.VarScope.OWNER, '')
	Registry.declareVar('segredo', Registry.VarScope.SERVER, 0)
	var mudancas := []
	var anota := func(varName: String, value: Variant) -> void: mudancas.append([varName, value])
	a.varChanged.connect(anota)
	checa(a.getLook(Look.HAIR) == 2 and a.getLook(Look.HAIR_COLOR) == 0 and a.vars.is_empty(),
		'a aparência padrão, sem nada guardado: cabelo 2, cor 0')
	a.setLook(Look.HAIR, 5)
	a.setLook(Look.HAIR, 5)
	a.setLook(Look.HAIR_COLOR, 11)
	ErrosEsperados.inicio()
	a.setLook(Look.HAIR, -1)
	checa(a.hairStyle == 5 and a.getVar('hairColor') == 11, 'setLook muda (negativo não)')
	a.hairStyle = 5 # pela fachada, igual: sem sinal
	checa(a.setVar('casado', 1) == 1 and a.setVar('casado', 2) == 1, 'o int acima do máximo não muda')
	checa(a.setVar('apelido', 3) == '' and a.setVar('apelido', 'Aninha') == 'Aninha', 'o tipo errado não muda')
	checa(a.getVar('naoExiste') == null and a.setVar('naoExiste', 1) == null and 'naoExiste' not in a.vars,
		'a variável sem declaração')
	checa(ErrosEsperados.fim(['hairStyle = -1 abaixo do mínimo (0)', 'casado = 2 acima do máximo (1)', 'apelido é String',
		'getVar: a variável naoExiste', 'setVar: a variável naoExiste']), 'e cada um avisa')
	a.setVar('segredo', 7)
	checa(mudancas == [['hairStyle', 5], ['hairColor', 11], ['casado', 1], ['apelido', 'Aninha'], ['segredo', 7]],
		'varChanged só quando muda: %s' % [mudancas])
	# só as deste teste: o db declara outras
	var doCliente := a.clientVars()
	for v in doCliente.keys(): if v not in ['hairStyle', 'hairColor', 'casado', 'apelido', 'segredo']: doCliente.erase(v)
	checa(doCliente == {'hairStyle': 5, 'hairColor': 11, 'casado': 1, 'apelido': 'Aninha'}, 'o cliente não recebe a do servidor: %s' % doCliente)
	a.varChanged.disconnect(anota)

	var s := LocalSession.new(a)
	var sinais := []
	s.lookChanged.connect(func(type: int, value: int) -> void: sinais.append([type, value]))
	s.vars = a.clientVars()
	a.varChanged.connect(s._onVarChanged)
	a.setLook(Look.HAIR_COLOR, 12)
	a.setVar('segredo', 8)
	a.setLook(Look.HAIR_COLOR, 11)
	checa(sinais == [[Look.HAIR_COLOR, 12], [Look.HAIR_COLOR, 11]] and s.getVar('segredo') == null and s.getLook(Look.HAIR) == 5,
		'a sessão: o lookChanged sai da variável, e a do servidor não chega: %s' % [sinais])
	a.varChanged.disconnect(s._onVarChanged)

## scStart/scEnd, o valor menor recusado e o fim pelo tempo. Termina com a
## atkPot 60 por 90 s, para o save.
func _efeitos(a: PlayerServer) -> void:
	var sinais := []
	var comecou := func(effect: int, value: int, _ms: int) -> void: sinais.append(['+', effect, value])
	var acabou := func(effect: int) -> void: sinais.append(['-', effect])
	a.effectStarted.connect(comecou)
	a.effectEnded.connect(acabou)
	checa(not a.scCheck(E.atkPot) and a.effectTimeLeft(E.atkPot) == 0, 'sem o efeito')
	checa(a.scStart(E.atkPot, 90000, 60) and a.scCheck(E.atkPot) and a.effectValue(E.atkPot) == 60, 'scStart')
	checa(a.effectTimeLeft(E.atkPot) > 89000, 'o tempo que falta: %d ms' % a.effectTimeLeft(E.atkPot))
	checa(not a.scStart(E.atkPot, 1000, 30) and a.effectValue(E.atkPot) == 60 and a.effectTimeLeft(E.atkPot) > 89000,
		'o valor menor não muda o efeito')
	checa(a.scStart(E.atkPot, 90000, 60), 'o valor igual recomeça')
	ErrosEsperados.inicio()
	checa(not a.scStart(9999, 1000) and not a.scStart(E.blessing, 0), 'efeito fora do enum e duração 0')
	checa(ErrosEsperados.fim(['efeito 9999', 'duração de 0 ms']), 'e os dois avisam')
	checa(not a.scEnd(E.blessing), 'scEnd do que não está ativo')
	a.scStart(E.blessing, 5000, 10)
	checa(a.scEnd(E.blessing) and not a.scCheck(E.blessing), 'scEnd')
	a.scStart(E.poison, 50)
	a._effectTick(Time.get_ticks_msec() + 100)
	checa(not a.scCheck(E.poison) and a.scCheck(E.atkPot), 'o veneno acaba pelo tempo, e a atkPot não')
	checa(sinais == [['+', E.atkPot, 60], ['+', E.atkPot, 60], ['+', E.blessing, 10], ['-', E.blessing],
		['+', E.poison, 0], ['-', E.poison]], 'os sinais: %s' % [sinais])
	a.effectStarted.disconnect(comecou)
	a.effectEnded.disconnect(acabou)

## Os dados de dois jogadores, campo a campo. O tempo dos efeitos corre entre
## os dois toData, então vale a diferença de até 1 s.
func _mesmosDados(da: Dictionary, db_: Dictionary) -> void:
	for key in da:
		var igual: bool = da[key] == db_.get(key)
		if key == 'effects' and db_.get(key) is Dictionary and da[key].keys() == db_[key].keys():
			igual = true
			for effect in da[key]:
				var x: Array = da[key][effect]
				var y: Array = db_[key][effect]
				igual = igual and x[1] == y[1] and absi(x[0] - y[0]) < 1000
		checa(igual, '%s: %s' % [key, db_.get(key)])

## O mesmo jogador no SqlitePlayerStore, e a transação do saveMany: um gatilho
## recusa o jogador 'Falha', e o outro do mesmo saveMany não muda.
func _sqlite(a: PlayerServer) -> void:
	print('\n--- SqlitePlayerStore ---')
	if not SqlitePlayerStore.available():
		print_rich('  [color=yellow]pulado[/color]  falta a extensão (addons/gdManaTools/installSqlite.gd)')
		return
	var banco := PASTA.path_join('players.db')
	for sufixo in ['', '-wal', '-shm']:
		DirAccess.remove_absolute(banco + sufixo)
	var store := SqlitePlayerStore.new(banco)
	checa(store.savePlayer(a) == OK, 'salva')
	checa(store.hasPlayer('Ana Maria') and not store.hasPlayer('ana maria'), 'hasPlayer')
	store.close()
	store = SqlitePlayerStore.new(banco)
	var b := _jogador('s1', 'Ana Maria')
	checa(store.loadPlayer(b) == OK, 'carrega de outra conexão')
	_mesmosDados(a.toData(), b.toData())

	store._query("CREATE TRIGGER falha BEFORE INSERT ON players WHEN NEW.name = 'Falha' "
		+ "BEGIN SELECT RAISE(ABORT, 'teste'); END")
	var mudado := a.toData()
	mudado.baseLevel = 99
	# o erro do godot-sqlite não passa pelo ManaLog: some só do console
	ErrosEsperados.inicio(true)
	checa(store.saveMany({'Ana Maria': mudado, 'Falha': {name = 'Falha'}}) == FAILED,
		'o saveMany com uma falha devolve erro')
	checa(ErrosEsperados.fim(['falhou']), 'e avisa')
	checa(store.loadData('Ana Maria').baseLevel == 10, 'e não salva o outro: nível %d' % store.loadData('Ana Maria').baseLevel)
	checa(store.saveMany({'Ana Maria': mudado, 'Bia': {name = 'Bia'}}) == OK
		and store.loadData('Ana Maria').baseLevel == 99, 'sem a falha, salva os dois')

	checa(store.saveData('A/B', {name = 'A/B'}) == OK and store.saveData('A_B', {name = 'A_B'}) == OK,
		'A/B e A_B são dois jogadores')
	checa(store.playerNames() == PackedStringArray(['A/B', 'A_B', 'Ana Maria', 'Bia']), 'playerNames: %s' % store.playerNames())
	checa(store.erasePlayer('A/B') == OK and not store.hasPlayer('A/B') and store.hasPlayer('A_B'), 'apaga A/B')
	checa(store.erasePlayer('A/B') == ERR_DOES_NOT_EXIST, 'apagar de novo')
	checa(store.loadPlayer(_jogador('s2', 'Novo')) == ERR_DOES_NOT_EXIST, 'personagem novo')
	store.saveData('Futuro', {version = 99, name = 'Futuro'})
	ErrosEsperados.inicio()
	checa(store.loadPlayer(_jogador('s3', 'Futuro')) == ERR_INVALID_DATA, 'a versão 99 não carrega')
	store._query("UPDATE players SET data = 'lixo' WHERE name = 'Bia'")
	checa(store.loadPlayer(_jogador('s4', 'Bia')) == ERR_FILE_CORRUPT, 'dados que não se leem')
	checa(ErrosEsperados.fim(['versão 99', 'não se leem']), 'e os dois avisam')
	print('  o banco: %s' % ProjectSettings.globalize_path(banco))

var _soltos: Array[PlayerServer] = []

func _jogador(nodeName: String, playerName: String) -> PlayerServer:
	var p := PlayerServer.new()
	p.name = nodeName
	p.playerName = playerName
	_soltos.append(p)
	return p

func _exit_tree() -> void:
	# os que não entraram no mapa não são liberados com ele
	for p in _soltos:
		if is_instance_valid(p) and not p.is_inside_tree(): p.free()

func checa(ok: bool, oQue: String) -> void:
	verificacoes += 1
	print_rich(('  [color=green]ok[/color]  ' if ok else '  [color=red]FALHOU[/color]  ') + oQue)
	if not ok: falhas.append(oQue)
