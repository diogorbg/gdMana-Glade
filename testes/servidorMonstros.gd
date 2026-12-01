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
## dano (pelo dano de cada um), sorteia os drops (que caem no chão do Map meio
## segundo depois, com a vez de quem causou mais dano) e renasce noutro tile da
## área do spawn, com mutações novas. O corpo no chão e o sumiço do nó são do
## cliente (a cena, no sinal morreu).
##
## A IA é a do mob_ai_sub_hard do eAthena, pensando a cada 100 ms (ver
## _pensar): o monstro que apanha revida, o agressivo ataca quem chega a menos
## de 9 tiles, e os dois perseguem o alvo (pelo caminho de verdade, o
## TmxMap.findPath) até ele se afastar demais. No alcance, golpeiam a cada
## adelay (sinal golpeNoJogador), e o PlayerServer.takeDamage pode matar o
## jogador. Quem não tem o bit PODE_ATACAR no modo não ataca nunca.

## Um golpe do [param jogador] no [param mob] (até o que errou, com dano 0): o
## clif_damage do eAthena, a deixa do cliente.
signal golpe(jogador: PlayerServer, mob: TmwMob, dano: int, tipo: Batalha.Golpe)
## Um golpe do [param mob] no [param jogador] (até o que errou ou ele desviou,
## com dano 0), já descontado da vida dele: o clif_damage do monstro.
signal golpeNoJogador(mob: TmwMob, jogador: PlayerServer, dano: int, tipo: Batalha.Golpe)
## O [param mob] morreu (o morto() já diz que sim). Quem esconde o nó e põe o
## corpo é o cliente (o servidor não mexe no visual); ele volta a aparecer ao
## renascer (no mesmo nó).
signal morreu(mob: TmwMob)

const MOB_DB := 'res://server/npcsTmwBr/mobs.tsv'
## Bit do modo (mob_db) de quem anda.
const MODE_CAN_MOVE := 1
## Bit do modo de quem ataca o jogador que chega perto.
const MODE_AGGRESSIVE := 4
## Bit do modo de quem ataca (sem ele, nem revida).
const MODE_PODE_ATACAR := 0x80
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
## A IA pensa a cada PENSAR segundos (o MIN_MOBTHINKTIME, 100 ms).
const PENSAR := 0.1
## O agressivo vê o jogador a menos disso, em tiles (o activesearch), e só vai
## atrás de quem ele alcança a até ALCANCE_PROCURA tiles de caminho (o mob_can_reach).
const VISAO := 9
const ALCANCE_PROCURA := 12
## A perseguição: começa em PERSEGUIR tiles (o min_chase), e o revide aumenta
## pela distância até PERSEGUIR_MAX. O revide esquece quem está a REVIDE_MAX
## tiles ou mais.
const PERSEGUIR := 13
const PERSEGUIR_MAX := 26
const REVIDE_MAX := 32
## O agressivo com alvo troca por quem bateu nele com esta chance, em %.
const TROCA_ALVO := 25
## Perseguindo, refaz o caminho até este tempo depois do último (o
## next_walktime + 500 ms do mob_ai_sub_hard).
const REFAZER_CAMINHO := 0.5
## O mob_check_attack: o alvo a esta distância, ou mais, é esquecido.
const ATAQUE_MAX := 13

## O drop cai no chão este tempo depois da morte (os 500 ms do add_timer do
## mob_delay_item_drop), mais 1 ms por drop.
const DROP_ATRASO := 0.5

## Os monstros criados (os vivos e os que esperam para renascer).
var monstros: Array[TmwMob] = []
## O estado de combate de cada monstro.
var status: Dictionary[TmwMob, StatusMonstro] = {}
## O mapa do servidor dos monstros (o Map do gdMana): só ganha exp e só é
## atacado quem está nele, e os drops caem no chão dele (Map.addFloorItem).
## Defina antes do iniciar.
var mapaServidor: Map

## classe → os dados dela no mob_db (StatusMonstro.lerClasse)
var _classes: Dictionary[int, Dictionary] = {}
## monstro → hora (em segundos) do próximo passeio (o next_walktime; só os que andam)
var _proximoPasseio: Dictionary[TmwMob, float] = {}
## monstro → o spawn dele (do _lerSpawns), a hora em que nasceu e a hora em que renasce
var _spawnDe: Dictionary[TmwMob, Dictionary] = {}
var _nasceuEm: Dictionary[TmwMob, float] = {}
var _renasceEm: Dictionary[TmwMob, float] = {}
## jogador → o ataque contínuo dele (o attacktimer do eAthena): {alvo: TmwMob,
## quando: hora do próximo golpe, golpe: o resultado do último (o
## attacktarget_lv; -1 = ainda não golpeou)}
var _ataques: Dictionary[PlayerServer, Dictionary] = {}
## jogador → a hora em que ele pode golpear de novo (o attackabletime)
var _podeGolpear: Dictionary[PlayerServer, float] = {}
var _mapa: TmxMap


## Cria os monstros dos spawns de [param mobsTxt] em [param mapa]. Devolve quantos.
func iniciar(mapa: TmxMap, mobsTxt: String) -> int:
	_mapa = mapa
	if mapaServidor:
		mapaServidor.floorItemRemoved.connect(_itemPego)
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
## spawn dele, com um StatusMonstro novo (mutações novas, vida cheia e sem
## alvo). O primeiro passeio é [param primeiroPasseio] segundos depois.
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
	# os pensamentos espalhados, para não pensarem todos no mesmo quadro
	st.pensarEm = agora + randf() * PENSAR
	if st.mode & MODE_CAN_MOVE:
		_proximoPasseio[mob] = agora + primeiroPasseio


## Se o [param mob] está morto (esperando para renascer).
func morto(mob: TmwMob) -> bool:
	return mob in _renasceEm


func _process(_delta: float) -> void:
	var agora := _agora()
	for mob in monstros:
		if morto(mob):
			continue
		var st := status[mob]
		if st.atacando and agora >= st.proximoGolpe:
			_golpeDoMonstro(mob, st)
		if agora >= st.pensarEm:
			st.pensarEm = agora + PENSAR
			_pensar(mob, st)
	for p in _ataques.keys():
		if p in _ataques and agora >= _ataques[p]['quando']:
			_golpear(p)
	for mob in _renasceEm.keys():
		if agora >= _renasceEm[mob]:
			_renasceEm.erase(mob)
			_nascer(mob, PRIMEIRO_PASSEIO + randf() * 0.05)


# --- IA do monstro -------------------------------------------------------------

## O mob_ai_sub_hard do eAthena (sem habilidades, lacaios, saque nem os
## monstros que chamam os outros): a cada PENSAR, o [param mob] escolhe o alvo
## (quem bateu nele, ou, se é agressivo, um jogador que ele vê), persegue até
## o alcance e começa a atacar (os golpes são do _golpeDoMonstro). Sem alvo,
## passeia.
func _pensar(mob: TmwMob, st: StatusMonstro) -> void:
	var agora := _agora()
	if not st.mode & MODE_PODE_ATACAR:
		st.alvo = null
	_revidar(mob, st)
	if not st.alvo and st.mode & MODE_AGGRESSIVE:
		_procurar(mob, st)
	if st.alvo:
		_seguirAlvo(mob, st)
		return
	# o passeio, de quem anda e não está segurado pelo dmotion
	if st.mode & MODE_CAN_MOVE and agora >= st.podeAndarEm and agora >= _proximoPasseio.get(mob, INF) \
			and not mob.isWalking():
		_proximoPasseio[mob] = agora + ESPERA + randf() * ESPERA_SORTEADA + _passear(mob)


## O revide (o attacked_id): quem bateu no [param mob] vira o alvo, se ele não
## tem outro (o agressivo troca com TROCA_ALVO% de chance), e a perseguição vai
## até a distância dele mais PERSEGUIR (no máximo PERSEGUIR_MAX).
func _revidar(mob: TmwMob, st: StatusMonstro) -> void:
	if not st.mode or not st.atacadoPor:
		return
	if st.alvo and not (st.mode & MODE_AGGRESSIVE and randi() % 100 < TROCA_ALVO):
		return
	var p := st.atacadoPor
	st.atacadoPor = null
	if not _atacavel(p):
		return
	var d := _distancia(mob, p)
	if d >= REVIDE_MAX:
		return
	st.alvo = p
	st.revide = true
	st.perseguir = mini(d + PERSEGUIR, PERSEGUIR_MAX)


## O mob_ai_sub_hard_activesearch: o agressivo escolhe, com chances iguais, um
## dos jogadores do mapa que ele vê (a menos de VISAO tiles) e alcança.
func _procurar(mob: TmwMob, st: StatusMonstro) -> void:
	var vistos := 0
	for p in _jogadores():
		if not _atacavel(p) or _distancia(mob, p) >= VISAO or not _podeAlcancar(mob, p, ALCANCE_PROCURA):
			continue
		vistos += 1
		# o sorteio de lá: o n-ésimo fica com chance 1/n
		@warning_ignore("integer_division")
		if randi() % 1000 < 1000 / vistos:
			st.alvo = p
			st.revide = false
			st.perseguir = PERSEGUIR


## A parte do mob_ai_sub_hard com alvo: longe demais, esquece; fora do alcance,
## persegue (quem anda) ou esquece (quem não anda); no alcance, para e ataca.
func _seguirAlvo(mob: TmwMob, st: StatusMonstro) -> void:
	var agora := _agora()
	var p := st.alvo
	var d := _distancia(mob, p) if _noMapa(p) else 0
	if not _noMapa(p) or d >= st.perseguir:
		_soltarAlvo(mob, st)
		return
	if not _alcanca(_mapa.cellAt(mob.position), p.cell, st.attackRange):
		if not st.mode & MODE_CAN_MOVE:
			_soltarAlvo(mob, st)
			return
		if agora < st.podeAndarEm:
			return
		# já está a caminho: não refaz enquanto o destino está perto do alvo, nem
		# depois do REFAZER_CAMINHO (assim mesmo no original)
		if mob.isWalking() and not st.atacando and (agora > _proximoPasseio.get(mob, 0.0) \
				or Map.distance(_mapa.cellAt(mob.destination()), p.cell) < 2):
			return
		if not _podeAlcancar(mob, p, maxi(st.perseguir, PERSEGUIR)):
			_soltarAlvo(mob, st)
			return
		_proximoPasseio[mob] = agora + REFAZER_CAMINHO
		_perseguir(mob, p)
		return
	if mob.isWalking():
		mob.stopAtNextTile()
	if not st.atacando:
		_comecarAtaque(st)


## O mob_unlocktarget: esquece o alvo e volta a passear daqui a 3 a 6 s.
func _soltarAlvo(mob: TmwMob, st: StatusMonstro) -> void:
	st.alvo = null
	st.revide = false
	st.atacando = false
	if mob in _proximoPasseio:
		_proximoPasseio[mob] = _agora() + ESPERA + randf() * ESPERA_SORTEADA


## O passo da perseguição do mob_ai_sub_hard: vai até o tile vizinho do alvo
## do lado de cá; não dando, até um tile sorteado em volta dele (até 5
## tentativas ao todo); e, sem caminho nenhum, recua 2 tiles.
func _perseguir(mob: TmwMob, p: PlayerServer) -> void:
	var de := _mapa.cellAt(mob.position)
	var d := Vector2i.ZERO
	for i in 5:
		if i == 0:
			d = p.cell - de
			d -= d.sign()
		else:
			d = p.cell - de + Vector2i(randi() % 3 - 1, randi() % 3 - 1)
		if _andarAte(mob, de + d):
			return
	_andarAte(mob, de - d.sign() * 2)


## O mob_walktoxy (com o caminho de verdade): anda até [param para], se há
## caminho. Devolve se andou.
func _andarAte(mob: TmwMob, para: Vector2i) -> bool:
	var de := _mapa.cellAt(mob.position)
	if para == de or not _livre(para):
		return false
	var caminho := _caminho(de, para)
	if caminho.is_empty():
		return false
	var pontos := PackedVector2Array()
	for cell in caminho:
		pontos.append(_mapa.cellCenter(cell))
	mob.walk(pontos)
	return true


## O mob_changestate(MS_ATTACK): o primeiro golpe espera o anterior, se ele
## termina em menos de ESPERA_MAX_GOLPE; senão, o do revide espera o amotion
## (o tempo do golpe), e o do agressivo é na hora.
func _comecarAtaque(st: StatusMonstro) -> void:
	var agora := _agora()
	var falta := st.podeGolpearEm - agora
	if falta <= 0.0 or falta >= ESPERA_MAX_GOLPE:
		st.podeGolpearEm = agora + (st.amotion / 1000.0 if st.revide else 0.001)
	st.atacando = true
	st.proximoGolpe = st.podeGolpearEm


## O mob_attack (com o mob_check_attack): um golpe do [param mob] no alvo, se
## ainda dá. O alvo morto, invencível, fora do mapa ou a ATAQUE_MAX tiles é
## esquecido; fora do alcance (um tile a mais, para quem anda), o ataque para
## e a IA volta a perseguir.
func _golpeDoMonstro(mob: TmwMob, st: StatusMonstro) -> void:
	st.atacando = false
	var p := st.alvo
	if not p or not st.mode & MODE_PODE_ATACAR or not _atacavel(p) or _distancia(mob, p) >= ATAQUE_MAX:
		st.alvo = null
		return
	var tile := _mapa.cellAt(mob.position)
	var distancia := Map.distance(tile, p.cell)
	if distancia > st.attackRange + (1 if st.mode & MODE_CAN_MOVE else 0):
		return
	var agora := _agora()
	st.podeGolpearEm = agora + st.adelay / 1000.0
	st.proximoGolpe = st.podeGolpearEm
	st.atacando = true
	# parede no meio (o battle_check_range do battle_weapon_attack): não golpeia,
	# mas continua tentando
	if distancia >= 2 and not _semObstaculo(tile, p.cell):
		return
	var r := Batalha.ataqueDoMonstro(st, p, _outrosNoJogador(p, mob))
	st.ultimoGolpe = r['golpe']
	golpeNoJogador.emit(mob, p, r['dano'], r['golpe'])
	p.takeDamage(r['dano'])


## Se o monstro pode atacar [param p] (o que o mob_target e o
## mob_check_attack conferem): no mapa, vivo e sem a invencibilidade da chegada.
func _atacavel(p: PlayerServer) -> bool:
	return is_instance_valid(p) and _noMapa(p) and not p.isDead() and not p.isInvincible()


## O mob_can_reach: [param p] está a até [param alcance] tiles e há caminho até
## ele (ou até um tile vizinho dele).
func _podeAlcancar(mob: TmwMob, p: PlayerServer, alcance: int) -> bool:
	var de := _mapa.cellAt(mob.position)
	if alcance > 0 and Map.distance(de, p.cell) > alcance:
		return false
	if de == p.cell or not _caminho(de, p.cell).is_empty():
		return true
	for y in range(-1, 2):
		for x in range(-1, 2):
			var vizinho := p.cell + Vector2i(x, y)
			if vizinho == de or (_livre(vizinho) and not _caminho(de, vizinho).is_empty()):
				return true
	return false


## O battle_check_range: [param para] está a até [param alcance] tiles de
## [param de] e, a 2 ou mais, sem parede no meio (o _semObstaculo).
func _alcanca(de: Vector2i, para: Vector2i, alcance: int) -> bool:
	var d := Map.distance(de, para)
	if d > alcance:
		return false
	return d < 2 or _semObstaculo(de, para)


## O teste de parede no meio do battle_check_range (para 2 tiles ou mais): o
## caminho fácil de [param de] até [param para] ou, sem ele, o de um tile ao
## lado de cada um (um passo de [param de] para o alvo até um passo antes de
## [param para]), que deixa golpear em volta da quina da parede.
## Assim mesmo no eAthena do TMW-BR: o passo sai da distância sem o sinal (o
## abs), então vai sempre para +x e +y a partir de [param de] (e para -x e -y a
## partir de [param para]), e só ajuda quem golpeia para baixo e para a direita.
## O tmwa corrigiu o sinal.
func _semObstaculo(de: Vector2i, para: Vector2i) -> bool:
	if not _caminhoFacil(de, para).is_empty():
		return true
	var passo := (para - de).abs().sign()
	return not _caminhoFacil(de + passo, para - passo).is_empty()


## O caminho de verdade (o path_search sem o "fácil"), pelo findPath do mapa.
## Vazio = não chega em [param para].
func _caminho(de: Vector2i, para: Vector2i) -> Array[Vector2i]:
	var caminho := _mapa.findPath(de, para)
	if caminho.is_empty() or caminho[-1] != para:
		return []
	caminho.remove_at(0)  # o tile em que ele já está
	return caminho


## Os jogadores do mapa do servidor.
func _jogadores() -> Array[PlayerServer]:
	var lista: Array[PlayerServer] = []
	if mapaServidor:
		for node in mapaServidor.get_children():
			if node is PlayerServer:
				lista.append(node)
	return lista


## A distância (a maior entre x e y, em tiles) do [param mob] ao [param p].
func _distancia(mob: TmwMob, p: PlayerServer) -> int:
	return Map.distance(_mapa.cellAt(mob.position), p.cell)


# --- Ataque do jogador -------------------------------------------------------

## O pc_attack do eAthena, com o ataque contínuo: o [param p] passa a golpear o
## [param mob] a cada adelay, enquanto estiver no alcance. Se ele sai do
## alcance, o ataque para (como lá), e quem pede de novo é o cliente, ao chegar
## perto. Trocar de alvo troca o ataque. Atacar acaba a invencibilidade (o
## clif_parse_ActionRequest).
func atacar(p: PlayerServer, mob: TmwMob) -> void:
	if not status.has(mob) or morto(mob) or p.isDead():
		return
	p.endInvincible()
	var agora := _agora()
	var falta: float = _podeGolpear.get(p, 0.0) - agora
	_ataques[p] = {'alvo': mob, 'quando': agora + falta if falta > 0.0 and falta < ESPERA_MAX_GOLPE else agora, 'golpe': -1}
	if _ataques[p]['quando'] <= agora:
		_golpear(p)


## O pc_stopattack: o [param p] para de atacar.
func pararAtaque(p: PlayerServer) -> void:
	_ataques.erase(p)


## Pegar um item do chão para o ataque (o pc_stopattack do pc_takeitem; sinal
## Map.floorItemRemoved, com quem pegou).
func _itemPego(_floorId: int, quem: PlayerServer) -> void:
	if quem:
		pararAtaque(quem)


## O alvo do ataque contínuo do [param p] (null = não está atacando).
func alvoDe(p: PlayerServer) -> TmwMob:
	return _ataques[p]['alvo'] if p in _ataques else null


## O pc_attack_timer: um golpe do [param p] no alvo dele, se ainda dá.
func _golpear(p: PlayerServer) -> void:
	var mob: TmwMob = _ataques[p]['alvo']
	if not is_instance_valid(p) or not is_instance_valid(mob) or morto(mob) or p.isDead() \
			or not _noMapa(p):
		_ataques.erase(p)
		return
	var agora := _agora()
	var tileMob := _mapa.cellAt(mob.position)
	var distancia := Map.distance(tileMob, p.cell)
	# o servidor aceita um tile a mais que o alcance, menos com arco
	var alcance := p.attackRange + (0 if p.weaponType == Batalha.ARCO else 1)
	if distancia > alcance:
		_ataques.erase(p)
		return
	var adelay := p.adelay / 1000.0
	if distancia >= 2 and not _semObstaculo(p.cell, tileMob):
		# parede no meio (o battle_check_range): tenta de novo no próximo golpe
		_podeGolpear[p] = agora + adelay
		_ataques[p]['quando'] = _podeGolpear[p]
		return
	if p.weaponType == Batalha.ARCO and not _gastarFlecha(p):
		_ataques.erase(p)
		return
	var st := status[mob]
	var r := Batalha.ataqueDoJogador(p, st, distancia, _outrosNoMonstro(mob, p))
	_podeGolpear[p] = agora + adelay
	_ataques[p]['quando'] = _podeGolpear[p]
	_ataques[p]['golpe'] = r['golpe']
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


## Os outros jogadores que atacam o [param mob] além do [param p] (o
## mob_counttargeted), para a penalidade de quem apanha de muitos:
## [para a esquiva, para a defesa] (Batalha.CONTA_ESQUIVA e CONTA_DEFESA).
func _outrosNoMonstro(mob: TmwMob, p: PlayerServer) -> Array[int]:
	var conta: Array[int] = [0, 0]
	for outro in _ataques:
		if outro != p and _ataques[outro]['alvo'] == mob:
			_contar(conta, _ataques[outro]['golpe'])
	return conta


## Os outros monstros que atacam o [param p] além do [param mob] (o
## pc_counttargeted), como no _outrosNoMonstro.
func _outrosNoJogador(p: PlayerServer, mob: TmwMob) -> Array[int]:
	var conta: Array[int] = [0, 0]
	for outro in monstros:
		var st := status[outro]
		if outro != mob and not morto(outro) and st.alvo == p and st.atacando:
			_contar(conta, st.ultimoGolpe)
	return conta


static func _contar(conta: Array[int], ultimo: int) -> void:
	if ultimo in Batalha.CONTA_ESQUIVA:
		conta[0] += 1
	if ultimo in Batalha.CONTA_DEFESA:
		conta[1] += 1


# --- Dano, morte e renascimento ------------------------------------------------

## O mob_damage do eAthena: o [param mob] leva [param dano] do [param p], que
## a IA vai ver (o attacked_id, ver _revidar). O dano que passa da vida não
## conta para a exp. Sem vida, ele morre.
func _danificar(mob: TmwMob, p: PlayerServer, dano: int) -> void:
	var st := status[mob]
	# o mob_stop_walking(md, 3): termina o passo e fica parado pelo dmotion
	mob.stopAtNextTile()
	var agora := _agora()
	if st.podeAndarEm < agora:
		st.podeAndarEm = agora + st.dmotion / 1000.0
	dano = mini(dano, st.hp)
	st.danos[p] = st.danos.get(p, 0) + dano
	if not st.atacadoPor:
		st.atacadoPor = p
	st.hp -= dano
	if st.hp <= 0:
		_morrer(mob, p)


## A parte da morte do mob_damage: a exp, os drops, o corpo e a hora de renascer.
func _morrer(mob: TmwMob, matador: PlayerServer) -> void:
	var st := status[mob]
	var donos := _darExp(st, matador)
	_sortearDrops(st, donos, _mapa.cellAt(mob.position))
	for p in _ataques.keys():
		if _ataques[p]['alvo'] == mob:
			_ataques.erase(p)
	st.alvo = null
	st.atacando = false
	_proximoPasseio.erase(mob)
	mob.stop()
	# para o servidor, o monstro sai do mapa na hora (o morto()); o corpo e
	# o sumiço do nó são do cliente (a cena, no sinal morreu), que pode
	# esperar a flecha chegar
	# o mob_setdelayspawn: o mais tarde entre o nascimento + delay1, a morte +
	# delay2 e daqui a 5 s
	var agora := _agora()
	var spawn := _spawnDe[mob]
	_renasceEm[mob] = maxf(maxf(_nasceuEm[mob] + spawn['delay1'] / 1000.0, agora + spawn['delay2'] / 1000.0), agora + RENASCER_MIN)
	morreu.emit(mob)


@warning_ignore_start("integer_division")
## A exp do mob_damage (a fórmula do Fate, do TMW): cada jogador do mapa ganha
## pela parte da vida que tirou (256 = toda), com o bônus de grupo, e no máximo
## o dobro. Devolve os donos dos drops: [o mvp_sd, o second_sd, o third_sd].
## O mvp é quem causou mais dano (sem ninguém no mapa, o [param matador]).
## Assim mesmo no original: o segundo e o terceiro não são os do 2º e do 3º
## maior dano, e sim os que eram o mvp antes de outro passar (na ordem do
## dmglog, que aqui é a do primeiro golpe de cada um).
func _darExp(st: StatusMonstro, matador: PlayerServer) -> Array[PlayerServer]:
	var validos: Array[PlayerServer] = []
	for p in st.danos:
		if is_instance_valid(p):
			validos.append(p)
	var donos: Array[PlayerServer] = [matador, null, null]
	var mvpDano := 0
	for p in validos:
		if _noMapa(p) and not p.isDead() and st.danos[p] > mvpDano:
			donos = [p, donos[0], donos[1]]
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
	return donos
@warning_ignore_restore("integer_division")


## O sorteio dos drops do mob_damage: cada um sai com a chance dele (em
## centésimos de %) e cai no chão do mapaServidor (Map.addFloorItem) em volta do
## [param tile] do monstro DROP_ATRASO depois (o mob_delay_item_drop; o
## item_auto_get do TMW-BR é "no"), com a vez dos [param donos] (ver _darExp).
## Item que não está no items.tsv só é avisado.
func _sortearDrops(st: StatusMonstro, donos: Array[PlayerServer], tile: Vector2i) -> void:
	for i in st.drops.size():
		var drop: Array = st.drops[i]
		if drop[1] <= randi() % 10000:
			continue
		if not Registry.itemName(drop[0]):
			print('servidorMonstros: drop %d (do monstro %d) fora do items.tsv' % [drop[0], st.classe])
			continue
		if mapaServidor:
			get_tree().create_timer(DROP_ATRASO + i / 1000.0).timeout.connect(mapaServidor.addFloorItem.bind(drop[0], 1, tile, donos))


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
	return texto + ' · nível %d · HP %d/%d · ataque %d-%d · defesa %d · %s%s%s' % [
		st.level, st.hp, st.maxHp, st.atk1, st.atk2, st.def,
		'agressivo' if st.mode & MODE_AGGRESSIVE else 'passivo' if st.mode & MODE_PODE_ATACAR else 'não ataca',
		'' if st.mode & MODE_CAN_MOVE else ', parado',
		' · atacando %s' % st.alvo.playerName if st.alvo else '']


func _agora() -> float:
	return Time.get_ticks_msec() / 1000.0
