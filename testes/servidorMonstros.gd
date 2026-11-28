extends Node
## Faz o papel do servidor para os monstros de um mapa, enquanto o gdMana não
## tem monstros. Lê os spawns do eAthena (o _mobs.txt do mapa) e, do mobs.tsv,
## a velocidade e o modo de cada classe. Cria um TmwMob por monstro, num tile
## sorteado na área do spawn (como o mob_spawn do tmwa), e faz o passeio
## aleatório do tmwa (mob_randomwalk): de 3 a 6 s depois de chegar, o monstro
## sorteia um tile a até 12 tiles de distância e vai até lá pelo caminho
## "fácil" do path_search (diagonal primeiro, depois reto, e desiste se bater
## numa parede). Monstro sem o bit CAN_MOVE no modo (ex.: Colmeia e Flor) fica
## parado.
##
## Só anda: sem ataque, sem perseguir o jogador e sem morrer.

const MOB_DB := 'res://server/npcsTmwBr/mobs.tsv'
## Bit do modo (mob_db) de quem anda.
const MODE_CAN_MOVE := 1
## Distância máxima do passeio, em tiles (o d do mob_randomwalk).
const RAIO := 12
## Sorteios de destino antes de desistir até a próxima vez.
const TENTATIVAS := 20
## Espera depois de chegar: 3 s mais até 3 s sorteados.
const ESPERA := 3.0
const ESPERA_SORTEADA := 3.0

## Os monstros criados.
var monstros: Array[TmwMob] = []

## classe → [velocidade (ms por tile), modo], do mob_db
var _classes: Dictionary[int, Array] = {}
## O mob_db e a linha de cada classe nele (para o descrever).
var _tabela: TsvTable
var _linhas: Dictionary[int, int] = {}
## monstro → hora (em segundos) do próximo passeio (só os que andam)
var _proximoPasseio: Dictionary[TmwMob, float] = {}
var _mapa: TmxMap


## Cria os monstros dos spawns de [param mobsTxt] em [param mapa]. Devolve quantos.
func iniciar(mapa: TmxMap, mobsTxt: String) -> int:
	_mapa = mapa
	_lerMobDb()
	var agora := _agora()
	for spawn in _lerSpawns(mobsTxt):
		var classe: int = spawn['classe']
		if not _classes.has(classe):
			push_warning('servidorMonstros: classe %d não está no mob_db' % classe)
			continue
		var velocidade: int = _classes[classe][0]
		var anda: bool = _classes[classe][1] & MODE_CAN_MOVE != 0
		for i in spawn['quantidade']:
			var mob := TmwMob.new()
			mob.monster = classe
			if not mob.hasSprite():
				push_warning('servidorMonstros: classe %d sem sprite no monsters.xml' % classe)
				mob.free()
				break
			mob.name = '%s_%d' % [spawn['nome'].validate_node_name(), monstros.size()]
			mob.speed = _mapa.tileSize.x * 1000.0 / maxi(velocidade, 1)
			mob.position = _mapa.cellCenter(_sortearTile(spawn['area']))
			_mapa.addBeing(mob)
			monstros.append(mob)
			if anda:
				# no tmwa, o primeiro passeio é 5 s depois do spawn; aqui é
				# sorteado, para eles não saírem todos juntos
				_proximoPasseio[mob] = agora + randf_range(0.0, 6.0)
	return monstros.size()


func _process(_delta: float) -> void:
	var agora := _agora()
	for mob in _proximoPasseio:
		if agora >= _proximoPasseio[mob] and not mob.isWalking():
			_proximoPasseio[mob] = agora + ESPERA + randf() * ESPERA_SORTEADA + _passear(mob)


## O mob_randomwalk: tenta TENTATIVAS destinos e anda até o primeiro que tem
## caminho fácil. Devolve o tempo do caminho (0 = não achou).
func _passear(mob: TmwMob) -> float:
	var de := _mapa.cellAt(mob.position)
	for i in TENTATIVAS:
		var para := de + Vector2i(randi_range(-RAIO, RAIO), randi_range(-RAIO, RAIO))
		if not _livre(para):
			continue
		var caminho := _caminhoFacil(de, para)
		if caminho.is_empty():
			continue
		var pontos := PackedVector2Array()
		var tempo := 0.0
		var anterior := de
		for cell in caminho:
			pontos.append(_mapa.cellCenter(cell))
			# na diagonal, o tmwa conta 1,4 vezes o tempo do passo
			tempo += (1.4 if cell.x != anterior.x and cell.y != anterior.y else 1.0) * _mapa.tileSize.x / mob.speed
			anterior = cell
		mob.walk(pontos)
		return tempo
	return 0.0


## O caminho "fácil" do path_search do tmwa: anda na diagonal até alinhar com o
## destino e depois reto. Bateu numa parede, desiste (devolve vazio).
func _caminhoFacil(de: Vector2i, para: Vector2i) -> Array[Vector2i]:
	var caminho: Array[Vector2i] = []
	var passo := Vector2i(-1 if para.x < de.x else 1, -1 if para.y < de.y else 1)
	var cell := de
	while cell != para:
		var proximo := cell
		if cell.x != para.x and cell.y != para.y:
			proximo += passo
		elif cell.x != para.x:
			proximo.x += passo.x
		else:
			proximo.y += passo.y
		if not _podeMover(cell, proximo):
			return []
		caminho.append(proximo)
		cell = proximo
	return caminho


## O can_move do tmwa: os dois tiles livres e, na diagonal, os dois vizinhos
## também (não corta canto de parede).
func _podeMover(de: Vector2i, para: Vector2i) -> bool:
	if not _livre(de) or not _livre(para):
		return false
	if de.x == para.x or de.y == para.y:
		return true
	return _livre(Vector2i(de.x, para.y)) and _livre(Vector2i(para.x, de.y))


func _livre(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, _mapa.mapSize).has_point(cell) and not _mapa.isWall(cell)


## Um tile livre da área do spawn, como o mob_spawn do tmwa: x0 - xs / 2 mais
## um sorteio de 0 a xs (até 50 tentativas). Área (0, 0, _, _) = o mapa todo.
func _sortearTile(area: Rect2i) -> Vector2i:
	var cell := area.position
	for i in 50:
		if area.position == Vector2i.ZERO:
			cell = Vector2i(randi_range(1, _mapa.mapSize.x - 2), randi_range(1, _mapa.mapSize.y - 2))
		else:
			@warning_ignore("integer_division")
			cell = area.position - area.size / 2 + Vector2i(randi_range(0, area.size.x), randi_range(0, area.size.y))
		if _livre(cell):
			break
	return cell


## Os spawns do arquivo, no formato do eAthena:
## mapa.gat,x,y,xs,ys<tab>monster<tab>nome<tab>classe,quantidade,delay1,delay2,evento
## Devolve [{nome, classe, quantidade, area: Rect2i(x, y, xs, ys)}, ...].
func _lerSpawns(path: String) -> Array[Dictionary]:
	var spawns: Array[Dictionary] = []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error('servidorMonstros: arquivo não encontrado: %s' % path)
		return spawns
	while not file.eof_reached():
		var campos := file.get_line().split('\t')
		if campos.size() < 4 or campos[1] != 'monster' or campos[0].begins_with('//'):
			continue
		var pos := campos[0].split(',')
		var dados := campos[3].split(',')
		if pos.size() < 5 or dados.size() < 2:
			push_warning('servidorMonstros: spawn inválido: %s' % '\t'.join(campos))
			continue
		spawns.append({
			'nome': campos[2],
			'classe': int(dados[0]),
			'quantidade': int(dados[1]),
			'area': Rect2i(int(pos[1]), int(pos[2]), int(pos[3]), int(pos[4])),
		})
	return spawns


## Do mobs.tsv (importado como TsvTable, sem os comentários), só o que o
## passeio usa: as colunas id, speed e mode.
func _lerMobDb() -> void:
	var tabela := load(MOB_DB) as TsvTable
	if tabela == null:
		push_error('servidorMonstros: tabela de monstros não encontrada (importada como Tabela TSV?): %s' % MOB_DB)
		return
	var colId := tabela.columnIndex('id')
	var colSpeed := tabela.columnIndex('speed')
	var colMode := tabela.columnIndex('mode')
	if mini(colId, mini(colSpeed, colMode)) < 0:
		push_error('servidorMonstros: a tabela de monstros precisa das colunas id, speed e mode: %s' % MOB_DB)
		return
	_tabela = tabela
	for i in tabela.rows.size():
		var campos := tabela.rows[i]
		_classes[int(campos[colId])] = [int(campos[colSpeed]), int(campos[colMode])]
		_linhas[int(campos[colId])] = i


## O que o jogador vê ao selecionar o monstro (o "investigar"): o nome e alguns
## números do mob_db da classe dele.
func descrever(mob: TmwMob) -> String:
	var texto := '%s (%d)' % [mob.displayName, mob.monster]
	if not _linhas.has(mob.monster):
		return texto
	var i := _linhas[mob.monster]
	var modo := int(_tabela.value(i, 'mode'))
	return texto + ' · nível %s · HP %s · ataque %s-%s · defesa %s · %s%s' % [
		_tabela.value(i, 'level'), _tabela.value(i, 'hp'), _tabela.value(i, 'atk1'),
		_tabela.value(i, 'atk2'), _tabela.value(i, 'def'),
		'agressivo' if modo & 4 else 'passivo', '' if modo & MODE_CAN_MOVE else ', parado']


func _agora() -> float:
	return Time.get_ticks_msec() / 1000.0
