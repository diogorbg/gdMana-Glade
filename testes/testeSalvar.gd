extends Node

## Salvar e carregar o jogador pelo PlayerStore, com o TextPlayerStore: salva
## um jogador, mostra o arquivo, carrega num jogador novo e compara. Termina
## com "N verificação(ões) ok" ou as falhas, e sai sozinha. Ver
## docs/cenas-de-teste.md.
##   godot --headless --path . res://testes/testeSalvar.tscn

const Q := Enums.Quest
const I := Enums.Item
const S := Enums.Skill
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
	_skills(a)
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
	var db_ := b.toData()
	for key in da:
		checa(da[key] == db_.get(key), '%s: %s' % [key, db_.get(key)])
	checa(b.isEquipped(I.knife), 'a faca continua equipada')
	checa(b.maxHp == a.maxHp and b.watk == a.watk, 'o status recalculado: hp %d, watk %d' % [b.maxHp, b.watk])
	checa(not b.fromData(da), 'fromData recusa quem já está no mapa (o erro acima é esperado)')
	b.takeDamage(9999)
	var morto := b.toData()
	checa(morto.hp == b.maxHp >> 1 and morto.map == '007-4' and morto.cell == Vector2i(101, 20),
		'o morto é salvo revivido no ponto de retorno (hp %d, %s %s)' % [morto.hp, morto.map, morto.cell])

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
	checa(store.loadPlayer(bak) == OK and bak.baseLevel == 10 and bak.countItem(I.croconut) == 5,
		'o .cfg que parou antes de [items] carrega o .bak (erro esperado): nível %d' % bak.baseLevel)
	var copia := ConfigFile.new()
	checa(store.savePlayer(a) == OK and copia.load(cfg + '.bak') == OK
		and copia.get_value('player', 'baseLevel') == 10, 'salvar sobre ele mantém o .bak')
	a.baseLevel = 10

	checa(store.loadPlayer(_jogador('c', 'Novo')) == ERR_DOES_NOT_EXIST, 'personagem novo')
	# 'A/B' e 'A_B' dão o mesmo arquivo: o segundo não apaga o primeiro
	checa(store.saveData('A/B', {name = 'A/B'}) == OK, 'salva A/B')
	checa(store.saveData('A_B', {name = 'A_B'}) == ERR_ALREADY_EXISTS, 'A_B não sobrescreve A/B (erro esperado)')
	checa(store.loadPlayer(_jogador('d', 'A_B')) == ERR_FILE_CORRUPT, 'A_B não carrega A/B (erro esperado)')
	checa(store.erasePlayer('A/B') == OK and not store.hasPlayer('A/B'), 'apaga A/B')
	checa(store.saveData('Futuro', {version = 99, name = 'Futuro'}) == OK, 'salva a versão 99')
	checa(store.loadPlayer(_jogador('e', 'Futuro')) == ERR_INVALID_DATA, 'a versão 99 não carrega (erro esperado)')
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
	checa(a.getSkillLv(S.mago) == 0, 'sem a skill, nível 0')
	checa(a.setSkill(S.mago, 1) == 1 and a.getSkillLv(S.mago) == 1, 'setSkill dá a skill')
	a.setSkill(S.mago, 1)
	checa(a.setSkill(S.mago, 2) == 2 and a.skills == {S.mago: 2}, 'setSkill muda o nível: %s' % a.skills)
	checa(a.setSkill(S.mago, -1) == 2 and a.getSkillLv(S.mago) == 2, 'nível negativo não muda (erro esperado)')
	checa(a.setSkill(9999, 1) == 0 and a.getSkillLv(9999) == 0 and 9999 not in a.skills,
		'skill fora do enum (dois erros esperados)')
	a.setSkill(S.trades, 1)
	checa(a.setSkill(S.trades, 0) == 0 and S.trades not in a.skills, 'nível 0 tira a skill')
	a.setSkill(S.trades, 1)
	checa(mudancas == [[S.mago, 0, 1], [S.mago, 1, 2], [S.trades, 0, 1], [S.trades, 1, 0], [S.trades, 0, 1]],
		'skillChanged só quando muda: %s' % [mudancas])
	a.skillChanged.disconnect(anota)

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
	var da := a.toData()
	var db_ := b.toData()
	for key in da:
		checa(da[key] == db_.get(key), '%s: %s' % [key, db_.get(key)])

	store._query("CREATE TRIGGER falha BEFORE INSERT ON players WHEN NEW.name = 'Falha' "
		+ "BEGIN SELECT RAISE(ABORT, 'teste'); END")
	var mudado := a.toData()
	mudado.baseLevel = 99
	checa(store.saveMany({'Ana Maria': mudado, 'Falha': {name = 'Falha'}}) == FAILED,
		'o saveMany com uma falha devolve erro (erro esperado)')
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
	checa(store.loadPlayer(_jogador('s3', 'Futuro')) == ERR_INVALID_DATA, 'a versão 99 não carrega (erro esperado)')
	store._query("UPDATE players SET data = 'lixo' WHERE name = 'Bia'")
	checa(store.loadPlayer(_jogador('s4', 'Bia')) == ERR_FILE_CORRUPT, 'dados que não se leem (erro esperado)')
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
