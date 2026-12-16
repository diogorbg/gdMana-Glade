class_name MapArea extends RefCounted
## A área de interesse de um Map: quem vê quem (o AREA do clif_send do eAthena).
## Os seres são os jogadores, os monstros vivos e os itens no chão. Cada um sabe
## quem o vê (viewers), e o jogador, o que ele vê (seen). Ver docs/gdmana.md, "A
## área de interesse".

## O lado do bloco, em tiles: quem vê quem só é refeito quando alguém troca de bloco.
const BLOCK := 8
## Quantos blocos o jogador vê para cada lado do dele: no mínimo 24 x 16 tiles, o
## que cabe na janela padrão (1280 x 720) no zoom 1x.
const REACH := Vector2i(3, 2)
## Quem já é visto só some a tantos blocos a mais: andar em cima da borda de um
## bloco não o faz sumir e aparecer a cada passo.
const KEEP := 1
## O monstro fica acordado a até tantos blocos além do REACH de um jogador: quem
## passeia fora da tela continua entrando nela (docs/combate.md, "O sono").
const AWAKE := 3

## Os seres de cada bloco, e o bloco de cada ser.
var _blocks: Dictionary[Vector2i, Dictionary] = {}
var _placed: Dictionary[Object, Vector2i] = {}
var _players: Array[PlayerServer] = []

static func blockOf(cell: Vector2i) -> Vector2i:
	@warning_ignore("integer_division")
	return cell / BLOCK

static func _isNear(a: Vector2i, b: Vector2i, slack := 0) -> bool:
	var d := (a - b).abs()
	return d.x <= REACH.x + slack and d.y <= REACH.y + slack

## Os jogadores que veem o tile [param cell].
func playersNear(cell: Vector2i) -> Array[PlayerServer]:
	var block := blockOf(cell)
	return _players.filter(func(p: PlayerServer) -> bool: return _isNear(_placed[p], block))

## Algum jogador vê o tile [param cell], ou está a até AWAKE blocos disso.
func isAwakeZone(cell: Vector2i, slack := AWAKE) -> bool:
	var block := blockOf(cell)
	for p in _players:
		if _isNear(_placed[p], block, slack): return true
	return false

## Acorda os monstros na zona acordada do jogador [param p].
func _wakeAround(p: PlayerServer) -> void:
	var block := _placed[p]
	for y in range(block.y - REACH.y - AWAKE, block.y + REACH.y + AWAKE + 1):
		for x in range(block.x - REACH.x - AWAKE, block.x + REACH.x + AWAKE + 1):
			for being: Object in _blocks.get(Vector2i(x, y), {}).keys():
				if being is Mob: (being as Mob).wake()

## O ser nasceu, chegou ou reapareceu noutro tile: todos os que estão perto o
## recebem, até quem já o via. O que o próprio jogador passa a ver não é avisado:
## quem chega recebe tudo no Map.sendMap.
func place(being: Object) -> void:
	var before: Array[PlayerServer] = being.viewers.duplicate()
	_setBlock(being, blockOf(being.cell))
	_updateViewers(being)
	for p in before:
		if being in p.seen: _show(p, being)
	if being is PlayerServer:
		if being not in _players: _players.append(being)
		_updateSeen(being, false)
		_wakeAround(being)

## O ser andou. Ignora quem não está na área (o monstro morto).
func moved(being: Object) -> void:
	if being not in _placed: return
	var block := blockOf(being.cell)
	if block == _placed[being]: return
	_setBlock(being, block)
	_updateViewers(being)
	if being is PlayerServer:
		_updateSeen(being, true)
		_wakeAround(being)

## O ser saiu do mapa. Com [param tell] false, quem o via já soube de outro jeito
## (a morte do monstro).
func remove(being: Object, tell := true) -> void:
	if being not in _placed: return
	for p: PlayerServer in being.viewers.duplicate(): _unsee(p, being, tell)
	if being is PlayerServer:
		for other: Object in being.seen.keys(): _unsee(being, other, false)
		_players.erase(being)
	_setBlock(being, null)

func _setBlock(being: Object, block: Variant) -> void:
	if being in _placed:
		var old := _placed[being]
		_blocks[old].erase(being)
		if _blocks[old].is_empty(): _blocks.erase(old)
		_placed.erase(being)
	if block == null: return
	_placed[being] = block
	_blocks.get_or_add(block, {})[being] = true

func _updateViewers(being: Object) -> void:
	var block := _placed[being]
	for p: PlayerServer in being.viewers.duplicate():
		if not _isNear(_placed[p], block, KEEP): _unsee(p, being, true)
	for p: PlayerServer in _players.duplicate():
		if p != being and being not in p.seen and _isNear(_placed[p], block): _see(p, being, true)

func _updateSeen(p: PlayerServer, tell: bool) -> void:
	var block := _placed[p]
	for being: Object in p.seen.keys():
		if not _isNear(_placed[being], block, KEEP): _unsee(p, being, tell)
	for y in range(block.y - REACH.y, block.y + REACH.y + 1):
		for x in range(block.x - REACH.x, block.x + REACH.x + 1):
			for being: Object in _blocks.get(Vector2i(x, y), {}).keys():
				if being != p and being not in p.seen: _see(p, being, tell)

func _see(p: PlayerServer, being: Object, tell: bool) -> void:
	p.seen[being] = true
	being.viewers.append(p)
	if tell: _show(p, being)

func _unsee(p: PlayerServer, being: Object, tell: bool) -> void:
	p.seen.erase(being)
	being.viewers.erase(p)
	if not tell: return
	if being is Mob: p.world.hideMob(being.id)
	elif being is PlayerServer: p.world.hidePlayer(being.playerName)
	else: p.world.hideFloorItem(being.id)

func _show(p: PlayerServer, being: Object) -> void:
	if being is Mob: p.world.showMob(being.info())
	elif being is PlayerServer: p.world.showPlayer(being.info())
	else: p.world.showFloorItem(being.info())
