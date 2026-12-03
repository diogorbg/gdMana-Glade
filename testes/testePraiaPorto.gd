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
##   golpeia enquanto ele estiver perto. A cada golpe (mundo.playerHitMob), o
##   jogador mostra a animação (com arco, a flecha voa: TmwMissile), e o número
##   do dano pula do monstro (NumeroDano). Sem monstro no círculo, nada muda.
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
## que o cliente vê"), e não do PlayerServer nem do Map. Os NPCs são os do servidor
## (server-data/npcsTmwBr/007_PraiaPorto/praiaPorto.tscn, um Map do gdMana com o
## jogador p1): para cada NPC do mundo.npcs, a cena cria um TmwNpc (só o visual
## e o clique) no tile dele, que some e aparece pelo npcChanged
## (disableNpc/enableNpc). A conversa vai para a DialogBox pelo UiChannel, e o
## jogador não anda enquanto ela está aberta.
##
## Os monstros e os itens no chão (docs/combate.md e docs/gdmana.md): a cena
## cria um TmwMob por monstro e um TmwFloorItem por item, e os mexe pelos
## sinais do mundo. O golpe do monstro (mobHitPlayer) mostra a animação dele e
## o número em cima do jogador.
##
## Morte: no sessao.died, o jogador fica deitado e aparece o aviso, com o botão
## Reviver (sessao.respawn), que o leva ao ponto de retorno, o hospital (p1.saveMap,
## no 007-4). Embaixo, à esquerda, as barras de vida, mana e exp, com o
## nível e os pontos de atributo; o sessao.leveledUp mostra o nível novo em cima dele.
##
## Warps: o servidor tem os mapas 007 e 007-4 (Vila dos Pescadores, o interior
## das casas), irmãos em Servidor, com os warps (WarpNode) dos _warps.txt. A
## cada tile novo do jogador, a cena avisa o servidor (sessao.moveTo), que decide
## se é um warp. No mundo.mapEntered, a cena (com a tela escura, num círculo
## que fecha em volta do jogador: fadeCircular) troca o .tmx, os NPCs e os
## monstros pelos do mapa em que ele está agora (o maps/<id>.tmx dos dados).
## O jogador começa no p1.cell, na frente do hospital.
##
## Inventário (à direita; I mostra e esconde): o clique num item pede ao
## servidor para equipar ou tirar (equip/unequip) ou para usar (useItem),
## e o botão direito, para largar um no chão (dropItem; com Shift, todos).
## O p1 começa com os ITENS_INICIAIS, e o que o servidor equipa aparece no
## jogador pelo sinal sessao.equipChanged.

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
## Na troca de mapa, um círculo em volta do jogador (do diâmetro da altura da
## tela) fecha ao entrar e abre ao sair, enquanto fora dele escurece e clareia
## (o testes/fadeCircular.gdshader). Desligado, a tela toda escurece de uma vez.
@export var fadeCircular := true
## Duração do fade da troca de mapa, em segundos (para escurecer e para clarear).
const FADE := 0.15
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
## O monstro que morreu com a flecha do jogador voando cai na tela quando ela chega,
## ou depois deste tempo, em segundos, se ela se perder (ver _morreu).
const MORTE_MAX := 2.0
## O clique num NPC que se arrasta mais que isso (pixels da tela) vira um
## clique no chão segurado (senão, a câmera andando mudaria o tile do mouse).
const ARRASTAR := 8.0
const COR_SELECAO := Color(1, 1, 1, 0.8)
const COR_ATAQUE := Color(1, 0.3, 0.2, 0.9)
## As cores do número do dano do jogador no monstro, as do ManaVerse
## (o UserPalette): o golpe, o crítico e o que errou.
const COR_DANO := Color('#00ff00')
const COR_CRITICO := Color('#ff0000')
const COR_ERROU := Color('#00ffa6')
## E as do golpe do monstro no jogador: o golpe, o que errou (o crítico e o
## "desviou" são o COR_CRITICO, como lá).
const COR_DANO_NO_JOGADOR := Color('#ff3232')
const COR_ERROU_NO_JOGADOR := Color('#ffff00')
const COR_NIVEL := Color.GOLD
## O aviso do item pego (o PICKUP_INFO do ManaVerse).
const COR_PEGOU := Color('#28dc28')
## O aviso do servidor (sessao.messaged): no ManaVerse vai para o chat, que a cena não tem.
const COR_AVISO := Color.WHITE
## As cores das barras (vida, mana e exp).
const COR_VIDA := Color('#c83232')
const COR_MANA := Color('#3264dc')
const COR_EXP := Color('#d2b432')
## As frases do aviso de morte (algumas do deadmessages.xml do ManaVerse).
const FRASES_MORTE: Array[String] = [
	'Você morreu.',
	'Lamentamos informar que o seu personagem morreu em combate.',
	'Você não está mais tão vivo assim.',
	'Fim de jogo!',
	'Insira uma moeda para continuar.',
	'Você não morreu. Só está descansando.',
]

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

## O jogador como o cliente o vê (vida, inventário, equipamento) e os pedidos
## ao servidor.
var sessao: PlayerSession
## O mapa como o cliente o vê: a fonte dos NPCs, monstros, itens no chão e golpes.
var mundo := WorldView.new()
## O id do mapa que está na tela. No fade da troca, o mundo já é o do mapa
## novo, e os avisos dele esperam o _carregar (ver _naTela).
var _mapaNaTela := ''
## Zoom da janela, para voltar a ele quando sai da tela cheia.
var zoomJanela := Vector2.ONE
## Os NPCs criados por _criarNpcs.
var npcs: Array[TmwNpc] = []
## Os itens no chão do mapa da tela, pelo id do servidor (ver _criarItensChao).
var itensChao: Dictionary[int, TmwFloorItem] = {}
## O NPC destacado, com quem a ação interact fala (null = ninguém perto).
var alvo: TmwNpc
## Os monstros do mapa da tela, pelo id do servidor (ver _criarMonstros), e os
## que o servidor já matou (o corpo cai depois: ver _morreu).
var monstros: Dictionary[int, TmwMob] = {}
var _mortos: Dictionary[TmwMob, bool] = {}
## As classes sem sprite no monsters.xml (avisadas uma vez).
var _semSprite: Dictionary[int, bool] = {}
## O painel do inventário e a lista dos itens (ver _criarInventario).
var inventario: PanelContainer
var listaItens: ItemList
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
## Quando (Time.get_ticks_msec) cada monstro golpeou o jogador pela última vez,
## pelo id (ver _prioridade).
var _golpeouEm: Dictionary[int, int] = {}
## Os golpes do jogador cujo dano ainda não apareceu (a flecha voando), por
## monstro: a morte dele, na tela, espera o último (ver _morreu).
var _acertosPendentes: Dictionary[TmwMob, int] = {}
## O círculo da mira, para depurar (ver _mirarEm).
var _circuloMira: Node2D
## O preto do fade, por cima de tudo (ver _teleportado), e o material dele (o
## fadeCircular.gdshader).
var _fade: ColorRect
var _materialFade: ShaderMaterial
var _tweenFade: Tween
## Trocando de mapa (no fade): o jogador não anda nem clica. O destino é o do
## último warp, se vier outro no meio do fade (o mapa é o do mundo).
var _trocando := false
var _destinoCell := Vector2i.ZERO
## As barras do jogador (ver _criarBarras): vida, mana e exp, e o texto do nível.
var barraVida: ProgressBar
var barraMana: ProgressBar
var barraExp: ProgressBar
var textoNivel: Label
## O "invencível" que o textoNivel mostra (ver _process).
var _invencivel := false
## O aviso de morte, com a frase e o botão Reviver (ver _criarAvisoMorte).
var avisoMorte: PanelContainer
var _fraseMorte: Label
var _botaoReviver: Button


## Antes do _ready dos filhos, que já leem os dados.
func _enter_tree() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(ARG_DADOS):
			TmwData.root = arg.trim_prefix(ARG_DADOS)


func _ready() -> void:
	botaoTelaCheia.toggled.connect(_telaCheia)
	sessao = LocalSession.new(p1)
	mundo.mapEntered.connect(_teleportado)
	mundo.npcChanged.connect(_npcMudou)
	mundo.npcTalked.connect(_npcFalou)
	mundo.floorItemAdded.connect(_itemCaiu)
	mundo.floorItemRemoved.connect(_itemSaiu)
	mundo.mobSpawned.connect(_mobNasceu)
	mundo.mobWalked.connect(_mobAndou)
	mundo.mobDied.connect(_morreu)
	mundo.playerHitMob.connect(_golpe)
	mundo.mobHitPlayer.connect(_golpeNoJogador)
	sessao.entered.connect(_entrou)
	sessao.died.connect(_jogadorMorreu)
	sessao.respawned.connect(_jogadorReviveu)
	sessao.leveledUp.connect(_subiuDeNivel)
	sessao.statusChanged.connect(_atualizarBarras.unbind(2))
	sessao.pickedUp.connect(_pegou)
	sessao.pickupFailed.connect(_naoPegou)
	sessao.messaged.connect(_avisoDoServidor)
	sessao.equipChanged.connect(jogador.equipar)
	sessao.equipChanged.connect(_atualizarInventario.unbind(3))
	sessao.itemChanged.connect(_atualizarInventario.unbind(2))
	jogador.interrompido.connect(_interrompido)
	_criarInventario()
	_criarInfoSelecionado()
	_criarBarras()
	_criarAvisoMorte()
	_criarCirculoMira()
	_criarFade()
	for item in ITENS_INICIAIS:
		p1.addItem(item, ITENS_INICIAIS[item])
	# chegam o estado do jogador (o entered) e o mapa (o mapEntered, que o mostra)
	sessao.enter(mundo, UiChannel.new(box), TranslationServer.get_locale())


## O estado do jogador chegou (sessao.entered): mostra o que ele veste, tem e é.
func _entrou() -> void:
	jogador.genero = 'female' if sessao.female else 'male'
	_mostrarEquipamento()
	_atualizarBarras()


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


## O resto das barras muda pelo sessao.statusChanged; a invencibilidade acaba
## sozinha, pelo relógio, sem aviso do servidor.
func _process(_delta: float) -> void:
	if sessao.isInvincible() != _invencivel:
		_atualizarBarras()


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
	for mob: TmwMob in monstros.values():
		if mob.bodyCenter().distance_to(centro) > raioPx or mob in _pulados or not _presente(mob):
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
## agressivo (que ataca quem chega perto; só o servidor do gdMana diz) e 3 os
## outros. O servidor não conta quem cada monstro persegue.
func _prioridade(mob: TmwMob) -> int:
	if mob == selecionado:
		return 0
	if Time.get_ticks_msec() - _golpeouEm.get(mob.mobId, -GOLPE_RECENTE) < GOLPE_RECENTE:
		return 1
	if mundo.mobs.get(mob.mobId, {}).get('aggressive', false):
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
	for item in itensChao.values():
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
	if objetivo and not _presente(objetivo):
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
	var tileObjetivo := _tileDe(objetivo)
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
	return MapGrid.distance(tile, _tileDe(objetivo)) <= alcance


## O NPC aonde não dá para chegar perto (atrás de um balcão, ou noutra parte do
## mapa): parado no fim do caminho, se o [param tile] já é o mais perto a que
## se chega (o fim de um caminho novo dali), fala dali, a até AREA_NPC tiles.
func _falarDaqui(tile: Vector2i) -> bool:
	if acao != Acao.FALAR or jogador.andandoSozinho() or MapGrid.distance(tile, _tileDe(objetivo)) > AREA_NPC:
		return false
	var caminho := mapa.findPath(tile, _tileDe(objetivo))
	return caminho.is_empty() or caminho[-1] == tile


## O tile do [param ser] (o do item no chão é o dele: a origem fica no alto).
func _tileDe(ser: TmwBeing) -> Vector2i:
	return (ser as TmwFloorItem).cell if ser is TmwFloorItem else mapa.cellAt(ser.position)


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
	_tileObjetivo = _tileDe(ser)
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


## Um jogador golpeou um monstro (mundo.playerHitMob): o deste mostra a animação
## no jogador, e todo golpe mostra o número em cima do monstro ("errou" no
## dano 0). O dele com arco mostra o número quando a flecha chega (o aoAcertar
## do atacar), e a morte que ele causou espera junto (ver _morreu).
func _golpe(quem: String, mobId: int, dano: int, tipo: WorldChannel.Hit, intervalo: int) -> void:
	var mob: TmwMob = monstros.get(mobId)
	if not mob:
		return
	if quem == sessao.playerName:
		_acertosPendentes[mob] = _acertosPendentes.get(mob, 0) + 1
		jogador.atacar(mob, intervalo / 1000.0, _mostrarGolpe.bind(mob, dano, tipo, true))
	else:
		_mostrarGolpe(mob, dano, tipo)
	if mob == selecionado:
		_atualizarInfoSelecionado()


## O número do golpe em cima do [param mob]. O do jogador ([param dele]) que era o
## último pendente mostra a morte que esperava por ele.
func _mostrarGolpe(mob: TmwMob, dano: int, tipo: WorldChannel.Hit, dele := false) -> void:
	var cor := COR_CRITICO if tipo == WorldChannel.Hit.CRITICAL else COR_ERROU if tipo == WorldChannel.Hit.MISS else COR_DANO
	_mostrarTexto(str(dano) if dano else 'errou', cor, mob.position)
	if not dele or not _acertosPendentes.has(mob):
		return
	_acertosPendentes[mob] -= 1
	if _acertosPendentes[mob] <= 0:
		_acertosPendentes.erase(mob)
		_mostrarMorte(mob)


## Um monstro golpeou um jogador (mundo.mobHitPlayer): se foi este, o monstro
## mostra a animação, e o número pula do jogador, nas cores do ManaVerse.
func _golpeNoJogador(mobId: int, quem: String, dano: int, tipo: WorldChannel.Hit, intervalo: int) -> void:
	var mob: TmwMob = monstros.get(mobId)
	if quem != sessao.playerName or not mob:
		return
	_golpeouEm[mobId] = Time.get_ticks_msec()
	mob.attack(jogador.position, intervalo / 1000.0)
	var texto := str(dano) if dano else 'desviou' if tipo == WorldChannel.Hit.DODGE else 'errou'
	var cor := COR_DANO_NO_JOGADOR
	if tipo in [WorldChannel.Hit.CRITICAL, WorldChannel.Hit.DODGE]:
		cor = COR_CRITICO
	elif tipo == WorldChannel.Hit.MISS:
		cor = COR_ERROU_NO_JOGADOR
	_mostrarTexto(texto, cor, jogador.position)
	if mob == selecionado:
		_atualizarInfoSelecionado()


## O texto que pula de cima do ser na [param origem] (o NumeroDano).
func _mostrarTexto(texto: String, cor: Color, origem: Vector2) -> void:
	var numero := NumeroDano.new(texto, cor)
	# 16 pixels acima do pé, como o ManaVerse
	numero.position = origem + Vector2(0, TmwSprite.FOOT_Y - 16)
	add_child(numero)


## O monstro morreu (mundo.mobDied): sai da seleção e deixa de ser o objetivo na
## hora (o automático já passa ao próximo). Na tela, ele cai quando o dano que
## o matou aparece: com a flecha do jogador ainda voando, quando ela chega (no
## máximo em MORTE_MAX); senão, agora.
func _morreu(mobId: int) -> void:
	var mob: TmwMob = monstros.get(mobId)
	if not mob:
		return
	_mortos[mob] = true
	_golpeouEm.erase(mobId)
	if mob == selecionado:
		_selecionar(null)
	if mob == objetivo:
		_esquecerObjetivo()
	if _acertosPendentes.has(mob):
		get_tree().create_timer(MORTE_MAX).timeout.connect(_mostrarMorte.bind(mob))
	else:
		_mostrarMorte(mob)


## O monstro morto cai: o corpo no chão (TmwMob.corpse, pelo corpseTime) e o nó
## sai (ao renascer, o _mobNasceu cria outro, como o ManaVerse). Não faz nada
## se ele já caiu ou já renasceu.
# Sem tipo: o timer do _morreu pode chamar com o mob já liberado, e um
# parâmetro com tipo (mesmo Object) recusa objeto liberado antes do
# is_instance_valid.
func _mostrarMorte(mob) -> void:
	if not is_instance_valid(mob) or not _mortos.has(mob as TmwMob):
		return
	var m := mob as TmwMob
	_acertosPendentes.erase(m)
	_mortos.erase(m)
	var corpo := m.corpse()
	mapa.addBeing(corpo)
	get_tree().create_timer(m.corpseTime(roundi(mapa.tileSize.x * 1000.0 / m.speed))).timeout.connect(corpo.queue_free)
	if monstros.get(m.mobId) == m:
		monstros.erase(m.mobId)
	m.queue_free()


## Se o [param ser] está no jogo: visível e, se é monstro, vivo (o morto
## continua na tela até a flecha que o matou chegar, ver _morreu).
func _presente(ser: TmwBeing) -> bool:
	return is_instance_valid(ser) and ser.is_visible_in_tree() \
			and not (ser is TmwMob and _mortos.has(ser as TmwMob))


## O servidor deu o item do chão ao jogador (sessao.pickedUp): o nome do item
## sobe de cima dele (o aviso do ManaVerse).
func _pegou(item: int, quantidade: int) -> void:
	var nome := tr(TmwItems.nameOf(item) if TmwItems.has(item) else Registry.getItem(item).name)
	_mostrarTexto(nome + (' x%d' % quantidade if quantidade > 1 else ''), COR_PEGOU, jogador.position + Vector2(0, -32))


## O message do eAthena (sessao.messaged): sobe de cima do jogador.
func _avisoDoServidor(texto: String) -> void:
	_mostrarTexto(texto, COR_AVISO, jogador.position + Vector2(0, -32))


## O item ainda é de outro dono (sessao.pickupFailed).
func _naoPegou(_floorId: int) -> void:
	_mostrarTexto('O item é de outra pessoa.', COR_PEGOU, jogador.position + Vector2(0, -32))


## A ação pickup (o Z do pickUpItems do ManaVerse): pede o item do tile do
## jogador ou, sem ele, o primeiro em volta (a até 1 tile), menos os _pulados.
func _pegarPerto() -> void:
	if not _livre():
		return
	var tile := mapa.cellAt(jogador.position)
	var item: TmwFloorItem = null
	for celula in [tile] + _vizinhos(tile):
		var achado := _itemEm(celula)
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


## O item no chão no [param tile] (o de cima, se há mais de um; null = nenhum).
func _itemEm(tile: Vector2i) -> TmwFloorItem:
	var achado: TmwFloorItem = null
	for item in itensChao.values():
		if item.cell == tile and item.visible:
			achado = item
	return achado


## Os 8 tiles em volta do [param tile].
func _vizinhos(tile: Vector2i) -> Array[Vector2i]:
	var lista: Array[Vector2i] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			if x or y:
				lista.append(tile + Vector2i(x, y))
	return lista


## O jogador morreu (sessao.died): ele deita, esquece o que ia fazer, e o aviso
## de morte aparece, com uma frase sorteada.
func _jogadorMorreu() -> void:
	_esquecerObjetivo()
	_segurando = false
	_pararMira()
	_pararAuto()
	jogador.morrer()
	_fraseMorte.text = FRASES_MORTE.pick_random()
	avisoMorte.visible = true
	# o A do controle (a ui_accept) e o Enter apertam o botão com o foco
	_botaoReviver.grab_focus()


## O botão Reviver: pede ao servidor. A volta vem pelo sessao.respawned, e a troca
## de mapa, pelo mundo.mapEntered.
func _reviver() -> void:
	sessao.respawn()


## O jogador voltou (sessao.respawned): ele levanta, e o aviso some.
func _jogadorReviveu() -> void:
	avisoMorte.visible = false
	jogador.reviver()


## O jogador subiu de nível (sessao.leveledUp): o nível novo pula de cima da cabeça dele.
func _subiuDeNivel(nivel: int) -> void:
	_mostrarTexto('nível %d!' % nivel, COR_NIVEL, jogador.position + Vector2(0, -32))


## As ações move_* cancelaram o caminho: esquece o objetivo, o mouse segurado
## e o automático.
func _interrompido() -> void:
	_esquecerObjetivo()
	_segurando = false
	_pararMira()
	_pararAuto()


func _tileDoMouse() -> Vector2i:
	return mapa.cellAt(mapa.get_local_mouse_position())


## O ser (NPC ou monstro) com o mouse em cima, ou null.
func _serSobMouse() -> TmwBeing:
	for npc in npcs:
		if npc.hovered:
			return npc
	for mob in monstros.values():
		if mob.hovered and not _mortos.has(mob):
			return mob
	for item in itensChao.values():
		if item.hovered and item.visible:
			return item
	return null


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


## As barras do jogador, embaixo à esquerda: o nível e os pontos de atributo, e a
## vida, a mana e a exp, com os números por cima (como a janela de status do
## ManaVerse). Atualizadas pelo sessao.statusChanged (_atualizarBarras).
func _criarBarras() -> void:
	var painel := PanelContainer.new()
	painel.name = 'Barras'
	painel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	painel.offset_left = 8.0
	painel.offset_bottom = -8.0
	painel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override('separation', 2)
	painel.add_child(caixa)
	textoNivel = Label.new()
	caixa.add_child(textoNivel)
	barraVida = _criarBarra(caixa, COR_VIDA)
	barraMana = _criarBarra(caixa, COR_MANA)
	barraExp = _criarBarra(caixa, COR_EXP)
	$Interface.add_child(painel)
	# atrás da caixa de diálogo
	$Interface.move_child(painel, box.get_index())


func _criarBarra(caixa: VBoxContainer, cor: Color) -> ProgressBar:
	var barra := ProgressBar.new()
	barra.custom_minimum_size = Vector2(220, 16)
	barra.show_percentage = false
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0, 0, 0, 0.6)
	var cheio := StyleBoxFlat.new()
	cheio.bg_color = cor
	barra.add_theme_stylebox_override('background', fundo)
	barra.add_theme_stylebox_override('fill', cheio)
	var texto := Label.new()
	texto.name = 'Texto'
	texto.set_anchors_preset(Control.PRESET_FULL_RECT)
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texto.add_theme_font_size_override('font_size', 11)
	texto.add_theme_constant_override('outline_size', 3)
	texto.add_theme_color_override('font_outline_color', Color.BLACK)
	barra.add_child(texto)
	caixa.add_child(barra)
	return barra


func _atualizarBarras() -> void:
	if not barraVida:
		return
	_invencivel = sessao.isInvincible()
	textoNivel.text = 'Nível %d · %d pontos de atributo%s' % [sessao.getStat(Stat.BASE_LEVEL), sessao.getStat(Stat.STATUS_POINT),
			' · invencível' if _invencivel else '']
	var vida := sessao.getStat(Stat.HP)
	var vidaMax := sessao.getStat(Stat.MAX_HP)
	_mostrarBarra(barraVida, vida, vidaMax, 'Vida %d/%d' % [vida, vidaMax])
	var mana := sessao.getStat(Stat.SP)
	var manaMax := sessao.getStat(Stat.MAX_SP)
	_mostrarBarra(barraMana, mana, manaMax, 'Mana %d/%d' % [mana, manaMax])
	var exp_ := sessao.getStat(Stat.BASE_EXP)
	var proximo := sessao.getStat(Stat.NEXT_BASE_EXP)
	if proximo > 0:
		_mostrarBarra(barraExp, exp_, proximo, 'Exp %d/%d (%.1f%%)' % [exp_, proximo, 100.0 * exp_ / proximo])
	else:
		_mostrarBarra(barraExp, 1, 1, 'Exp %d (nível máximo)' % exp_)


func _mostrarBarra(barra: ProgressBar, valor: int, maximo: int, texto: String) -> void:
	barra.max_value = maxi(maximo, 1)
	barra.value = valor
	(barra.get_node('Texto') as Label).text = texto


## O aviso de morte, no meio da tela (o OkDialog do ManaVerse): a frase e o
## botão Reviver. Escondido até ele morrer.
func _criarAvisoMorte() -> void:
	avisoMorte = PanelContainer.new()
	avisoMorte.name = 'AvisoMorte'
	avisoMorte.visible = false
	avisoMorte.set_anchors_preset(Control.PRESET_CENTER)
	avisoMorte.grow_horizontal = Control.GROW_DIRECTION_BOTH
	avisoMorte.grow_vertical = Control.GROW_DIRECTION_BOTH
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override('separation', 8)
	avisoMorte.add_child(caixa)
	_fraseMorte = Label.new()
	_fraseMorte.custom_minimum_size = Vector2(260, 0)
	_fraseMorte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fraseMorte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caixa.add_child(_fraseMorte)
	_botaoReviver = Button.new()
	_botaoReviver.name = 'Reviver'
	_botaoReviver.text = 'Reviver'
	_botaoReviver.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_botaoReviver.pressed.connect(_reviver)
	caixa.add_child(_botaoReviver)
	$Interface.add_child(avisoMorte)


## Mostra o mapa em que o jogador está (o do mundo): o .tmx dele, os NPCs, os itens
## no chão e os monstros.
func _carregar() -> void:
	var inicio := Time.get_ticks_usec()
	_selecionar(null)
	_esquecerObjetivo()
	_segurando = false
	_pararMira()
	_pararAuto()
	jogador.parar()
	_limparNpcs()
	_limparItensChao()
	_limparMonstros()
	# o jogador está na fringe, que sai junto com o mapa antigo
	if jogador.get_parent() != self:
		jogador.reparent(self, false)
	_mapaNaTela = mundo.mapId
	var cena := TmwData.path(CENA % _mapaNaTela)
	var pelaCena := usarCena and TmwData.hasScene(cena)
	if pelaCena:
		mapa.loadScene(cena)
	else:
		mapa.loadTmx(TmwData.path(TMX % _mapaNaTela))
	var fimMapa := Time.get_ticks_usec()
	var tamanho := mapa.mapSize * mapa.tileSize
	camera.limit_right = tamanho.x
	camera.limit_bottom = tamanho.y
	mapa.addBeing(jogador)

	var quantos := _criarNpcs()
	_criarItensChao()
	var fimNpcs := Time.get_ticks_usec()
	var quantosMonstros := _criarMonstros()
	var fim := Time.get_ticks_usec()

	print('mapa %s: %s, %dx%d tiles, %d NPCs com sprite de %d, %d monstros' % [_mapaNaTela, mapa.properties.get('name', '?'),
			mapa.mapSize.x, mapa.mapSize.y, quantos, mundo.npcs.size(), quantosMonstros])
	if medirTroca:
		print('  carregado em %.1f ms (mapa %.1f, NPCs %.1f, monstros %.1f)' % [(fim - inicio) / 1000.0,
				(fimMapa - inicio) / 1000.0, (fimNpcs - fimMapa) / 1000.0, (fim - fimNpcs) / 1000.0])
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
	if not _mapaNaTela:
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
	if mapId == _mapaNaTela:
		jogador.parar()
		_porJogador(cell)
		return
	_trocando = true
	await _escurecer(1.0)
	# mesmo se outro warp voltou ao mapa da tela: os avisos dele, no meio, se
	# perderam (e o jogador.parar(): o caminho era do mapa antigo)
	_carregar()
	jogador.parar()
	_porJogador(_destinoCell)
	_trocando = false
	@warning_ignore("missing_await")
	_escurecer(0.0)


## Leva o preto do fade até [param alfa] (0 = aberto, 1 = tudo preto): FADE
## segundos de um ao outro (menos, se começar no meio). Um novo fade substitui
## o que estiver em andamento (um warp enquanto a tela clareia).
func _escurecer(alfa: float) -> void:
	if _tweenFade:
		_tweenFade.kill()
	_materialFade.set_shader_parameter('circular', fadeCircular)
	var atual: float = _materialFade.get_shader_parameter('progresso')
	_tweenFade = create_tween()
	_tweenFade.tween_method(_progressoFade, atual, alfa, FADE * absf(alfa - atual))
	await _tweenFade.finished


func _progressoFade(valor: float) -> void:
	_materialFade.set_shader_parameter('progresso', valor)
	_centralizarFade()


## O círculo do fadeCircular fica no meio do corpo do jogador (16 pixels acima do
## pé), na tela, que muda com a câmera e o jogador andando.
func _centralizarFade() -> void:
	if not _materialFade or _materialFade.get_shader_parameter('progresso') <= 0.0:
		return
	_materialFade.set_shader_parameter('centro', jogador.get_global_transform_with_canvas() * Vector2(0, TmwSprite.FOOT_Y - 16))
	_materialFade.set_shader_parameter('tamanho', _fade.size)


func _criarFade() -> void:
	var camada := CanvasLayer.new()
	camada.name = 'Fade'
	camada.layer = 100  # por cima da Interface (layer 1)
	_fade = ColorRect.new()
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_materialFade = ShaderMaterial.new()
	_materialFade.shader = preload('res://testes/fadeCircular.gdshader')
	_materialFade.set_shader_parameter('progresso', 0.0)
	_fade.material = _materialFade
	camada.add_child(_fade)
	add_child(camada)


## O NPC visível mais perto do ponto à frente do jogador, até ALCANCE tiles dele.
func _npcAlvo() -> TmwNpc:
	var ponto: Vector2 = jogador.position + jogador.frente() * FRENTE
	var tile := mapa.cellAt(jogador.position)
	var melhor: TmwNpc = null
	var melhorDist := INF
	for npc in npcs:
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


## Se os avisos do mundo são do mapa da tela. No fade da troca, ainda não: são
## do mapa novo, que o _carregar lê inteiro depois.
func _naTela() -> bool:
	return mundo.mapId == _mapaNaTela


## Um TmwNpc por NPC do mundo, se o cliente conhece o sprite dele. Devolve
## quantos.
func _criarNpcs() -> int:
	for info: Dictionary in mundo.npcs.values():
		var npc := TmwNpc.new()
		npc.sprite = info.sprite
		if not npc.hasSprite():
			npc.free()
			continue
		npc.name = info.id
		npc.npcId = info.id
		npc.displayName = info.name
		npc.position = mapa.cellCenter(info.cell)
		npc.visible = info.enabled
		mapa.addBeing(npc)
		npcs.append(npc)
	return npcs.size()


## O servidor ligou ou desligou um NPC (mundo.npcChanged).
func _npcMudou(npcId: String, ligado: bool) -> void:
	if not _naTela():
		return
	for npc in npcs:
		if npc.npcId == npcId:
			npc.visible = ligado


## Um NPC falou sobre a cabeça (mundo.npcTalked; o npcTalk do servidor).
func _npcFalou(npcId: String, texto: String) -> void:
	if not _naTela():
		return
	for npc in npcs:
		if npc.npcId == npcId:
			npc.say(texto)


## Tira os NPCs do mapa da tela.
func _limparNpcs() -> void:
	_destacar(null)
	for npc in npcs:
		npc.queue_free()
	npcs.clear()


## Um TmwFloorItem por item no chão do mundo (os que caem e saem depois vêm
## pelos sinais dele).
func _criarItensChao() -> void:
	for info: Dictionary in mundo.floorItems.values():
		_itemCaiu(info)


## Um item caiu no chão (mundo.floorItemAdded): [param info] é o do
## Map.floorItemList.
func _itemCaiu(info: Dictionary) -> void:
	if not _naTela():
		return
	var item := TmwFloorItem.new()
	item.floorId = info.id
	item.item = info.item
	item.amount = info.amount
	item.name = 'item_%d' % info.id
	mapa.addBeing(item)
	item.place(mapa, info.cell, info.sub)
	itensChao[info.id] = item


## Um item saiu do chão (mundo.floorItemRemoved): pego por alguém ou sumido.
## Some na hora (o _presente e o _itemEm já não o veem) e sai no fim do quadro.
func _itemSaiu(floorId: int) -> void:
	var item: TmwFloorItem = itensChao.get(floorId)
	if not item:
		return
	itensChao.erase(floorId)
	if item == selecionado:
		_selecionar(null)
	item.visible = false
	item.queue_free()


## Um TmwMob por monstro vivo do mundo, mexido depois pelos sinais dele.
## Devolve quantos.
func _criarMonstros() -> int:
	for info: Dictionary in mundo.mobs.values():
		_mobNasceu(info)
	return monstros.size()


## Um monstro nasceu ou renasceu (mundo.mobSpawned): [param info] é o do
## Map.mobList. O nó do que renasce antes do corpo cair é reaproveitado.
func _mobNasceu(info: Dictionary) -> void:
	if not _naTela():
		return
	var mob: TmwMob = monstros.get(info.id)
	if not mob:
		if _semSprite.has(info.mobClass):
			return
		mob = TmwMob.new()
		mob.monster = info.mobClass
		if not mob.hasSprite():
			push_warning('testePraiaPorto: monstro %d sem sprite no monsters.xml' % info.mobClass)
			_semSprite[info.mobClass] = true
			mob.free()
			return
		mob.mobId = info.id
		mob.name = 'mob_%d' % info.id
		mapa.addBeing(mob)
		monstros[info.id] = mob
	_mortos.erase(mob)
	_acertosPendentes.erase(mob)
	mob.speed = mapa.tileSize.x * 1000.0 / maxi(info.speed, 1)
	mob.position = mapa.cellCenter(info.cell)
	mob.visible = true
	_mobAndou(info.id, info.path)


## Um monstro anda (mundo.mobWalked): o caminho começa no próximo tile.
func _mobAndou(mobId: int, caminho: Array[Vector2i]) -> void:
	var mob: TmwMob = monstros.get(mobId)
	if not mob:
		return
	var pontos := PackedVector2Array()
	for cell in caminho:
		pontos.append(mapa.cellCenter(cell))
	mob.walk(pontos)


## Tira os monstros da tela (os nós saem com o mapa antigo).
func _limparMonstros() -> void:
	for mob in monstros.values():
		mob.queue_free()
	monstros.clear()
	_mortos.clear()
	_golpeouEm.clear()
	_acertosPendentes.clear()


## Tira os itens do chão da tela.
func _limparItensChao() -> void:
	for item in itensChao.values():
		item.queue_free()
	itensChao.clear()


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
	var ser := _serSobMouse()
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


## O painel do inventário, à direita, embaixo do botão da tela cheia. A lista
## não pega o foco: as setas continuam andando, e o Enter, falando.
func _criarInventario() -> void:
	inventario = PanelContainer.new()
	inventario.name = 'Inventario'
	inventario.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	inventario.offset_left = -360.0
	inventario.offset_top = 48.0
	inventario.offset_right = -8.0
	inventario.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var caixa := VBoxContainer.new()
	inventario.add_child(caixa)
	var titulo := Label.new()
	titulo.text = 'Inventário (direito: largar 1, Shift: todos)'
	caixa.add_child(titulo)
	listaItens = ItemList.new()
	listaItens.focus_mode = Control.FOCUS_NONE
	listaItens.auto_height = true
	listaItens.fixed_icon_size = Vector2i(32, 32)
	# o botão direito (largar) também chega ao item_clicked
	listaItens.allow_rmb_select = true
	listaItens.item_clicked.connect(_clicarItem)
	caixa.add_child(listaItens)
	$Interface.add_child(inventario)
	# atrás da caixa de diálogo
	$Interface.move_child(inventario, box.get_index())


## Um item por linha, como o cliente mostra (o ícone e o nome do items.xml,
## com a descrição e o efeito na dica), e os equipados marcados.
func _atualizarInventario() -> void:
	listaItens.clear()
	for id in sessao.items:
		var nome := TmwItems.nameOf(id)
		if not nome:
			nome = Registry.getItem(id).name
		var texto := tr(nome)
		if sessao.items[id] > 1:
			texto += ' x%d' % sessao.items[id]
		if sessao.isEquipped(id):
			texto = '[E] ' + texto
		var icone := TmwItems.iconOf(id)
		# sem ícone, um vazio do mesmo tamanho (os nomes ficam alinhados)
		if not icone:
			icone = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
		var i := listaItens.add_item(texto, icone)
		listaItens.set_item_metadata(i, id)
		var dados := TmwItems.infoOf(id)
		if dados:
			var dica := tr(dados.description)
			if dados.effect:
				dica += '\n' + dados.effect
			listaItens.set_item_tooltip(i, dica)
		if sessao.isEquipped(id):
			listaItens.set_item_custom_fg_color(i, Color.GOLD)


## O clique pede ao servidor: equipa (ou tira, se já está equipado) o que se
## equipa e usa o que se usa, e o botão direito larga um no chão (com o Shift,
## todos). O servidor recusa o que não pode (conversando, gênero do item, o
## equipamento que não se larga).
func _clicarItem(indice: int, _posicao: Vector2, botao: int) -> void:
	var id: int = listaItens.get_item_metadata(indice)
	if botao == MOUSE_BUTTON_RIGHT:
		sessao.dropItem(id, sessao.items.get(id, 0) if Input.is_key_pressed(KEY_SHIFT) else 1)
		return
	if botao != MOUSE_BUTTON_LEFT:
		return
	if sessao.isEquipped(id):
		sessao.unequip(id)
	elif TmwItems.isEquipment(id):
		sessao.equip(id)
	elif _livre():
		sessao.useItem(id)


## O que o jogador já tem equipado ao entrar (o resto vem pelo equipChanged).
func _mostrarEquipamento() -> void:
	var posicoes: Dictionary[int, int] = {}
	for loc in sessao.equipment:
		var item := sessao.equipment[loc]
		posicoes[item] = posicoes.get(item, 0) | loc
	for item in posicoes:
		jogador.equipar(item, posicoes[item])
	_atualizarInventario()


## O número do dano que pula de cima do ser, como o addTextSplashEffect do
## ManaVerse: sobe, cai, quica e some em 2 s, desbotando no último segundo.
## As contas são as da partícula de lá, que anda 100 vezes por segundo.
class NumeroDano extends Node2D:
	const PASSO := 0.01
	const VIDA := 2.0
	const DESBOTAR := 1.0
	const GRAVIDADE := 0.1
	const QUIQUE := 0.5
	const SIN45 := 0.707106781

	## A posição (x, y no chão e z de altura) e a velocidade por passo.
	var _pos := Vector3.ZERO
	var _vel := Vector3.ZERO
	var _tempo := 0.0
	var _resto := 0.0
	var _texto: Label

	func _init(texto: String, cor: Color) -> void:
		z_index = 100  # por cima do mapa e dos seres
		_vel = Vector3((randi() % 100 - 50) / 200.0, (randi() % 100 - 50) / 200.0, (randi() % 100) / 200.0 + 4.0)
		_texto = Label.new()
		_texto.text = texto
		_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_texto.add_theme_font_size_override('font_size', 11)
		_texto.add_theme_color_override('font_color', cor)
		_texto.add_theme_constant_override('outline_size', 3)
		_texto.add_theme_color_override('font_outline_color', Color.BLACK)
		_texto.size = Vector2(80, 16)
		_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_texto)
		_mostrar()

	func _process(delta: float) -> void:
		_tempo += delta
		_resto += delta
		while _resto >= PASSO:
			_resto -= PASSO
			_vel.z -= GRAVIDADE
			_pos += Vector3(_vel.x, _vel.y * SIN45, _vel.z * SIN45)
			if _pos.z < 0.0:
				_pos.z *= -QUIQUE
				_vel *= QUIQUE
				_vel.z = -_vel.z
		if _tempo >= VIDA:
			queue_free()
			return
		modulate.a = clampf((VIDA - _tempo) / DESBOTAR, 0.0, 1.0)
		_mostrar()

	## O texto centrado no ponto, subindo com a altura.
	func _mostrar() -> void:
		_texto.position = Vector2(_pos.x - _texto.size.x / 2.0, _pos.y - _pos.z - _texto.size.y)
