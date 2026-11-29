extends Node
## Os itens no chão de um mapa (o flooritem do eAthena), enquanto o gdMana não
## tem: o servidorMonstros solta os drops aqui (soltar, o map_addflooritem), e o
## jogador pega pelo pegar (o clif_parse_TakeItem e o pc_takeitem). Como os
## monstros, cada item é o nó do cliente (TmwFloorItem), que fica no mapa.
##
## O item cai num tile livre sorteado em volta do ponto (3x3, o
## map_searchrandfreecell), fica TEMPO_NO_CHAO segundos e some. Os donos (até 3:
## os do drop do monstro, pelo dano) têm a vez, do battle_athena.conf do TMW-BR:
## até PROTECAO[0] s depois de cair, só o primeiro pega; até PROTECAO[1], o
## segundo também; até PROTECAO[2], o terceiro; depois, qualquer um. O dono fora
## do mapa ou a mais de ZONA_SEGURA tiles não segura o item.

## O [param jogador] pegou [param quantidade] do [param item] (já no inventário).
signal pegou(jogador: PlayerServer, item: int, quantidade: int)
## O [param jogador] tentou pegar o [param item], mas ainda é a vez de outro
## dono (o clif_additem com o flag 6, o "Item belongs to someone else." do ManaVerse).
signal naoPegou(jogador: PlayerServer, item: int)

## O flooritem_lifetime, em segundos.
const TEMPO_NO_CHAO := 120.0
## A vez de cada dono, em segundos depois de cair: o item_first_get_time, e
## somados o item_second_get_time e o item_third_get_time (15, 10 e 5 s).
const PROTECAO: Array[float] = [15.0, 25.0, 30.0]
## O drop_pickup_safety_zone (o padrão do battle.c; o TMW-BR não muda): o dono
## a mais disso, em tiles, não segura o item.
const ZONA_SEGURA := 20

## Os dados do servidor de um item no chão.
class NoChao:
	var item := 0
	var quantidade := 1
	var tile := Vector2i.ZERO
	## Os donos (o first_get_id, o second e o third; null = ninguém) e até
	## quando (em segundos, como o _agora) é a vez de cada um.
	var donos: Array[PlayerServer] = [null, null, null]
	var vezAte: Array[float] = [0.0, 0.0, 0.0]
	var someEm := 0.0

## Os itens no chão, pelo nó do cliente.
var itens: Dictionary[TmwFloorItem, NoChao] = {}
## Quem pede o pararAtaque de quem pega (o pc_stopattack do pc_takeitem).
var monstros: Node
var _mapa: TmxMap


func iniciar(mapa: TmxMap) -> void:
	_mapa = mapa


## O map_addflooritem: solta [param quantidade] do [param item] num tile livre
## em volta de [param tile] (até 1 tile), com a vez dos [param donos] (até 3,
## na ordem; null = ninguém). Devolve o item no chão (null = sem tile livre).
func soltar(item: int, quantidade: int, tile: Vector2i, donos: Array[PlayerServer] = []) -> TmwFloorItem:
	var livres: Array[Vector2i] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			var cell := tile + Vector2i(x, y)
			if Rect2i(Vector2i.ZERO, _mapa.mapSize).has_point(cell) and not _mapa.isWall(cell):
				livres.append(cell)
	if livres.is_empty():
		return null
	var dados := NoChao.new()
	dados.item = item
	dados.quantidade = quantidade
	# o sorteio de lá: o n-ésimo livre, de cima para baixo e da esquerda para a direita
	dados.tile = livres[randi() % livres.size()]
	var agora := _agora()
	for i in 3:
		dados.donos[i] = donos[i] if i < donos.size() and is_instance_valid(donos[i]) else null
		dados.vezAte[i] = agora + PROTECAO[i]
	dados.someEm = agora + TEMPO_NO_CHAO
	var no := TmwFloorItem.new()
	no.item = item
	no.amount = quantidade
	no.name = 'item_%d_%d' % [item, no.get_instance_id()]
	_mapa.addBeing(no)
	# o subx e o suby: 3, 6, 9 ou 12 pixels
	var r := randi()
	no.place(_mapa, dados.tile, Vector2i((r & 3) * 3 + 3, ((r >> 2) & 3) * 3 + 3))
	itens[no] = dados
	return no


## O clif_parse_TakeItem e o pc_takeitem: o [param p] pega o [param no], se
## está vivo, sem conversar, no mapa e a até 1 tile dele, e se é a vez dele (ver
## o topo). Pegar para o ataque dele. Devolve se pegou. Ainda não há o peso nem
## o limite do inventário.
func pegar(p: PlayerServer, no: TmwFloorItem) -> bool:
	if not is_instance_valid(no) or no not in itens or p.isDead() or p.currentNpc or not _noMapa(p):
		return false
	var dados := itens[no]
	var d := (p.cell - dados.tile).abs()
	if d.x >= 2 or d.y >= 2:
		return false
	# os donos repetidos (lá: "Sometimes the owners reported to us are buggy")
	if dados.donos[0] == dados.donos[2] or dados.donos[1] == dados.donos[2]:
		dados.donos[2] = null
	if dados.donos[0] == dados.donos[1]:
		dados.donos[1] = dados.donos[2]
		dados.donos[2] = null
	var agora := _agora()
	var pode := _podePegarDe(p, dados.donos[0])
	for i in 2:
		if not pode:
			pode = dados.vezAte[i] <= agora and _podePegarDe(p, dados.donos[i + 1])
	if not pode:
		pode = dados.vezAte[2] <= agora
	if not pode:
		p.debugVar('%s: o item %d ainda é de outro.' % [p.playerName, dados.item])
		naoPegou.emit(p, dados.item)
		return false
	p.addItem(dados.item, dados.quantidade)
	if monstros:
		monstros.pararAtaque(p)
	_tirar(no)
	pegou.emit(p, dados.item, dados.quantidade)
	return true


## O item no chão em [param tile] (o de cima, se há mais de um; null = nenhum).
func itemEm(tile: Vector2i) -> TmwFloorItem:
	var achado: TmwFloorItem = null
	for no in itens:
		if itens[no].tile == tile:
			achado = no
	return achado


## O can_pick_item_up_from: o [param dono] não segura o item do [param p] se é
## ele mesmo, se não há dono, se o dono saiu do jogo ou do mapa, ou se está a
## mais de ZONA_SEGURA tiles. Ainda não há grupo nem casamento.
func _podePegarDe(p: PlayerServer, dono: PlayerServer) -> bool:
	if dono == null or dono == p or not is_instance_valid(dono):
		return true
	if dono.get_parent() != p.get_parent():
		return true
	var d := (dono.cell - p.cell).abs()
	return maxi(d.x, d.y) > ZONA_SEGURA


func _process(_delta: float) -> void:
	var agora := _agora()
	for no in itens.keys():
		if agora >= itens[no].someEm:
			_tirar(no)


## O map_clearflooritem: o item sai do chão (pego ou no fim do TEMPO_NO_CHAO).
func _tirar(no: TmwFloorItem) -> void:
	itens.erase(no)
	if is_instance_valid(no):
		no.queue_free()


func _noMapa(p: PlayerServer) -> bool:
	return monstros == null or monstros.mapaServidor == null or p.get_parent() == monstros.mapaServidor


func _agora() -> float:
	return Time.get_ticks_msec() / 1000.0
