extends Node
## Faz o papel do servidor para os monstros de um mapa, enquanto o gdMana não
## tem monstros. Lê os spawns do eAthena (o _mobs.txt do mapa) e, do mobs.tsv,
## os dados de cada classe. Cria um TmwMob por monstro, num tile sorteado na
## área do spawn (como o mob_spawn do tmwa), com o estado de combate dele
## (StatusMonstro: atributos com as mutações sorteadas e a vida), e faz o
## passeio aleatório do tmwa (mob_randomwalk): de 3 a 6 s depois de chegar, o
## monstro sorteia um tile a até 12 tiles de distância e vai até lá pelo
## caminho "fácil" do path_search (diagonal primeiro, depois reto, e desiste se
## bater numa parede). Monstro sem o bit CAN_MOVE no modo (ex.: Colmeia e Flor)
## fica parado.
##
## O jogador ataca pelo atacar() (o pc_attack do eAthena, com o ataque
## contínuo): um golpe a cada adelay enquanto ele está no alcance, com o dano da
## Batalha. A cada golpe, o sinal golpe (a deixa do cliente para a animação e o
## número). O monstro sem vida morre (sinal morreu): dá a exp a quem causou o
## dano (pelo dano de cada um), sorteia os drops (direto no inventário de quem
## mais causou dano: ainda não há item no chão), deixa o corpo no chão (como o
## ManaVerse) e renasce noutro tile da área do spawn, com mutações novas.
##
## Ainda não revida, não persegue o jogador e não ataca sozinho (o agressivo).

## Um golpe do [param jogador] no [param mob] (até o que errou, com dano 0): o
## clif_damage do eAthena, a deixa do cliente.
signal golpe(jogador: PlayerServer, mob: TmwMob, dano: int, tipo: Batalha.Golpe)
## O [param mob] morreu. Ele fica escondido até renascer (no mesmo nó).
signal morreu(mob: TmwMob)

const MOB_DB := 'res://server/npcsTmwBr/mobs.tsv'
## Bit do modo (mob_db) de quem anda.
const MODE_CAN_MOVE := 1
## Bit do modo de quem ataca o jogador que chega perto.
const MODE_AGGRESSIVE := 4
## Distância máxima do passeio, em tiles (o d do mob_randomwalk).
const RAIO := 12
## Sorteios de destino antes de desistir até a próxima vez.
const TENTATIVAS := 20
## Espera depois de chegar: 3 s mais até 3 s sorteados.
const ESPERA := 3.0
const ESPERA_SORTEADA := 3.0
## O renascimento mais cedo, depois da morte (o mob_setdelayspawn: 5 s).
const RENASCER_MIN := 5.0
## O primeiro passeio de quem renasce (o next_walktime do mob_spawn: 5 s e
## até 50 ms).
const PRIMEIRO_PASSEIO := 5.0
## O bônus de exp de quando vários jogadores batem no mesmo monstro, pelo
## número deles (o damage_bonus_factor do mob.c; até 6).
const BONUS_GRUPO: Array[float] = [1.0, 1.0, 2.0, 2.5, 2.75, 2.9, 3.0]
## O pedido de ataque no meio da espera do golpe anterior espera por ela, se
## ela termina em menos disso (em segundos, como o pc_attack). Senão, golpeia na hora.
const ESPERA_MAX_GOLPE := 2.0

## Os monstros criados (os vivos e os que esperam para renascer).
var monstros: Array[TmwMob] = []
## O estado de combate de cada monstro.
var status: Dictionary[TmwMob, StatusMonstro] = {}
## O mapa do servidor dos monstros (o Map do gdMana): só ganha exp quem está nele.
var mapaServidor: Map

## classe → os dados dela no mob_db (StatusMonstro.lerClasse)
var _classes: Dictionary[int, Dictionary] = {}
## monstro → hora (em segundos) do próximo passeio (só os vivos que andam)
var _proximoPasseio: Dictionary[TmwMob, float] = {}
## monstro → o spawn dele (do _lerSpawns), a hora em que nasceu e a hora em que renasce
var _spawnDe: Dictionary[TmwMob, Dictionary] = {}
var _nasceuEm: Dictionary[TmwMob, float] = {}
var _renasceEm: Dictionary[TmwMob, float] = {}
## jogador → o ataque contínuo dele (o attacktimer do eAthena): {alvo: TmwMob,
## quando: hora do próximo golpe}
var _ataques: Dictionary[PlayerServer, Dictionary] = {}
## jogador → a hora em que ele pode golpear de novo (o attackabletime)
var _podeGolpear: Dictionary[PlayerServer, float] = {}
var _mapa: TmxMap


## Cria os monstros dos spawns de [param mobsTxt] em [param mapa]. Devolve quantos.
func iniciar(mapa: TmxMap, mobsTxt: String) -> int:
	_mapa = mapa
	_lerMobDb()
	for spawn in _lerSpawns(mobsTxt):
		var classe: int = spawn['classe']
		if not _classes.has(classe):
			push_warning('servidorMonstros: classe %d não está no mob_db' % classe)
			continue
		for i in spawn['quantidade']:
			var mob := TmwMob.new()
			mob.monster = classe
			if not mob.hasSprite():
				push_warning('servidorMonstros: classe %d sem sprite no monsters.xml' % classe)
				mob.free()
				break
			mob.name = '%s_%d' % [spawn['nome'].validate_node_name(), monstros.size()]
			_mapa.addBeing(mob)
			monstros.append(mob)
			_spawnDe[mob] = spawn
			# no tmwa, o primeiro passeio é 5 s depois do spawn; aqui é
			# sorteado, para eles não saírem todos juntos
			_nascer(mob, randf_range(0.0, 6.0))
	return monstros.size()


## O mob_spawn: o [param mob] nasce (ou renasce) num tile sorteado da área do
## spawn dele, com um StatusMonstro novo (mutações novas e vida cheia). O
## primeiro passeio é [param primeiroPasseio] segundos depois.
func _nascer(mob: TmwMob, primeiroPasseio: float) -> void:
	var st := StatusMonstro.new(_classes[mob.monster])
	status[mob] = st
	# a velocidade é a do monstro, que a mutação pode mudar
	mob.speed = _mapa.tileSize.x * 1000.0 / maxi(st.speed, 1)
	mob.position = _mapa.cellCenter(_sortearTile(_spawnDe[mob]['area']))
	mob.stop()
	mob.visible = true
	var agora := _agora()
	_nasceuEm[mob] = agora
	if st.mode & MODE_CAN_MOVE:
		_proximoPasseio[mob] = agora + primeiroPasseio


## Se o [param mob] está morto (esperando para renascer).
func morto(mob: TmwMob) -> bool:
	return mob in _renasceEm


func _process(_delta: float) -> void:
	var agora := _agora()
	for mob in _proximoPasseio:
		if agora >= _proximoPasseio[mob] and not mob.isWalking():
			_proximoPasseio[mob] = agora + ESPERA + randf() * ESPERA_SORTEADA + _passear(mob)
	for p in _ataques.keys():
		if p in _ataques and agora >= _ataques[p]['quando']:
			_golpear(p)
	for mob in _renasceEm.keys():
		if agora >= _renasceEm[mob]:
			_renasceEm.erase(mob)
			_nascer(mob, PRIMEIRO_PASSEIO + randf() * 0.05)


# --- Ataque do jogador -------------------------------------------------------

## O pc_attack do eAthena, com o ataque contínuo: o [param p] passa a golpear o
## [param mob] a cada adelay, enquanto estiver no alcance. Se ele sai do
## alcance, o ataque para (como lá), e quem pede de novo é o cliente, ao chegar
## perto. Trocar de alvo troca o ataque.
func atacar(p: PlayerServer, mob: TmwMob) -> void:
	if not status.has(mob) or morto(mob) or p.isDead():
		return
	var agora := _agora()
	var falta: float = _podeGolpear.get(p, 0.0) - agora
	_ataques[p] = {'alvo': mob, 'quando': agora + falta if falta > 0.0 and falta < ESPERA_MAX_GOLPE else agora}
	if _ataques[p]['quando'] <= agora:
		_golpear(p)


## O pc_stopattack: o [param p] para de atacar.
func pararAtaque(p: PlayerServer) -> void:
	_ataques.erase(p)


## O alvo do ataque contínuo do [param p] (null = não está atacando).
func alvoDe(p: PlayerServer) -> TmwMob:
	return _ataques[p]['alvo'] if p in _ataques else null


## O pc_attack_timer: um golpe do [param p] no alvo dele, se ainda dá.
func _golpear(p: PlayerServer) -> void:
	var mob: TmwMob = _ataques[p]['alvo']
	if not is_instance_valid(p) or not is_instance_valid(mob) or morto(mob) or p.isDead() \
			or (mapaServidor and p.get_parent() != mapaServidor):
		_ataques.erase(p)
		return
	var agora := _agora()
	var tileMob := _mapa.cellAt(mob.position)
	var d := (tileMob - p.cell).abs()
	var distancia := maxi(d.x, d.y)
	# o servidor aceita um tile a mais que o alcance, menos com arco
	var alcance := p.attackRange + (0 if p.weaponType == Batalha.ARCO else 1)
	if distancia > alcance:
		_ataques.erase(p)
		return
	var adelay := p.adelay / 1000.0
	if distancia >= 2 and _caminhoFacil(p.cell, tileMob).is_empty():
		# parede no meio (o battle_check_range): tenta de novo no próximo golpe
		_podeGolpear[p] = agora + adelay
		_ataques[p]['quando'] = _podeGolpear[p]
		return
	if p.weaponType == Batalha.ARCO and not _gastarFlecha(p):
		_ataques.erase(p)
		return
	var st := status[mob]
	var r := Batalha.ataqueDoJogador(p, st, distancia)
	_podeGolpear[p] = agora + adelay
	_ataques[p]['quando'] = _podeGolpear[p]
	golpe.emit(p, mob, r['dano'], r['golpe'])
	_danificar(mob, p, r['dano'])


## O arco precisa da flecha equipada (o equip_index[10]), e cada tiro gasta uma
## (o arrow_decrement do TMW-BR). Sem flecha, não atira (o clif_arrow_fail).
func _gastarFlecha(p: PlayerServer) -> bool:
	var flecha: int = p.equipment.get(ItemRes.Loc.ARROW, 0)
	if not flecha:
		p.debugVar('%s: sem flechas.' % p.playerName)
		return false
	p.delItem(flecha, 1)
	return true


# --- Dano, morte e renascimento ------------------------------------------------

## O mob_damage do eAthena: o [param mob] leva [param dano] do [param p]. O
## dano que passa da vida não conta para a exp. Sem vida, ele morre.
func _danificar(mob: TmwMob, p: PlayerServer, dano: int) -> void:
	var st := status[mob]
	# o mob_stop_walking(md, 3): termina o passo e fica parado pelo dmotion
	mob.stopAtNextTile()
	if mob in _proximoPasseio:
		_proximoPasseio[mob] = maxf(_proximoPasseio[mob], _agora() + st.dmotion / 1000.0)
	dano = mini(dano, st.hp)
	st.danos[p] = st.danos.get(p, 0) + dano
	st.hp -= dano
	if st.hp <= 0:
		_morrer(mob, p)


## A parte da morte do mob_damage: a exp, os drops, o corpo e a hora de renascer.
func _morrer(mob: TmwMob, matador: PlayerServer) -> void:
	var st := status[mob]
	var mvp := _darExp(st, matador)
	_sortearDrops(st, mvp)
	for p in _ataques.keys():
		if _ataques[p]['alvo'] == mob:
			_ataques.erase(p)
	_proximoPasseio.erase(mob)
	mob.stop()
	# o corpo é do cliente; o monstro sai do mapa na hora
	var corpo := mob.corpse()
	_mapa.addBeing(corpo)
	get_tree().create_timer(mob.corpseTime(st.speed)).timeout.connect(corpo.queue_free)
	mob.visible = false
	# o mob_setdelayspawn: o mais tarde entre o nascimento + delay1, a morte +
	# delay2 e daqui a 5 s
	var agora := _agora()
	var spawn := _spawnDe[mob]
	_renasceEm[mob] = maxf(maxf(_nasceuEm[mob] + spawn['delay1'] / 1000.0, agora + spawn['delay2'] / 1000.0), agora + RENASCER_MIN)
	morreu.emit(mob)


@warning_ignore_start("integer_division")
## A exp do mob_damage (a fórmula do Fate, do TMW): cada jogador do mapa ganha
## pela parte da vida que tirou (256 = toda), com o bônus de grupo, e no máximo
## o dobro. Devolve quem causou mais dano (o mvp_sd; sem ninguém no mapa, o
## [param matador]), que é quem fica com os drops.
func _darExp(st: StatusMonstro, matador: PlayerServer) -> PlayerServer:
	var validos: Array[PlayerServer] = []
	for p in st.danos:
		if is_instance_valid(p):
			validos.append(p)
	var mvp := matador
	var mvpDano := 0
	for p in validos:
		if _noMapa(p) and not p.isDead() and st.danos[p] > mvpDano:
			mvp = p
			mvpDano = st.danos[p]
	for p in validos:
		if not _noMapa(p):
			continue
		var per := float(st.danos[p]) * 256 / st.maxHp
		per *= BONUS_GRUPO[mini(validos.size(), BONUS_GRUPO.size() - 1)]
		per = clampf(per, 1, 512)
		var base := maxi(int(((st.baseExp * st.xpBonus) >> 10) * per / 256), 1)
		var job := maxi(int(st.jobExp * per / 256), 1)
		p.getExp(base, job)
	return mvp
@warning_ignore_restore("integer_division")


## O sorteio dos drops do mob_damage: cada um sai com a chance dele (em
## centésimos de %). No original, o item cai no chão (meio segundo depois), e
## quem mais causou dano pega primeiro. Aqui, vai direto para o inventário
## dele. Item que não está no items.tsv só é avisado.
func _sortearDrops(st: StatusMonstro, dono: PlayerServer) -> void:
	for drop in st.drops:
		if drop[1] <= randi() % 10000:
			continue
		if not Registry.itemName(drop[0]):
			print('servidorMonstros: drop %d (do monstro %d) fora do items.tsv' % [drop[0], st.classe])
		elif is_instance_valid(dono):
			dono.addItem(drop[0])


func _noMapa(p: PlayerServer) -> bool:
	return mapaServidor == null or p.get_parent() == mapaServidor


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
## Devolve [{nome, classe, quantidade, area: Rect2i(x, y, xs, ys), delay1,
## delay2}, ...]. Os delays são o tempo do renascimento, em ms: o monstro
## renasce no mínimo delay1 depois de nascer e delay2 depois de morrer.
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
			'delay1': int(dados[2]) if dados.size() > 2 else 0,
			'delay2': int(dados[3]) if dados.size() > 3 else 0,
		})
	return spawns


## Do mobs.tsv (importado como TsvTable, sem os comentários), os dados de cada
## classe que o combate usa (StatusMonstro.COLUNAS).
func _lerMobDb() -> void:
	var tabela := load(MOB_DB) as TsvTable
	if tabela == null:
		push_error('servidorMonstros: tabela de monstros não encontrada (importada como Tabela TSV?): %s' % MOB_DB)
		return
	for coluna in StatusMonstro.COLUNAS:
		if tabela.columnIndex(coluna) < 0:
			push_error('servidorMonstros: a tabela de monstros não tem a coluna %s: %s' % [coluna, MOB_DB])
			return
	for i in tabela.rows.size():
		var dados := StatusMonstro.lerClasse(tabela, i)
		_classes[dados['id']] = dados


## O que o jogador vê ao selecionar o monstro (o "investigar"): o nome e os
## números de combate dele (com as mutações).
func descrever(mob: TmwMob) -> String:
	var texto := '%s (%d)' % [mob.displayName, mob.monster]
	var st: StatusMonstro = status.get(mob)
	if st == null:
		return texto
	return texto + ' · nível %d · HP %d/%d · ataque %d-%d · defesa %d · %s%s' % [
		st.level, st.hp, st.maxHp, st.atk1, st.atk2, st.def,
		'agressivo' if st.mode & MODE_AGGRESSIVE else 'passivo',
		'' if st.mode & MODE_CAN_MOVE else ', parado']


func _agora() -> float:
	return Time.get_ticks_msec() / 1000.0
