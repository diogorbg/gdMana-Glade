extends Node
## A área de interesse (MapArea) e o sono dos monstros, num mapa vazio de 120 x
## 120 tiles: cada jogador recebe só o que está perto, o que ele sabe fica igual
## ao servidor, e o monstro que ninguém vê dorme. Termina com "N verificação(ões)
## ok" ou as falhas, e sai sozinha. Ver docs/cenas-de-teste.md.
##   godot --headless --path . res://testes/testeArea.tscn

const Item = Enums.Item
const VERME := 1002
const LADO := 120

var falhas := PackedStringArray()
var verificacoes := 0
var mapas: Node
var campo: Map


func _ready() -> void:
	mapas = Node.new()
	add_child(mapas)
	campo = _mapa('campo')
	await _perto()
	await _passeio()
	await _sono()

	print()
	if falhas.is_empty(): print_rich('[color=green]%d verificação(ões) ok[/color]' % verificacoes)
	else: print_rich('[color=red]%d falha(s):[/color]\n  %s' % [falhas.size(), '\n  '.join(falhas)])
	mapas.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if falhas else 0)


func _mapa(id: String) -> Map:
	var mapa := Map.new()
	mapa.name = id
	mapa.grid = MapGrid.create(Vector2i(LADO, LADO))
	mapas.add_child(mapa)
	return mapa


## Um jogador com a vista dele (o world já ligado antes de entrar).
func _jogador(mapa: Map, nome: String, tile: Vector2i) -> PlayerServer:
	var p := PlayerServer.new()
	p.name = nome
	p.playerName = nome
	p.cell = tile
	p.world = WorldView.new()
	mapa.add_child(p)
	return p


func _vista(p: PlayerServer) -> WorldView:
	return p.world as WorldView


func _parado(tile: Vector2i) -> Mob:
	var mob := campo.monster(tile.x, tile.y, VERME)[0]
	mob.set_process(false)
	return mob


## Anda em linha reta até o [param tile], sem o limite da velocidade.
func _andar(p: PlayerServer, tile: Vector2i) -> void:
	while p.cell != tile:
		p._walkCredit = PlayerServer.WALK_CREDIT
		p.moveTo(p.cell + (tile - p.cell).sign())


# --- Quem aparece e quem some -----------------------------------------------

func _perto() -> void:
	print('== Perto e longe ==')
	var ana := _jogador(campo, 'Ana', Vector2i(10, 10))
	var daAna := _vista(ana)
	checa(daAna.mapId == 'campo', 'quem entra com o world já ligado recebe o mapa')
	var perto := _parado(Vector2i(20, 12))
	var longe := _parado(Vector2i(100, 100))
	var item := campo.makeItem(Item.croconut, 1, 100, 98)
	var beto := _jogador(campo, 'Beto', Vector2i(98, 100))
	checa(daAna.mobs.keys() == [perto.id] and daAna.floorItems.is_empty() and daAna.players.is_empty(), 'só o que está perto chega')
	checa(_vista(beto).mobs.keys() == [longe.id] and _vista(beto).floorItems.keys() == [item] and _vista(beto).players.is_empty(), 'a cada um, o dele')
	checa(campo.mobList().size() == 2 and campo.playerList().size() == 2 and campo.mobList(ana).size() == 1, 'as listas do mapa continuam inteiras')

	var sumiram := []
	var mortos := []
	var entraram := []
	var andaram := []
	daAna.mobLeft.connect(func(id: int) -> void: sumiram.append(id))
	daAna.mobDied.connect(func(id: int) -> void: mortos.append(id))
	daAna.mobSpawned.connect(func(info: Dictionary) -> void: entraram.append(info.id))
	daAna.mobWalked.connect(func(id: int, _c: Array[Vector2i]) -> void: andaram.append(id))
	campo.mobWalked.emit(longe.id, [Vector2i(100, 101)] as Array[Vector2i])
	checa(andaram.is_empty(), 'o que anda longe não avisa')
	_andar(ana, Vector2i(95, 95))
	checa(sumiram == [perto.id] and entraram == [longe.id] and mortos.is_empty(), 'ao andar, um some sem morrer e o outro aparece, uma vez cada')
	checa(daAna.players.keys() == ['Beto'] and daAna.floorItems.keys() == [item] and _vista(beto).players.keys() == ['Ana'], 'e os dois jogadores se veem, e ela vê o item')
	checa(_vista(beto).players.Ana.cell == ana.cell, 'no tile certo')

	# em cima da borda de um bloco
	_andar(ana, Vector2i(79, 95))
	sumiram.clear()
	entraram.clear()
	for i in 10: _andar(ana, Vector2i(79 + i % 2, 95))
	checa(sumiram.size() + entraram.size() <= 1, 'ir e voltar na borda não faz ninguém piscar (%d)' % (sumiram.size() + entraram.size()))
	_andar(ana, Vector2i(95, 95))

	# o que muda longe chega certo depois
	_andar(beto, Vector2i(10, 10))
	checa(daAna.players.is_empty(), 'o Beto vai embora')
	beto.setVar('hairStyle', 9)
	beto.sit()
	_andar(ana, Vector2i(20, 20))
	checa(daAna.players == {'Beto': beto.info()} and daAna.players.Beto.sitting, 'e quem o reencontra o vê como ele está')

	# o warp no mesmo mapa, para perto e para longe
	var partidas := []
	_vista(beto).playerLeft.connect(func(nome: String) -> void: partidas.append(nome))
	ana.warp('campo', 12, 12)
	checa(partidas.is_empty() and _vista(beto).players.Ana.cell == Vector2i(12, 12), 'o warp para perto não a faz sumir')
	ana.warp('campo', 98, 98)
	checa(partidas == ['Ana'] and _vista(beto).players.is_empty() and daAna.players.is_empty() and daAna.mobs.keys() == [longe.id], 'e o para longe, sim')

	# a morte e a saída
	longe.takeDamage(ana, 999999)
	checa(mortos == [longe.id] and daAna.mobs.is_empty(), 'a morte chega a quem vê')
	campo.clearFloorItem(item)
	checa(item not in daAna.floorItems, 'e o item pego também')
	_andar(ana, Vector2i(14, 12))
	ana.queue_free()
	await get_tree().process_frame
	checa(partidas == ['Ana', 'Ana'] and beto.seen.keys() == [perto], 'quem sai do jogo sai da vista')
	beto.queue_free()
	campo.killMonster()
	await get_tree().process_frame
	checa(campo.area._placed.is_empty() and campo.area._blocks.is_empty(), 'e não sobra nada na área')


## Muita gente andando ao acaso: o que cada um sabe é o que está no servidor.
func _passeio() -> void:
	print('== O passeio ==')
	seed(4)
	var todos: Array[PlayerServer] = []
	for i in 12: todos.append(_jogador(campo, 'P%d' % i, campo.randomFreeCell()))
	var vermes := campo.areaMonster(0, 0, LADO - 1, LADO - 1, VERME, 60)
	for mob in vermes: mob.status.stats[MobStatus.Stat.SPEED] = 20
	var erros := PackedStringArray()
	var comparacoes := 0
	for volta in 150:
		for p in todos:
			if randi() % 100 == 0: p.warp('campo', 0, 0)
			for i in 3: _andar(p, (p.cell + Vector2i(randi_range(-1, 1), randi_range(-1, 1))).clampi(0, LADO - 1))
		if randi() % 8 == 0 and vermes.size() > 30: vermes.pick_random().takeDamage(todos[0], 999999)
		vermes = vermes.filter(func(m: Variant) -> bool: return is_instance_valid(m) and not (m as Mob).isDead())
		await get_tree().process_frame
		vermes = vermes.filter(func(m: Variant) -> bool: return is_instance_valid(m))
		for p in todos:
			var v := _vista(p)
			comparacoes += 1
			for mob: Mob in campo.mobs.values():
				var d := (MapArea.blockOf(mob.cell) - MapArea.blockOf(p.cell)).abs()
				var dentro := d.x <= MapArea.REACH.x and d.y <= MapArea.REACH.y
				var fora := d.x > MapArea.REACH.x + MapArea.KEEP or d.y > MapArea.REACH.y + MapArea.KEEP
				if dentro and mob.id not in v.mobs: erros.append('%s não vê o %d' % [p.name, mob.id])
				if fora and mob.id in v.mobs: erros.append('%s ainda vê o %d' % [p.name, mob.id])
				if mob.id in v.mobs and mob.isWalking() and v.mobs[mob.id].path.back() != mob.destination(): erros.append('o %d vai a outro lugar' % mob.id)
			if v.mobs.size() != campo.mobList(p).size(): erros.append('%s vê um que não existe' % p.name)
			for outro in todos:
				if outro.playerName in v.players and v.players[outro.playerName].cell != outro.cell: erros.append('%s vê %s no tile errado' % [p.name, outro.name])
				if outro != p and Map.distance(p.cell, outro.cell) <= Map.AREA_SIZE and outro.playerName not in v.players: erros.append('%s não vê %s' % [p.name, outro.name])
	checa(erros.is_empty(), 'em %d comparações, cada um vê só o que está perto, como está %s' % [comparacoes, erros.slice(0, 5)])
	for p in todos: p.queue_free()
	campo.killMonster()
	await get_tree().process_frame


# --- O sono -----------------------------------------------------------------

func _sono() -> void:
	print('== O sono ==')
	var vermes := campo.areaMonster(80, 80, 100, 100, VERME, 20)
	vermes.append_array(campo.areaMonster(5, 5, 15, 15, VERME, 20))
	for m in vermes: m.status.stats[MobStatus.Stat.SPEED] = 100 # um passeio lento passa de 13 s
	checa(await ate(func() -> bool: return vermes.all(func(m: Mob) -> bool: return m.isAsleep())), 'no mapa sem jogador, todos dormem')
	var tiles := vermes.map(func(m: Mob) -> Vector2i: return m.cell)
	await segundos(0.5)
	checa(tiles == vermes.map(func(m: Mob) -> Vector2i: return m.cell), 'e ninguém anda')

	var ana := _jogador(campo, 'Ana', Vector2i(90, 90))
	var longe := vermes.slice(20)
	checa(not vermes.slice(0, 20).any(func(m: Mob) -> bool: return m.isAsleep()), 'acordam com a chegada do jogador')
	checa(longe.all(func(m: Mob) -> bool: return m.isAsleep()), 'e os do outro canto, não')
	var sairam := [0]
	campo.mobWalked.connect(func(_id: int, _c: Array[Vector2i]) -> void: sairam[0] += 1)
	await segundos(0.3)
	checa(sairam[0] < 10, 'sem saírem todos juntos (%d)' % sairam[0])
	checa(await ate(func() -> bool: return sairam[0] > 0), 'e passeiam')

	# o que acontece com quem dorme
	var ferido: Mob = longe[0]
	ferido.takeDamage(ana, 1)
	checa(not ferido.isAsleep() and await ate(func() -> bool: return ferido.isAsleep()), 'o golpe acorda, e longe demais ele esquece e dorme de novo')

	# na perseguição, só depois de acabar
	_andar(ana, Vector2i(12, 12))
	var bravo: Mob = longe[1]
	bravo.takeDamage(ana, 1)
	checa(await ate(func() -> bool: return bravo.target == ana), 'ele revida')
	ana.queue_free()
	await get_tree().process_frame
	checa(await ate(func() -> bool: return vermes.all(func(m: Mob) -> bool: return m.isAsleep() and not m.target and not m.isWalking())),
			'quando ela sai do jogo, todos param e dormem')
	campo.killMonster()

	# o de spawn que morre dormindo renasce
	var mapa := Map.new()
	mapa.name = 'vazio'
	mapa.grid = MapGrid.create(Vector2i(20, 20))
	var spawn := MobSpawnNode.new()
	spawn.name = 'spawn'
	spawn.mobClass = VERME
	spawn.position = Vector2(5, 5) * Map.TILE_SIZE
	mapa.add_child(spawn)
	mapas.add_child(mapa)
	var mob: Mob = mapa.mobs.values()[0]
	checa(await ate(func() -> bool: return mob.isAsleep()), 'o mapa que carrega vazio dorme')
	mob.remove()
	checa(mob.isDead() and await ate(func() -> bool: return not mob.isDead(), 8.0), 'quem morre dormindo renasce na hora dele')
	checa(await ate(func() -> bool: return mob.isAsleep()), 'e dorme de novo')

	# com o jogador parado, ninguém dorme na borda da tela (a borda juntava os monstros)
	var largo := Map.new()
	largo.name = 'largo'
	largo.grid = MapGrid.create(Vector2i(LADO, LADO))
	var todos := MobSpawnNode.new()
	todos.name = 'todos'
	todos.mobClass = VERME
	todos.amount = 60
	largo.add_child(todos)
	mapas.add_child(largo)
	var lia := _jogador(largo, 'Lia', Vector2i(60, 60))
	var soltos: Array = largo.mobs.values()
	for m: Mob in soltos: m.status.stats[MobStatus.Stat.SPEED] = 100
	await segundos(8.0)
	var dormem := soltos.filter(func(m: Mob) -> bool: return m.isAsleep())
	checa(not dormem.is_empty() and dormem.all(func(m: Mob) -> bool: return not largo.area.isAwakeZone(m.cell)),
			'parado, quem dorme está longe da tela (%d de %d dormem)' % [dormem.size(), soltos.size()])
	lia.queue_free()


# --- Ajudas -----------------------------------------------------------------

func segundos(s: float) -> void:
	await get_tree().create_timer(s).timeout


func ate(condicao: Callable, limite := 15.0) -> bool:
	var fim := Time.get_ticks_msec() + int(limite * 1000)
	while not condicao.call():
		if Time.get_ticks_msec() > fim: return false
		await get_tree().process_frame
	return true


func checa(ok: bool, oQue: String) -> void:
	verificacoes += 1
	print_rich(('  [color=green]ok[/color]  ' if ok else '  [color=red]FALHOU[/color]  ') + oQue)
	if not ok: falhas.append(oQue)
