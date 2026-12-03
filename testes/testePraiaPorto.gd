extends Node2D
## Abre o mapa 007 (Praia do Porto) do TMW-BR pelo TmxMap, com o jogador
## andando e colidindo e os NPCs do mapa. As ações move_* do projeto (setas,
## WASD, direcional ou analógico do controle) andam, a roda dá zoom, o 0 volta
## para o zoom 1 e o F11 (ou o botão) liga a tela cheia com zoom 3x.
##
## Segurar o botão repete o comando (o destino segue o mouse, a mira passa ao
## próximo monstro, o Z pega o que vai ficando perto), e o Shift "prende" o
## comando: liga o automático (ver Auto), que segue sozinho até acabar o que
## fazer em volta do jogador (RAIO_AUTO tiles).
##
## Mouse (o caminho desvia das paredes, pelo TmxMap.findPath):
## - clique: anda até o tile. Segurando, o destino segue o mouse.
## - clique num NPC: conversa (se estiver longe, vai até ele antes; se não dá
##   para chegar perto, como atrás de um balcão, fala do tile mais perto a que
##   chegou, a até AREA_NPC tiles).
## - botão direito: um monstro com o corpo até RAIO_MIRA tiles do mouse vira o
##   alvo (marcado em vermelho): o já marcado, senão quem o golpeou há pouco,
##   senão um agressivo, senão o mais perto do mouse (ver _prioridade). O Ctrl
##   (o keyTargetAttack do ManaVerse) e o X do controle fazem o mesmo em volta
##   do jogador (RAIO_AUTO), e segurados passam ao próximo. O
##   jogador vai até ele para atacar, seguindo-o se ele andar. No alcance da
##   arma (o ATTACK_RANGE), a cena pede o ataque (sessao.attack) ao servidor, que
##   golpeia enquanto ele estiver perto. Sem monstro no círculo, nada muda.
##   Segurando o botão, sem alvo (ele morreu), mira de novo no mouse. O
##   círculo só aparece (enquanto segura) com Depurar > Formas de Colisão
##   Visíveis.
## - Shift + clique direito: o ataque automático (o próximo monstro em volta,
##   pela _prioridade, até acabarem).
## - clique num item no chão: vai até ele (a até 1 tile) e pede ao servidor
##   para pegar (sessao.takeItem). A ação pickup (o Z do ManaVerse e o A do
##   controle) pega o item do tile do jogador ou, sem ele, um em volta;
##   segurada, continua pegando. Shift + clique no item: pega todos em volta.
## - Shift + clique no resto: só seleciona (o nome e os números do monstro
##   aparecem embaixo das dicas); no vazio, tira a seleção (o Esc também tira,
##   e desliga o automático).
## As ações move_* cancelam o caminho, o alvo e o automático.
##
## Sem mouse, a ação interact (A do controle, Enter ou Espaço) fala com o NPC
## destacado: o mais perto da frente do jogador, até ALCANCE tiles (sem NPC, o
## A pega o item, pela pickup). Na conversa, o direcional escolhe a opção e o A
## (que também está na ui_accept) avança.
##
## O que a cena sabe do jogador vem da PlayerSession (a sessao; docs/gdmana.md,
## "A sessão do jogador"), e o que sabe do mapa, do WorldView (o mundo; lá, "O
## que o cliente vê"), e não do PlayerServer nem do Map. O servidor é o
## server-data/npcsTmwBr/007_PraiaPorto/praiaPorto.tscn, um Map do gdMana com o
## jogador p1. A conversa vai para a DialogBox pelo UiChannel, e o jogador não
## anda enquanto ela está aberta.
##
## Os NPCs, os monstros, os itens no chão, os golpes e os avisos em cima do
## jogador são do TmwWorld (os seres; docs/cliente-tmwBr.md, "O mundo na tela").
## A cena só pergunta a ele quem está onde e o que sumiu (beingGone).
##
## A interface é a do Mana GlaDe (docs/cliente-tmwBr.md, "Interface"): as barras
## (embaixo, à esquerda), o inventário (à direita; I mostra e esconde) e o aviso
## de morte, com o botão Reviver, que leva ao ponto de retorno, o hospital
## (p1.saveMap, no 007-4).
##
## Warps: o servidor tem os mapas 007 e 007-4 (Vila dos Pescadores, o interior
## das casas), irmãos em Servidor, com os warps (WarpNode) dos _warps.txt. A
## cada tile novo do jogador, a cena avisa o servidor (sessao.moveTo), que decide
## se é um warp. No mundo.mapEntered, a cena (com a tela escura, num círculo
## que fecha em volta do jogador: o TmwFade) troca o .tmx, os NPCs e os
## monstros pelos do mapa em que ele está agora (o maps/<id>.tmx dos dados).
## O jogador começa no p1.cell, na frente do hospital.
##
## O p1 começa com os ITENS_INICIAIS.

const Item = Enums.Item
const Stat = PlayerSession.Stat
## Para testar o equipamento: um de cada posição, a Setzer e o Escudo de Aço da
## espada da rocha (os dois pedem o nível 50, e o p1 começa nele), a saia,
## que é só feminina (o p1 é masculino), e o arco com dois tipos de flecha.
const ITENS_INICIAIS: Dictionary[Item, int] = {
	Item.sueterVermelhoDecoteV: 1, Item.camisetaAzulClara: 1, Item.calcaAzulEscuraAlgodao: 1,
	Item.shortAlgodao: 1, Item.botasPretasAlgodao: 1, Item.luvasAlgodao: 1,
	Item.chapeuDesertoVerde: 1, Item.orelhasLebre: 1, Item.boneGm: 1,
	Item.setzer: 1, Item.escudoAco: 1, Item.adaga: 1, Item.saiaAlgodao: 1,
	Item.arcoFloresta: 1, Item.flecha: 30, Item.flechaFerro: 10,
	Item.croconut: 2,
	Item.gold: 5000,
}
const TMX := 'maps/%s.tmx'
## A cena montada pelo addons/manaGlade/bakeTmx.gd (ver usarCena).
const CENA := 'maps/%s.scn'
## O argumento (depois de --) que troca a pasta dos dados do cliente.
const ARG_DADOS := '--dados='

## Carrega o mapa pela cena montada (CENA), se ela existe; desligado, monta
## na hora pelo .tmx (TMX). Para comparar o tempo da troca de mapa.
@export var usarCena := true
## Mostra no console quanto a troca de mapa levou: o _carregar (por partes) e
## até o primeiro quadro do mapa novo ser desenhado.
@export var medirTroca := true

const ZOOM_MIN := 0.125
const ZOOM_MAX := 8.0
const ZOOM_TELA_CHEIA := 3.0
## Distância máxima, em tiles (no quadrado em volta, como o tmwa conta), do
## jogador ao NPC para falar com ele.
const ALCANCE := 2
## O NPC aonde não dá para chegar perto (atrás de um balcão): parado no tile
## mais perto a que chegou, o jogador fala dali, se está a até isso (o que o
## servidor aceita: Map.isNpcNear, o npc_checknear do eAthena; o ManaVerse não
## confere).
const AREA_NPC := MapGrid.AREA_SIZE + 1
## O ponto que decide o NPC mais perto fica esta distância à frente do jogador,
## para preferir quem está na frente a quem está atrás.
const FRENTE := 24.0
## Raio da mira do botão direito, em tiles (ver _mirarEm).
const RAIO_MIRA := 2.0
## Raio em volta do jogador, em tiles, do Ctrl (o alvo mais perto) e do
## automático (o próximo monstro ou item).
const RAIO_AUTO := 9.0
## Quem golpeou o jogador há até isso, em ms, é a preferência da mira: dois
## golpes do monstro mais lento, com folga (ver _prioridade).
const GOLPE_RECENTE := 5000
## O clique num NPC que se arrasta mais que isso (pixels da tela) vira um
## clique no chão segurado (senão, a câmera andando mudaria o tile do mouse).
const ARRASTAR := 8.0
const COR_SELECAO := Color(1, 1, 1, 0.8)
const COR_ATAQUE := Color(1, 0.3, 0.2, 0.9)

## O que o jogador vai fazer ao chegar perto do [member objetivo].
enum Acao { FALAR, ATACAR, PEGAR }
## O automático (o comando "preso" pelo Shift, ver _seguirAuto): sem objetivo,
## vai sozinho ao próximo monstro (ATACAR) ou item no chão (PEGAR) a até
## RAIO_AUTO tiles do jogador, e desliga quando não há mais nenhum.
enum Auto { NADA, ATACAR, PEGAR }

@onready var mapa: TmxMap = $Mapa
@onready var jogador: CharacterBody2D = $Jogador
@onready var camera: Camera2D = $Jogador/Camera2D
## O jogador no servidor, só para o que é do teste: a sessão, os ITENS_INICIAIS
## e o _descrever. O resto vem da sessao.
@onready var p1: PlayerServer = $"Servidor/007/p1"
@onready var box: DialogBox = $Interface/DialogBox
@onready var rotuloInfo: Label = $Interface/Info
@onready var botaoTelaCheia: CheckButton = $Interface/TelaCheia
@onready var seres: TmwWorld = $Seres
@onready var inventario: TmwInventory = $Interface/Inventario
@onready var fade: TmwFade = $Fade

## O jogador como o cliente o vê (vida, inventário, equipamento) e os pedidos
## ao servidor.
var sessao: PlayerSession
## O mapa como o cliente o vê.
var mundo := WorldView.new()
## Zoom da janela, para voltar a ele quando sai da tela cheia.
var zoomJanela := Vector2.ONE
## O NPC destacado, com quem a ação interact fala (null = ninguém perto).
var alvo: TmwNpc
## O ser selecionado (Shift + clique, ou o alvo do ataque) e o texto dele.
var selecionado: TmwBeing
var infoSelecionado: Label
## O ser até onde o jogador está indo (null = nenhum), a ação ao chegar e o
## tile dele quando o caminho foi feito (se ele andar, o caminho é refeito).
var objetivo: TmwBeing
var acao := Acao.FALAR
var _tileObjetivo := Vector2i.ZERO
## Já pediu o ataque ao chegar perto (de novo só se o monstro se afastar: aí o
## servidor para o ataque).
var _noAlcance := false
## Botão esquerdo segurado desde um clique no mapa: o destino segue o mouse
## (o tile do último caminho em _tileMouse). No clique num NPC, só depois de
## arrastar (_seguirMouse; _apertoEm é onde o botão desceu, na tela).
var _segurando := false
var _seguirMouse := false
var _apertoEm := Vector2.ZERO
var _tileMouse := Vector2i.ZERO
## Botão direito segurado desde um clique no mapa: sem alvo, mira de novo
## (ver _mirarSegurando).
var _segurandoDireito := false
## O automático ligado (Auto.NADA = desligado) e o centro do raio dele (o
## ponto do clique, em coordenadas globais): fixo, para o jogador não ir
## vagando pelo mapa de um monstro ou item para o seguinte.
var auto := Auto.NADA
var _centroAuto := Vector2.ZERO
## Os seres que o comando repetido (segurando) e o automático pulam: até onde
## não deu para chegar, e o item que o servidor não deu (senão, tentariam a
## cada quadro). Esvazia a cada comando novo.
var _pulados: Array[TmwBeing] = []
## O círculo da mira, para depurar (ver _mirarEm).
var _circuloMira: Node2D
## Trocando de mapa (no fade): o jogador não anda nem clica. O destino é o do
## último warp, se vier outro no meio do fade (o mapa é o do mundo).
var _trocando := false
var _destinoCell := Vector2i.ZERO


## Antes do _ready dos filhos, que já leem os dados.
func _enter_tree() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(ARG_DADOS):
			TmwData.root = arg.trim_prefix(ARG_DADOS)


func _ready() -> void:
	botaoTelaCheia.toggled.connect(_telaCheia)
	sessao = LocalSession.new(p1)
	mundo.mapEntered.connect(_teleportado)
	sessao.died.connect(_jogadorMorreu)
	seres.setup(sessao, mundo)
	seres.beingGone.connect(_serSaiu)
	# os números do monstro selecionado mudam a cada golpe
	mundo.playerHitMob.connect(_atualizarInfoSelecionado.unbind(5))
	mundo.mobHitPlayer.connect(_atualizarInfoSelecionado.unbind(5))
	jogador.interrompido.connect(_interrompido)
	inventario.setup(sessao)
	inventario.canUse = _livre
	($Interface/Barras as TmwStatusBars).setup(sessao)
	($Interface/AvisoMorte as TmwDeathNotice).setup(sessao)
	_criarInfoSelecionado()
	_criarCirculoMira()
	for item in ITENS_INICIAIS:
		p1.addItem(item, ITENS_INICIAIS[item])
	# chegam o estado do jogador (o entered) e o mapa (o mapEntered, que o mostra)
	sessao.enter(mundo, UiChannel.new(box), TranslationServer.get_locale())


func _physics_process(_delta: float) -> void:
	var livre := _livre()
	# escurecendo para a troca, continua andando (só não avisa o servidor, que
	# já pôs o p1 no mapa novo, nem segue o objetivo)
	jogador.podeAndar = livre or (_trocando and _semConversa())
	_destacar(_npcAlvo() if livre else null)
	if livre:
		_arrastarDestino()
		_seguirObjetivo()
		# depois do _seguirObjetivo, que esquece o alvo morto
		_mirarSegurando()
		_atacarSegurando()
		_pegarSegurando()
		_seguirAuto()
		# o servidor decide se o tile é de um warp (e aí vem o _teleportado)
		sessao.moveTo(mapa.cellAt(jogador.position))


## Com o botão esquerdo segurado, o destino vai para o tile do mouse (que muda
## também quando a câmera anda).
func _arrastarDestino() -> void:
	if not _segurando:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_segurando = false
		return
	if not _seguirMouse:
		_seguirMouse = get_viewport().get_mouse_position().distance_to(_apertoEm) > ARRASTAR
		if not _seguirMouse:
			return
	var tile := _tileDoMouse()
	if tile != _tileMouse or objetivo:
		_andarAte(tile)


## Vira alvo um monstro com o corpo até [param raio] tiles do [param centro]
## (coordenadas globais): o de menor _prioridade e, entre eles, o mais perto do
## [param de] (sem ele, do centro), menos os _pulados. Devolve se achou
## (ninguém no círculo = nada muda).
func _mirarEm(centro: Vector2, raio: float, de := Vector2.INF) -> bool:
	var raioPx := raio * mapa.tileSize.x
	if de == Vector2.INF:
		de = centro
	var melhor: TmwMob = null
	var melhorDist := INF
	var melhorPrioridade := 99
	for mob: TmwMob in seres.mobs.values():
		if mob.bodyCenter().distance_to(centro) > raioPx or mob in _pulados or not seres.isPresent(mob):
			continue
		var dist := mob.bodyCenter().distance_to(de)
		var prioridade := _prioridade(mob)
		if prioridade < melhorPrioridade or (prioridade == melhorPrioridade and dist < melhorDist):
			melhor = mob
			melhorDist = dist
			melhorPrioridade = prioridade
	if not melhor:
		return false
	_selecionar(melhor, COR_ATAQUE)
	# o mesmo alvo: segue o ataque, sem pedir de novo ao servidor
	if objetivo != melhor or acao != Acao.ATACAR:
		_irAte(melhor, Acao.ATACAR)
	return true


## A mira do botão direito: no mouse, com o RAIO_MIRA. Com Depurar > Formas de
## Colisão Visíveis, mostra o círculo até soltar o botão.
func _mirarNoMouse() -> bool:
	var centro := get_global_mouse_position()
	_circuloMira.global_position = centro
	_circuloMira.visible = get_tree().debug_collisions_hint
	return _mirarEm(centro, RAIO_MIRA)


## A do Ctrl e do automático: em volta do jogador, com o RAIO_AUTO.
func _mirarPerto() -> bool:
	return _mirarEm(jogador.global_position, RAIO_AUTO)


## A preferência da mira (menor = melhor): 0 é o já marcado (o alvo, ou o do
## Shift + clique), 1 quem golpeou o jogador há pouco (GOLPE_RECENTE), 2 o
## agressivo e 3 os outros.
func _prioridade(mob: TmwMob) -> int:
	if mob == selecionado:
		return 0
	if seres.hasHitPlayer(mob, GOLPE_RECENTE):
		return 1
	if seres.isAggressive(mob):
		return 2
	return 3


## Com o botão direito segurado e sem alvo (ele morreu, ou o clique não pegou
## ninguém), mira de novo no mouse a cada quadro.
func _mirarSegurando() -> void:
	if not _segurandoDireito:
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_pararMira()
	elif not objetivo:
		_mirarNoMouse()


## Com a ação attack (Ctrl ou X do controle) segurada e sem alvo, mira de novo
## em volta do jogador a cada quadro.
func _atacarSegurando() -> void:
	if Input.is_action_pressed('attack') and not objetivo:
		_mirarPerto()


## Com a ação pickup (Z ou A do controle) segurada, pega o que fica perto (o
## jogador andando, ou os itens que caem em volta).
func _pegarSegurando() -> void:
	if Input.is_action_pressed('pickup') and not objetivo:
		_pegarPerto()


## O automático (Shift + clique): sem objetivo, vai ao próximo monstro (pela
## _prioridade) ou ao item mais perto do jogador, a até RAIO_AUTO tiles do
## _centroAuto. Sem nenhum (ou só os _pulados), desliga.
func _seguirAuto() -> void:
	if auto == Auto.NADA or objetivo:
		return
	if auto == Auto.ATACAR and _mirarEm(_centroAuto, RAIO_AUTO, jogador.global_position):
		return
	if auto == Auto.PEGAR:
		var item := _itemPerto()
		if item:
			_irAte(item, Acao.PEGAR)
			return
	print('automático: nada mais em volta')
	_pararAuto()


## Liga o automático [param modo] em volta do [param centro] (coordenadas
## globais), com os _pulados zerados.
func _ligarAuto(modo: Auto, centro: Vector2) -> void:
	auto = modo
	_centroAuto = centro
	_pulados.clear()
	_atualizarInfoSelecionado()


func _pararAuto() -> void:
	if auto == Auto.NADA:
		return
	auto = Auto.NADA
	_atualizarInfoSelecionado()


## O item no chão mais perto do jogador, a até RAIO_AUTO tiles do _centroAuto,
## menos os _pulados (null = nenhum).
func _itemPerto() -> TmwFloorItem:
	var tile := mapa.cellAt(jogador.position)
	var centro := mapa.cellAt(mapa.to_local(_centroAuto))
	var melhor: TmwFloorItem = null
	var melhorDist := INF
	for item in seres.floorItems.values():
		if MapGrid.distance(item.cell, centro) > RAIO_AUTO or item in _pulados or not item.is_visible_in_tree():
			continue
		var dist := Vector2(item.cell - tile).length_squared()
		if dist < melhorDist:
			melhor = item
			melhorDist = dist
	return melhor


func _pararMira() -> void:
	_segurandoDireito = false
	_circuloMira.visible = false


func _criarCirculoMira() -> void:
	_circuloMira = Node2D.new()
	_circuloMira.name = 'CirculoMira'
	_circuloMira.visible = false
	_circuloMira.z_index = 100  # por cima do mapa e dos seres
	_circuloMira.draw.connect(_desenharCirculoMira)
	add_child(_circuloMira)


func _desenharCirculoMira() -> void:
	_circuloMira.draw_arc(Vector2.ZERO, RAIO_MIRA * mapa.tileSize.x, 0.0, TAU, 48, COR_ATAQUE, 1.0)
	_circuloMira.draw_circle(Vector2.ZERO, 1.5, COR_ATAQUE)


## Vai até o [member objetivo] e, perto dele, fala ou ataca.
func _seguirObjetivo() -> void:
	if objetivo and not seres.isPresent(objetivo):
		_esquecerObjetivo()
	if not objetivo:
		return
	var tile := mapa.cellAt(jogador.position)
	if _perto(tile) or _falarDaqui(tile):
		# termina o passo no centro do tile, como no TMW
		if jogador.andandoSozinho() and jogador.destino() != mapa.cellCenter(tile):
			jogador.andarPor(PackedVector2Array([mapa.cellCenter(tile)]))
		if jogador.andandoSozinho():
			return
		jogador.olharPara(objetivo.position)
		if acao == Acao.FALAR:
			var npc := objetivo as TmwNpc
			_esquecerObjetivo()
			_falar(npc)
		elif acao == Acao.PEGAR:
			var item := objetivo as TmwFloorItem
			_esquecerObjetivo()
			_pegar(item)
		elif not _noAlcance:
			_noAlcance = true
			sessao.attack((objetivo as TmwMob).mobId)
		return
	_noAlcance = false
	var tileObjetivo := seres.cellOf(objetivo)
	if tileObjetivo != _tileObjetivo:
		_caminharAte(tileObjetivo)
	elif not jogador.andandoSozinho():
		# chegou ao fim do caminho e não ficou perto: não tem como chegar
		print('não dá para chegar até %s' % objetivo.displayName)
		_pulados.append(objetivo)
		_esquecerObjetivo()


## Se do [param tile] o jogador já alcança o objetivo (para a ação dele).
func _perto(tile: Vector2i) -> bool:
	# o item se pega a até 1 tile (o clif_parse_TakeItem)
	var alcance: int = ALCANCE if acao == Acao.FALAR else 1 if acao == Acao.PEGAR else sessao.getStat(Stat.ATTACK_RANGE)
	return MapGrid.distance(tile, seres.cellOf(objetivo)) <= alcance


## O NPC aonde não dá para chegar perto (atrás de um balcão, ou noutra parte do
## mapa): parado no fim do caminho, se o [param tile] já é o mais perto a que
## se chega (o fim de um caminho novo dali), fala dali, a até AREA_NPC tiles.
func _falarDaqui(tile: Vector2i) -> bool:
	if acao != Acao.FALAR or jogador.andandoSozinho() or MapGrid.distance(tile, seres.cellOf(objetivo)) > AREA_NPC:
		return false
	var caminho := mapa.findPath(tile, seres.cellOf(objetivo))
	return caminho.is_empty() or caminho[-1] == tile


## Anda até o [param tile] (desviando das paredes), esquecendo o objetivo.
func _andarAte(tile: Vector2i) -> void:
	_esquecerObjetivo()
	_tileMouse = tile
	_caminharAte(tile)


## Vai até o [param ser] para a [param novaAcao] (falar, atacar ou pegar).
func _irAte(ser: TmwBeing, novaAcao: Acao) -> void:
	if ser != objetivo and jogador:
		jogador.pararAtaque()  # não prevê mais o golpe no alvo antigo
	objetivo = ser
	acao = novaAcao
	_noAlcance = false
	_tileObjetivo = seres.cellOf(ser)
	if not _perto(mapa.cellAt(jogador.position)):
		_caminharAte(_tileObjetivo)


func _caminharAte(tile: Vector2i) -> void:
	if objetivo:
		_tileObjetivo = tile
	var caminho := mapa.findPath(mapa.cellAt(jogador.position), tile)
	var pontos := PackedVector2Array()
	for cell in caminho:
		pontos.append(mapa.cellCenter(cell))
	# o primeiro é o tile em que ele já está: vai direto para o seguinte
	if pontos.size() > 1:
		pontos.remove_at(0)
	jogador.andarPor(pontos)


func _esquecerObjetivo() -> void:
	objetivo = null
	_noAlcance = false
	if sessao:
		sessao.stopAttack()
	if jogador:
		jogador.pararAtaque()


## A ação pickup (o Z do pickUpItems do ManaVerse): pede o item do tile do
## jogador ou, sem ele, o primeiro em volta (a até 1 tile), menos os _pulados.
func _pegarPerto() -> void:
	if not _livre():
		return
	var tile := mapa.cellAt(jogador.position)
	var item: TmwFloorItem = null
	for celula in [tile] + _vizinhos(tile):
		var achado := seres.floorItemAt(celula)
		if achado and achado not in _pulados:
			item = achado
			break
	if item:
		_pegar(item)


## Pede o item ao servidor, uma vez só: ele entra nos _pulados, para a ação
## segurada e o automático passarem ao próximo (o servidor pode não dar).
func _pegar(item: TmwFloorItem) -> void:
	_pulados.append(item)
	sessao.takeItem(item.floorId)


## Os 8 tiles em volta do [param tile].
func _vizinhos(tile: Vector2i) -> Array[Vector2i]:
	var lista: Array[Vector2i] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			if x or y:
				lista.append(tile + Vector2i(x, y))
	return lista


## Um monstro morreu ou um item saiu do chão (seres.beingGone): sai da seleção e
## deixa de ser o objetivo na hora (o automático já passa ao próximo).
func _serSaiu(ser: TmwBeing) -> void:
	if ser == selecionado:
		_selecionar(null)
	if ser == objetivo:
		_esquecerObjetivo()


## O jogador morreu (sessao.died): esquece o que ia fazer. Quem o deita é o
## TmwWorld, e o aviso com o botão Reviver é o TmwDeathNotice.
func _jogadorMorreu() -> void:
	_esquecerObjetivo()
	_segurando = false
	_pararMira()
	_pararAuto()


## As ações move_* cancelaram o caminho: esquece o objetivo, o mouse segurado
## e o automático.
func _interrompido() -> void:
	_esquecerObjetivo()
	_segurando = false
	_pararMira()
	_pararAuto()


func _tileDoMouse() -> Vector2i:
	return mapa.cellAt(mapa.get_local_mouse_position())


## Seleciona o [param ser] (null = tira a seleção), com a marca na [param cor].
func _selecionar(ser: TmwBeing, cor := COR_SELECAO) -> void:
	if is_instance_valid(selecionado):
		selecionado.selected = false
	selecionado = ser
	if ser:
		ser.markColor = cor
		ser.selected = true
	_atualizarInfoSelecionado()


func _atualizarInfoSelecionado() -> void:
	if not is_instance_valid(selecionado):
		infoSelecionado.text = ''
	elif selecionado is TmwMob:
		infoSelecionado.text = 'Selecionado: monstro %s' % _descrever(selecionado as TmwMob)
	elif selecionado is TmwFloorItem:
		infoSelecionado.text = 'Selecionado: item no chão %s (%d)' % [selecionado.displayName, (selecionado as TmwFloorItem).item]
	else:
		infoSelecionado.text = 'Selecionado: NPC %s' % selecionado.displayName
	if auto != Auto.NADA:
		infoSelecionado.text += '\nAutomático: %s em volta (Esc desliga)' % ('atacando' if auto == Auto.ATACAR else 'pegando os itens')


## O "investigar": o nome e os números de combate do monstro, lidos direto do
## servidor do teste (o cliente de verdade não os tem).
func _descrever(mob: TmwMob) -> String:
	var texto := '%s (%d)' % [mob.displayName, mob.monster]
	var m := (p1.get_parent() as Map).getMob(mob.mobId)
	if not m:
		return texto
	var st := m.status
	return texto + ' · nível %d · HP %d/%d · ataque %d-%d · defesa %d · %s%s%s' % [
		st.level, st.hp, st.maxHp, st.atk1, st.atk2, st.def,
		'agressivo' if st.mode & MobRes.Mode.AGGRESSIVE else 'passivo' if st.mode & MobRes.Mode.CAN_ATTACK else 'não ataca',
		'' if st.mode & MobRes.Mode.CAN_MOVE else ', parado',
		' · atacando %s' % m.target.playerName if m.target else '']


func _criarInfoSelecionado() -> void:
	infoSelecionado = rotuloInfo.duplicate() as Label
	infoSelecionado.name = 'Selecionado'
	infoSelecionado.offset_top = 56.0
	rotuloInfo.add_sibling(infoSelecionado)


## Mostra o mapa em que o jogador está (o do mundo): o .tmx dele e os seres.
func _carregar() -> void:
	var inicio := Time.get_ticks_usec()
	_selecionar(null)
	_esquecerObjetivo()
	_segurando = false
	_pararMira()
	_pararAuto()
	jogador.parar()
	_destacar(null)
	seres.clear()
	# o jogador está na fringe, que sai junto com o mapa antigo
	if jogador.get_parent() != self:
		jogador.reparent(self, false)
	var cena := TmwData.path(CENA % mundo.mapId)
	var pelaCena := usarCena and TmwData.hasScene(cena)
	if pelaCena:
		mapa.loadScene(cena)
	else:
		mapa.loadTmx(TmwData.path(TMX % mundo.mapId))
	var fimMapa := Time.get_ticks_usec()
	var tamanho := mapa.mapSize * mapa.tileSize
	camera.limit_right = tamanho.x
	camera.limit_bottom = tamanho.y
	mapa.addBeing(jogador)
	seres.build()
	var fim := Time.get_ticks_usec()

	print('mapa %s: %s, %dx%d tiles, %d NPCs com sprite de %d, %d monstros' % [seres.mapId, mapa.properties.get('name', '?'),
			mapa.mapSize.x, mapa.mapSize.y, seres.npcs.size(), mundo.npcs.size(), seres.mobs.size()])
	if medirTroca:
		print('  carregado em %.1f ms (mapa %.1f, seres %.1f)' % [(fim - inicio) / 1000.0,
				(fimMapa - inicio) / 1000.0, (fim - fimMapa) / 1000.0])
		@warning_ignore("missing_await")
		_medirPrimeiroQuadro(inicio)
	rotuloInfo.text = '%s (%s, %s)\nsetas/WASD/controle ou clique: andar · clique no NPC ou A/Enter/Espaço: falar · direito, Ctrl ou X: atacar · clique no item, Z ou A: pegar · segurando: repete · Shift + direito/item: automático · Shift + clique: selecionar · roda: zoom · 0: zoom 1 · F11: tela cheia · I: inventário' % [
			mapa.properties.get('name', '?'), mapa.tmxPath.get_file(), 'cena montada' if pelaCena else 'montado na hora']


## Põe o jogador no tile [param cell] (o do servidor, que já não é parede:
## Map.landingCell).
func _porJogador(cell: Vector2i) -> void:
	jogador.position = mapa.cellCenter(cell)
	camera.reset_smoothing()


## Do [param inicio] da troca (Time.get_ticks_usec) até o fim do primeiro quadro
## desenhado com o mapa novo: inclui liberar o mapa antigo (o queue_free, no fim
## do quadro) e mandar as texturas para a placa de vídeo.
func _medirPrimeiroQuadro(inicio: int) -> void:
	await RenderingServer.frame_post_draw
	print('  primeiro quadro em %.1f ms' % ((Time.get_ticks_usec() - inicio) / 1000.0))


## O jogador chegou a um mapa (mundo.mapEntered): o primeiro, ou um warp de tile ou
## do script de um NPC. No mesmo mapa, só põe o jogador no tile; em outro,
## troca o mapa com a tela escura (fade). Enquanto escurece, o jogador continua
## andando no mapa antigo (sem parar no warp); logo depois da troca, já pode
## andar no novo, enquanto a tela clareia.
func _teleportado(mapId: String, cell: Vector2i) -> void:
	if not seres.mapId:
		_carregar()
		_porJogador(cell)
		return
	_destinoCell = cell
	if _trocando:
		return  # a troca em andamento leva ao destino novo
	_esquecerObjetivo()
	_segurando = false
	_pararMira()
	_pararAuto()
	if mapId == seres.mapId:
		jogador.parar()
		_porJogador(cell)
		return
	_trocando = true
	await fade.close()
	# mesmo se outro warp voltou ao mapa da tela: os avisos dele, no meio, se
	# perderam (e o jogador.parar(): o caminho era do mapa antigo)
	_carregar()
	jogador.parar()
	_porJogador(_destinoCell)
	_trocando = false
	@warning_ignore("missing_await")
	fade.open()


## O NPC visível mais perto do ponto à frente do jogador, até ALCANCE tiles dele.
func _npcAlvo() -> TmwNpc:
	var ponto: Vector2 = jogador.position + jogador.frente() * FRENTE
	var tile := mapa.cellAt(jogador.position)
	var melhor: TmwNpc = null
	var melhorDist := INF
	for npc: TmwNpc in seres.npcs.values():
		if not npc.is_visible_in_tree() or MapGrid.distance(tile, mapa.cellAt(npc.position)) > ALCANCE:
			continue
		var dist := ponto.distance_squared_to(npc.position)
		if dist < melhorDist:
			melhor = npc
			melhorDist = dist
	return melhor


func _destacar(npc: TmwNpc) -> void:
	if npc == alvo:
		return
	if alvo:
		alvo.highlighted = false
	alvo = npc
	if alvo:
		alvo.highlighted = true


func _livre() -> bool:
	return not _trocando and _semConversa() and not sessao.isDead()


func _semConversa() -> bool:
	return not sessao.isTalking() and not box.visible


func _falar(npc: TmwNpc) -> void:
	if not _livre():
		return
	_esquecerObjetivo()
	_segurando = false
	jogador.parar()
	jogador.olharPara(npc.position)
	sessao.talk(npc.npcId)


func _unhandled_input(event: InputEvent) -> void:
	# a DialogBox recebe antes (é filha) e consome a ui_accept enquanto aberta
	if event.is_action_pressed('interact') and alvo and _livre():
		get_viewport().set_input_as_handled()
		_falar(alvo)
	elif event.is_action_pressed('attack') and _livre():
		# o alvo marcado (se está perto), senão o melhor em volta do jogador; a
		# ação segurada passa ao próximo (_atacarSegurando)
		get_viewport().set_input_as_handled()
		_pulados.clear()
		_mirarPerto()
	elif event.is_action_pressed('pickup') and _livre():
		# depois da interact: o A do controle perto de um NPC fala com ele
		get_viewport().set_input_as_handled()
		_pulados.clear()
		_pegarPerto()
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		# consumido: o picking de física (que vem depois) não recebe o clique.
		# Os seres só dizem se o mouse está em cima (TmwBeing.hovered).
		get_viewport().set_input_as_handled()
		if event.pressed:
			_clicar(event)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_segurando = false
		else:
			_pararMira()
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			# o Alt acelera (o Ctrl é o ataque)
			MOUSE_BUTTON_WHEEL_UP:
				camera.zoom = (camera.zoom * (2.0 if event.alt_pressed else 1.25)).clampf(ZOOM_MIN, ZOOM_MAX)
			MOUSE_BUTTON_WHEEL_DOWN:
				camera.zoom = (camera.zoom * (0.5 if event.alt_pressed else 0.8)).clampf(ZOOM_MIN, ZOOM_MAX)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_0, KEY_KP_0:
				camera.zoom = Vector2.ONE
			KEY_I:
				inventario.visible = not inventario.visible
			KEY_F11:
				_telaCheia(not _estaEmTelaCheia())
			KEY_ESCAPE when _estaEmTelaCheia():
				_telaCheia(false)
			KEY_ESCAPE:
				_selecionar(null)
				_pararAuto()


## Clique no mapa (fora da interface): o esquerdo anda, vai falar com o NPC ou
## pegar o item, e o direito vai atacar o monstro. Com o Shift, o direito e o
## esquerdo num item ligam o automático, e o esquerdo no resto só seleciona.
## Sem o Shift, o clique desliga o automático.
func _clicar(event: InputEventMouseButton) -> void:
	if not _livre():
		return
	var ser := seres.beingUnderMouse()
	if event.shift_pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		# o monstro do mouse; sem ele, o _seguirAuto escolhe em volta do clique
		_ligarAuto(Auto.ATACAR, get_global_mouse_position())
		if not _mirarNoMouse():
			_esquecerObjetivo()
	elif event.shift_pressed and ser is TmwFloorItem:
		_ligarAuto(Auto.PEGAR, get_global_mouse_position())
		_irAte(ser, Acao.PEGAR)
	elif event.shift_pressed:
		_selecionar(ser)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		_pararAuto()
		_segurandoDireito = true
		_pulados.clear()
		_mirarNoMouse()
	else:
		_pararAuto()
		_pararMira()
		_segurando = true
		_apertoEm = event.position
		_tileMouse = _tileDoMouse()
		_seguirMouse = ser is not TmwNpc and ser is not TmwFloorItem
		if ser is TmwNpc:
			_irAte(ser, Acao.FALAR)
		elif ser is TmwFloorItem:
			_irAte(ser, Acao.PEGAR)
		else:
			_andarAte(_tileMouse)


## Liga ou desliga a tela cheia. Na tela cheia, o zoom vai para 4x; ao sair,
## volta ao zoom de antes.
func _telaCheia(ligar: bool) -> void:
	botaoTelaCheia.set_pressed_no_signal(ligar)
	if ligar == _estaEmTelaCheia():
		return
	if ligar:
		zoomJanela = camera.zoom
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		camera.zoom = Vector2.ONE * ZOOM_TELA_CHEIA
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		camera.zoom = zoomJanela


func _estaEmTelaCheia() -> bool:
	var modo := DisplayServer.window_get_mode()
	return modo == DisplayServer.WINDOW_MODE_FULLSCREEN or modo == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
