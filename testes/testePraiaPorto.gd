extends Node2D
## Abre o mapa 007 (Praia do Porto) do TMW-BR pelo TmxMap, com o jogador
## andando e colidindo e os NPCs do mapa. As ações move_* do projeto (setas,
## WASD, direcional ou analógico do controle) andam, a roda dá zoom, o 0 volta
## para o zoom 1 e o F11 (ou o botão) liga a tela cheia com zoom 4x.
##
## Mouse (o caminho desvia das paredes, pelo TmxMap.findPath):
## - clique: anda até o tile. Segurando, o destino segue o mouse.
## - clique num NPC: conversa (se estiver longe, vai até ele antes).
## - botão direito: um monstro com o corpo até RAIO_MIRA tiles do mouse vira o
##   alvo (marcado em vermelho): o já marcado, senão quem está atacando o p1,
##   senão um agressivo, senão o mais perto do mouse (ver _prioridade). O
##   jogador vai até ele para atacar, seguindo-o se ele andar. No alcance da
##   arma (p1.attackRange), a cena pede o ataque ao servidor (monstros.atacar),
##   que golpeia enquanto ele estiver perto. A cada golpe (sinal golpe), o
##   jogador mostra a animação (com arco, a flecha voa: TmwMissile), e o número
##   do dano pula do monstro (NumeroDano). Sem monstro no círculo, nada muda.
##   Segurando o botão, sem alvo (ele morreu), mira de novo no mouse. O
##   círculo só aparece (enquanto segura) com Depurar > Formas de Colisão
##   Visíveis.
## - Shift + clique: só seleciona (o nome e os números do monstro aparecem
##   embaixo das dicas); no vazio, tira a seleção (o Esc também tira).
## - clique num item no chão: vai até ele (a até 1 tile) e pede ao servidor
##   para pegar (monstros.chao.pegar). O Z pega o item do tile do jogador ou,
##   sem ele, um em volta (como o ManaVerse).
## As ações move_* cancelam o caminho e o alvo.
##
## Sem mouse, a ação interact (A do controle, Enter ou Espaço) fala com o NPC
## destacado: o mais perto da frente do jogador, até ALCANCE. Na conversa, o
## direcional escolhe a opção e o A (que também está na ui_accept) avança.
##
## Os NPCs são os do servidor (server/npcsTmwBr/007_PraiaPorto/praiaPorto.tscn,
## um Map do gdMana com o jogador p1): para cada ScriptNode com aparência, a cena
## cria um TmwNpc (só o visual e o clique) no tile dele, que some e aparece
## junto com o ScriptNode (disableNpc/enableNpc). A conversa vai para a
## DialogBox pelo UiChannel, e o jogador não anda enquanto ela está aberta.
##
## Os monstros vêm do _mobs.txt do mapa: o servidorMonstros.gd faz o papel do
## servidor (spawn, passeio aleatório do tmwa, golpes, morte, exp, drops,
## renascimento e a IA: o revide e o agressivo, que persegue e ataca), e cada
## um é um TmwMob. O golpe do monstro (sinal golpeNoJogador) mostra a animação
## dele e o número em cima do jogador. Os drops caem no chão (TmwFloorItem, no
## monstros.chao), e quem mais bateu tem a vez de pegar.
##
## Morte: no p1.died, o jogador fica deitado e aparece o aviso, com o botão
## Reviver (p1.respawn), que o leva ao ponto de retorno, o hospital (p1.saveMap,
## no 007-4). Embaixo, à esquerda, as barras de vida, mana e exp do p1, com o
## nível e os pontos de atributo; o p1.leveledUp mostra o nível novo em cima dele.
##
## Warps: o servidor tem os mapas 007 e 007-4 (Vila dos Pescadores, o interior
## das casas), irmãos em Servidor, com os warps (WarpNode) dos _warps.txt. A
## cada tile novo do jogador, a cena avisa o servidor (p1.moveTo), que decide
## se é um warp. No sinal p1.warped, a cena (com a tela escura) troca o .tmx, os NPCs e os
## monstros pelos do mapa em que o p1 está agora (client/tmwBr/maps/<id>.tmx
## e o _mobs.txt ao lado da cena do Map). O jogador começa no p1.cell, na
## frente do hospital.
##
## Inventário (à direita; I mostra e esconde): o clique num item pede ao
## servidor para equipar ou tirar (p1.equip/unequip) ou para usar (p1.useItem).
## O p1 começa com os ITENS_INICIAIS, e o que o servidor equipa aparece no
## jogador pelo sinal p1.equipChanged.

const Item = Enums.Item
const ServidorMonstros := preload("res://testes/servidorMonstros.gd")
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
}
const TMX := 'res://client/tmwBr/maps/%s.tmx'
## A cena montada pelo client/tmwBr/bakeTmx.gd (ver usarCena).
const CENA := 'res://client/tmwBr/maps/%s.scn'

## Carrega o mapa pela cena montada (CENA), se ela existe; desligado, monta
## na hora pelo .tmx (TMX). Para comparar o tempo da troca de mapa.
@export var usarCena := true
## Mostra no console quanto a troca de mapa levou: o _carregar (por partes) e
## até o primeiro quadro do mapa novo ser desenhado.
@export var medirTroca := true
## Duração do fade da troca de mapa, em segundos (para escurecer e para clarear).
const FADE := 0.15
const ZOOM_MIN := 0.125
const ZOOM_MAX := 8.0
const ZOOM_TELA_CHEIA := 4.0
## Distância máxima (do pé do jogador ao do NPC) para falar sem o mouse: 2 tiles.
const ALCANCE := 64.0
## O ponto que decide o NPC mais perto fica esta distância à frente do jogador,
## para preferir quem está na frente a quem está atrás.
const FRENTE := 24.0
## Raio da mira do botão direito, em tiles (ver _mirarEm).
const RAIO_MIRA := 2.0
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

@onready var mapa: TmxMap = $Mapa
@onready var jogador: CharacterBody2D = $Jogador
@onready var camera: Camera2D = $Jogador/Camera2D
@onready var p1: PlayerServer = $"Servidor/007/p1"
@onready var box: DialogBox = $Interface/DialogBox
@onready var info: Label = $Interface/Info
@onready var botaoTelaCheia: CheckButton = $Interface/TelaCheia

## O mapa do servidor que está na tela (o do p1).
var servidor: Map
## Zoom da janela, para voltar a ele quando sai da tela cheia.
var zoomJanela := Vector2.ONE
## Os NPCs criados por _criarNpcs.
var npcs: Array[TmwNpc] = []
## O NPC destacado, com quem a ação interact fala (null = ninguém perto).
var alvo: TmwNpc
## O servidor de monstros do mapa da tela (um por mapa).
var monstros: ServidorMonstros
## O painel do inventário e a lista dos itens do p1 (ver _criarInventario).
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
## O último ser até onde não deu para chegar: segurando o botão direito, a
## mira não volta a ele (senão, tentaria a cada quadro).
var _semCaminho: TmwBeing
## O círculo da mira, para depurar (ver _mirarEm).
var _circuloMira: Node2D
## O preto do fade, por cima de tudo (ver _teleportado).
var _fade: ColorRect
var _tweenFade: Tween
## Trocando de mapa (no fade): o jogador não anda nem clica. O destino é o do
## último warp, se vier outro no meio do fade.
var _trocando := false
var _destinoMapa: Map
var _destinoCell := Vector2i.ZERO
## As barras do p1 (ver _criarBarras): vida, mana e exp, e o texto do nível.
var barraVida: ProgressBar
var barraMana: ProgressBar
var barraExp: ProgressBar
var textoNivel: Label
## O aviso de morte, com a frase e o botão Reviver (ver _criarAvisoMorte).
var avisoMorte: PanelContainer
var _fraseMorte: Label
var _botaoReviver: Button


func _ready() -> void:
	botaoTelaCheia.toggled.connect(_telaCheia)
	p1.channel = UiChannel.new(box)
	p1.lang = TranslationServer.get_locale()
	p1.warped.connect(_teleportado)
	p1.died.connect(_jogadorMorreu)
	p1.respawned.connect(_jogadorReviveu)
	p1.leveledUp.connect(_subiuDeNivel)
	jogador.genero = 'female' if p1.isFemale() else 'male'
	jogador.interrompido.connect(_interrompido)
	_criarInventario()
	_criarInfoSelecionado()
	_criarBarras()
	_criarAvisoMorte()
	_criarCirculoMira()
	_criarFade()
	_mostrarEquipamento()
	p1.equipChanged.connect(jogador.equipar)
	p1.equipChanged.connect(_atualizarInventario.unbind(3))
	p1.itemChanged.connect(_atualizarInventario.unbind(3))
	for item in ITENS_INICIAIS:
		p1.addItem(item, ITENS_INICIAIS[item])
	_carregar(p1.get_parent() as Map)
	_porJogador(p1.cell)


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
		# o servidor decide se o tile é de um warp (e aí chama o _teleportado)
		p1.moveTo(mapa.cellAt(jogador.position))


func _process(_delta: float) -> void:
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


## O clique direito em [param centro] (coordenadas globais): vira alvo um
## monstro com o corpo até RAIO_MIRA tiles do centro, o de menor _prioridade
## e, entre eles, o mais perto do centro, menos o [param ignorar]. Ninguém no
## círculo = nada muda. Com Depurar > Formas de Colisão Visíveis, mostra o
## círculo até soltar o botão.
func _mirarEm(centro: Vector2, ignorar: TmwBeing = null) -> void:
	_circuloMira.global_position = centro
	_circuloMira.visible = get_tree().debug_collisions_hint
	var raio := RAIO_MIRA * mapa.tileSize.x
	var melhor: TmwMob = null
	var melhorDist := INF
	var melhorPrioridade := 99
	for mob in monstros.monstros:
		var dist := mob.bodyCenter().distance_to(centro)
		if dist > raio or mob == ignorar or not mob.is_visible_in_tree():
			continue
		var prioridade := _prioridade(mob)
		if prioridade < melhorPrioridade or (prioridade == melhorPrioridade and dist < melhorDist):
			melhor = mob
			melhorDist = dist
			melhorPrioridade = prioridade
	if not melhor:
		return
	_selecionar(melhor, COR_ATAQUE)
	# o mesmo alvo: segue o ataque, sem pedir de novo ao servidor
	if objetivo != melhor or acao != Acao.ATACAR:
		_irAte(melhor, Acao.ATACAR)


## A preferência da mira (menor = melhor): 0 é o já marcado (o alvo, ou o do
## Shift + clique), 1 quem tem o p1 de alvo (atacando ou indo atacar), 2 o
## agressivo (que ataca quem chega perto) e 3 os outros. O alvo e o modo vêm
## do servidor de monstros (ver o _mirarEm).
func _prioridade(mob: TmwMob) -> int:
	if mob == selecionado:
		return 0
	var st: StatusMonstro = monstros.status.get(mob)
	if st and st.alvo == p1:
		return 1
	if st and st.mode & ServidorMonstros.MODE_AGGRESSIVE:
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
		_mirarEm(get_global_mouse_position(), _semCaminho)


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
	if objetivo and not (is_instance_valid(objetivo) and objetivo.is_visible_in_tree()):
		_esquecerObjetivo()
	if not objetivo:
		return
	var tile := mapa.cellAt(jogador.position)
	if _perto(tile):
		# termina o passo no centro do tile, como no TMW
		if jogador.andandoSozinho() and jogador.destino() != mapa.cellCenter(tile):
			jogador.andarPor(PackedVector2Array([mapa.cellCenter(tile)]))
		if jogador.andandoSozinho():
			return
		jogador.olharPara(objetivo.position)
		if acao == Acao.FALAR:
			var npc := objetivo as TmwNpc
			_esquecerObjetivo()
			@warning_ignore("missing_await")
			_falar(npc)
		elif acao == Acao.PEGAR:
			var item := objetivo as TmwFloorItem
			_esquecerObjetivo()
			monstros.chao.pegar(p1, item)
		elif not _noAlcance:
			_noAlcance = true
			monstros.atacar(p1, objetivo as TmwMob)
		return
	_noAlcance = false
	var tileObjetivo := _tileDe(objetivo)
	if tileObjetivo != _tileObjetivo:
		_caminharAte(tileObjetivo)
	elif not jogador.andandoSozinho():
		# chegou ao fim do caminho e não ficou perto: não tem como chegar
		print('não dá para chegar até %s' % objetivo.displayName)
		_semCaminho = objetivo
		_esquecerObjetivo()


## Se do [param tile] o jogador já alcança o objetivo (para a ação dele).
func _perto(tile: Vector2i) -> bool:
	if acao == Acao.FALAR:
		return mapa.cellCenter(tile).distance_to(objetivo.position) <= ALCANCE
	var d := (_tileDe(objetivo) - tile).abs()
	# o item se pega a até 1 tile (o clif_parse_TakeItem)
	return maxi(d.x, d.y) <= (1 if acao == Acao.PEGAR else p1.attackRange)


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
	if monstros:
		monstros.pararAtaque(p1)


## O servidor deu um golpe (sinal golpe): o do p1 mostra a animação no jogador,
## e todo golpe mostra o número em cima do monstro ("errou" no dano 0).
func _golpe(jogadorServidor: PlayerServer, mob: TmwMob, dano: int, tipo: Batalha.Golpe) -> void:
	if jogadorServidor == p1:
		jogador.atacar(mob.position, p1.amotion / 1000.0, mob)
	var cor := COR_CRITICO if tipo == Batalha.Golpe.CRITICO else COR_ERROU if tipo == Batalha.Golpe.ERROU else COR_DANO
	_mostrarTexto(str(dano) if dano else 'errou', cor, mob.position)
	if mob == selecionado:
		_atualizarInfoSelecionado()


## Um monstro golpeou um jogador (sinal golpeNoJogador): o monstro mostra a
## animação, e, se foi no p1, o número pula do jogador, nas cores do ManaVerse.
func _golpeNoJogador(mob: TmwMob, jogadorServidor: PlayerServer, dano: int, tipo: Batalha.Golpe) -> void:
	if jogadorServidor != p1:
		return
	mob.attack(jogador.position, monstros.status[mob].amotion / 1000.0)
	var texto := str(dano) if dano else 'desviou' if tipo == Batalha.Golpe.DESVIOU else 'errou'
	var cor := COR_DANO_NO_JOGADOR
	if tipo in [Batalha.Golpe.CRITICO, Batalha.Golpe.DESVIOU]:
		cor = COR_CRITICO
	elif tipo == Batalha.Golpe.ERROU:
		cor = COR_ERROU_NO_JOGADOR
	_mostrarTexto(texto, cor, jogador.position)
	if mob == selecionado:
		_atualizarInfoSelecionado()


## O texto que pula de cima do pé [param pe] (o NumeroDano).
func _mostrarTexto(texto: String, cor: Color, pe: Vector2) -> void:
	var numero := NumeroDano.new(texto, cor)
	# 16 pixels acima do pé, como o ManaVerse
	numero.position = pe + Vector2(0, -16)
	add_child(numero)


## O monstro morreu (sinal morreu): sai da seleção.
func _morreu(mob: TmwMob) -> void:
	if mob == selecionado:
		_selecionar(null)


## O servidor deu o item do chão a um jogador (sinal chao.pegou): no p1, o
## nome do item sobe de cima dele (o aviso do ManaVerse).
func _pegou(jogadorServidor: PlayerServer, item: int, quantidade: int) -> void:
	if jogadorServidor != p1:
		return
	var nome := tr(TmwItems.nameOf(item) if TmwItems.has(item) else Registry.getItem(item).name)
	_mostrarTexto(nome + (' x%d' % quantidade if quantidade > 1 else ''), COR_PEGOU, jogador.position + Vector2(0, -32))


## O item ainda é de outro dono (sinal chao.naoPegou).
func _naoPegou(jogadorServidor: PlayerServer, _item: int) -> void:
	if jogadorServidor == p1:
		_mostrarTexto('O item é de outra pessoa.', COR_PEGOU, jogador.position + Vector2(0, -32))


## O Z (o pickUpItems do ManaVerse): pede o item do tile do jogador ou, sem
## ele, o primeiro em volta (a até 1 tile).
func _pegarPerto() -> void:
	if not _livre():
		return
	var tile := mapa.cellAt(jogador.position)
	var item := monstros.chao.itemEm(tile)
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not item:
				item = monstros.chao.itemEm(tile + Vector2i(x, y))
	if item:
		monstros.chao.pegar(p1, item)


## O p1 morreu (p1.died): o jogador deita, esquece o que ia fazer, e o aviso
## de morte aparece, com uma frase sorteada.
func _jogadorMorreu() -> void:
	_esquecerObjetivo()
	_segurando = false
	_pararMira()
	jogador.morrer()
	_fraseMorte.text = FRASES_MORTE.pick_random()
	avisoMorte.visible = true
	# o A do controle (a ui_accept) e o Enter apertam o botão com o foco
	_botaoReviver.grab_focus()


## O botão Reviver: pede ao servidor. A volta vem pelo p1.respawned, e a troca
## de mapa, pelo p1.warped.
func _reviver() -> void:
	p1.respawn()


## O p1 voltou (p1.respawned): o jogador levanta, e o aviso some.
func _jogadorReviveu() -> void:
	avisoMorte.visible = false
	jogador.reviver()


## O p1 subiu de nível (p1.leveledUp): o nível novo pula de cima da cabeça dele.
func _subiuDeNivel(nivel: int) -> void:
	_mostrarTexto('nível %d!' % nivel, COR_NIVEL, jogador.position + Vector2(0, -32))


## As ações move_* cancelaram o caminho: esquece o objetivo e o mouse segurado.
func _interrompido() -> void:
	_esquecerObjetivo()
	_segurando = false
	_pararMira()


func _tileDoMouse() -> Vector2i:
	return mapa.cellAt(mapa.get_local_mouse_position())


## O ser (NPC ou monstro) com o mouse em cima, ou null.
func _serSobMouse() -> TmwBeing:
	for npc in npcs:
		if npc.hovered:
			return npc
	if monstros:
		for mob in monstros.monstros:
			if mob.hovered:
				return mob
		for item in monstros.chao.itens:
			if item.hovered:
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
		infoSelecionado.text = 'Selecionado: monstro %s' % monstros.descrever(selecionado)
	elif selecionado is TmwFloorItem:
		infoSelecionado.text = 'Selecionado: item no chão %s (%d)' % [selecionado.displayName, (selecionado as TmwFloorItem).item]
	else:
		infoSelecionado.text = 'Selecionado: NPC %s' % selecionado.displayName


func _criarInfoSelecionado() -> void:
	infoSelecionado = info.duplicate() as Label
	infoSelecionado.name = 'Selecionado'
	infoSelecionado.offset_top = 56.0
	info.add_sibling(infoSelecionado)


## As barras do p1, embaixo à esquerda: o nível e os pontos de atributo, e a
## vida, a mana e a exp, com os números por cima (como a janela de status do
## ManaVerse). Atualizadas a cada quadro (_atualizarBarras).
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
	_atualizarBarras()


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
	var proximo := p1.nextBaseExp()
	textoNivel.text = 'Nível %d · %d pontos de atributo%s' % [p1.baseLevel, p1.statusPoint,
			' · invencível' if p1.isInvincible() else '']
	_mostrarBarra(barraVida, p1.hp, p1.maxHp, 'Vida %d/%d' % [p1.hp, p1.maxHp])
	_mostrarBarra(barraMana, p1.sp, p1.maxSp, 'Mana %d/%d' % [p1.sp, p1.maxSp])
	if proximo > 0:
		_mostrarBarra(barraExp, p1.baseExp, proximo, 'Exp %d/%d (%.1f%%)' % [p1.baseExp, proximo, 100.0 * p1.baseExp / proximo])
	else:
		_mostrarBarra(barraExp, 1, 1, 'Exp %d (nível máximo)' % p1.baseExp)


func _mostrarBarra(barra: ProgressBar, valor: int, maximo: int, texto: String) -> void:
	barra.max_value = maxi(maximo, 1)
	barra.value = valor
	(barra.get_node('Texto') as Label).text = texto


## O aviso de morte, no meio da tela (o OkDialog do ManaVerse): a frase e o
## botão Reviver. Escondido até o p1 morrer.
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


## Mostra o mapa do servidor [param map]: o .tmx dele, os NPCs e os monstros.
func _carregar(map: Map) -> void:
	var inicio := Time.get_ticks_usec()
	_selecionar(null)
	_esquecerObjetivo()
	_segurando = false
	_pararMira()
	jogador.parar()
	_limparNpcs()
	if monstros:
		monstros.queue_free()
	# o jogador está na fringe, que sai junto com o mapa antigo
	if jogador.get_parent() != self:
		jogador.reparent(self, false)
	servidor = map
	var pelaCena := usarCena and ResourceLoader.exists(CENA % map.name)
	if pelaCena:
		mapa.loadScene(CENA % map.name)
	else:
		mapa.loadTmx(TMX % map.name)
	var fimMapa := Time.get_ticks_usec()
	var tamanho := mapa.mapSize * mapa.tileSize
	camera.limit_right = tamanho.x
	camera.limit_bottom = tamanho.y
	mapa.addBeing(jogador)

	var quantos := _criarNpcs()
	var fimNpcs := Time.get_ticks_usec()
	monstros = ServidorMonstros.new()
	monstros.name = 'Monstros'
	monstros.mapaServidor = map
	monstros.golpe.connect(_golpe)
	monstros.golpeNoJogador.connect(_golpeNoJogador)
	monstros.morreu.connect(_morreu)
	add_child(monstros)
	var quantosMonstros := monstros.iniciar(mapa, map.scene_file_path.get_base_dir().path_join('_mobs.txt'))
	monstros.chao.pegou.connect(_pegou)
	monstros.chao.naoPegou.connect(_naoPegou)
	var fim := Time.get_ticks_usec()

	print('mapa %s: %s, %dx%d tiles, %d NPCs com sprite de %d, %d monstros' % [map.name, mapa.properties.get('name', '?'),
			mapa.mapSize.x, mapa.mapSize.y, quantos, servidor.npcs.size(), quantosMonstros])
	if medirTroca:
		print('  carregado em %.1f ms (mapa %.1f, NPCs %.1f, monstros %.1f)' % [(fim - inicio) / 1000.0,
				(fimMapa - inicio) / 1000.0, (fimNpcs - fimMapa) / 1000.0, (fim - fimNpcs) / 1000.0])
		@warning_ignore("missing_await")
		_medirPrimeiroQuadro(inicio)
	info.text = '%s (%s, %s)\nsetas/WASD/controle ou clique: andar · clique no NPC ou A/Enter/Espaço: falar · direito: atacar (segurando, o próximo) · clique no item ou Z: pegar · Shift + clique: selecionar · roda: zoom · 0: zoom 1 · F11: tela cheia · I: inventário' % [
			mapa.properties.get('name', '?'), mapa.tmxPath.get_file(), 'cena montada' if pelaCena else 'montado na hora']


## Põe o jogador no tile [param cell] (ou no livre mais perto dele).
func _porJogador(cell: Vector2i) -> void:
	jogador.position = mapa.cellCenter(_livreMaisPerto(cell))
	camera.reset_smoothing()


## Do [param inicio] da troca (Time.get_ticks_usec) até o fim do primeiro quadro
## desenhado com o mapa novo: inclui liberar o mapa antigo (o queue_free, no fim
## do quadro) e mandar as texturas para a placa de vídeo.
func _medirPrimeiroQuadro(inicio: int) -> void:
	await RenderingServer.frame_post_draw
	print('  primeiro quadro em %.1f ms' % ((Time.get_ticks_usec() - inicio) / 1000.0))


## O servidor levou o p1 (warp de tile ou do script de um NPC). No mesmo mapa,
## só põe o jogador no tile; em outro, troca o mapa com a tela escura (fade).
## Enquanto escurece, o jogador continua andando no mapa antigo (sem parar no
## warp); logo depois da troca, já pode andar no novo, enquanto a tela clareia.
func _teleportado(map: Map, cell: Vector2i) -> void:
	_destinoMapa = map
	_destinoCell = cell
	if _trocando:
		return  # a troca em andamento leva ao destino novo
	_esquecerObjetivo()
	_segurando = false
	_pararMira()
	if map == servidor:
		jogador.parar()
		_porJogador(cell)
		return
	_trocando = true
	await _escurecer(1.0)
	if _destinoMapa != servidor:
		_carregar(_destinoMapa)  # e o jogador.parar(): o caminho era do mapa antigo
	jogador.parar()
	_porJogador(_destinoCell)
	_trocando = false
	@warning_ignore("missing_await")
	_escurecer(0.0)


## Leva o preto do fade até a opacidade [param alfa]: FADE segundos do
## transparente ao preto (menos, se começar no meio). Um novo fade substitui o
## que estiver em andamento (um warp enquanto a tela clareia).
func _escurecer(alfa: float) -> void:
	if _tweenFade:
		_tweenFade.kill()
	_tweenFade = create_tween()
	_tweenFade.tween_property(_fade, 'color:a', alfa, FADE * absf(alfa - _fade.color.a))
	await _tweenFade.finished


func _criarFade() -> void:
	var camada := CanvasLayer.new()
	camada.name = 'Fade'
	camada.layer = 100  # por cima da Interface (layer 1)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	camada.add_child(_fade)
	add_child(camada)


## O NPC visível mais perto do ponto à frente do jogador, até ALCANCE dele.
func _npcAlvo() -> TmwNpc:
	var ponto: Vector2 = jogador.position + jogador.frente() * FRENTE
	var melhor: TmwNpc = null
	var melhorDist := INF
	for npc in npcs:
		if not npc.is_visible_in_tree() or jogador.position.distance_to(npc.position) > ALCANCE:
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


## Um TmwNpc por ScriptNode do servidor que tem sprite. Devolve quantos.
func _criarNpcs() -> int:
	for node in servidor.get_children():
		if node is not ScriptNode:
			continue
		var npc := TmwNpc.new()
		npc.sprite = node.sprite
		if not npc.hasSprite():
			npc.free()  # gatilhos (#regras) e warps não aparecem
			continue
		npc.name = node.name
		npc.npcId = node.name
		npc.displayName = node.npc.name
		npc.position = mapa.cellCenter(mapa.cellAt(node.position))
		npc.visible = node.visible
		mapa.addBeing(npc)
		node.visibility_changed.connect(_sincronizar.bind(node, npc))
		npcs.append(npc)
	return npcs.size()


func _sincronizar(node: ScriptNode, npc: TmwNpc) -> void:
	npc.visible = node.visible


## Tira os NPCs do mapa da tela e as ligações deles com os ScriptNode.
func _limparNpcs() -> void:
	_destacar(null)
	for npc in npcs:
		npc.queue_free()
	npcs.clear()
	if not servidor:
		return
	for node in servidor.get_children():
		if node is not ScriptNode:
			continue
		for conexao in node.visibility_changed.get_connections():
			if conexao.callable.get_object() == self:
				node.visibility_changed.disconnect(conexao.callable)


func _livre() -> bool:
	return not _trocando and _semConversa() and not p1.isDead()


func _semConversa() -> bool:
	return not p1.currentNpc and not box.visible


func _falar(npc: TmwNpc) -> void:
	if not _livre():
		return
	_esquecerObjetivo()
	_segurando = false
	jogador.parar()
	jogador.olharPara(npc.position)
	await p1.talkNpc(npc.npcId)


func _unhandled_input(event: InputEvent) -> void:
	# a DialogBox recebe antes (é filha) e consome a ui_accept enquanto aberta
	if event.is_action_pressed('interact') and alvo and _livre():
		get_viewport().set_input_as_handled()
		@warning_ignore("missing_await")
		_falar(alvo)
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
			MOUSE_BUTTON_WHEEL_UP:
				camera.zoom = (camera.zoom * (2.0 if event.ctrl_pressed else 1.25)).clampf(ZOOM_MIN, ZOOM_MAX)
			MOUSE_BUTTON_WHEEL_DOWN:
				camera.zoom = (camera.zoom * (0.5 if event.ctrl_pressed else 0.8)).clampf(ZOOM_MIN, ZOOM_MAX)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_0, KEY_KP_0:
				camera.zoom = Vector2.ONE
			KEY_I:
				inventario.visible = not inventario.visible
			KEY_Z:
				_pegarPerto()
			KEY_F11:
				_telaCheia(not _estaEmTelaCheia())
			KEY_ESCAPE when _estaEmTelaCheia():
				_telaCheia(false)
			KEY_ESCAPE:
				_selecionar(null)


## Clique no mapa (fora da interface): Shift só seleciona, o esquerdo anda
## ou vai falar com o NPC, e o direito vai atacar o monstro.
func _clicar(event: InputEventMouseButton) -> void:
	if not _livre():
		return
	var ser := _serSobMouse()
	if event.shift_pressed:
		_selecionar(ser)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		_segurandoDireito = true
		_semCaminho = null
		_mirarEm(get_global_mouse_position())
	else:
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
	titulo.text = 'Inventário (clique: equipar, tirar ou usar)'
	caixa.add_child(titulo)
	listaItens = ItemList.new()
	listaItens.focus_mode = Control.FOCUS_NONE
	listaItens.auto_height = true
	listaItens.fixed_icon_size = Vector2i(32, 32)
	listaItens.item_clicked.connect(_clicarItem)
	caixa.add_child(listaItens)
	$Interface.add_child(inventario)
	# atrás da caixa de diálogo
	$Interface.move_child(inventario, box.get_index())


## Um item por linha, como o cliente mostra (o ícone e o nome do items.xml,
## com a descrição e o efeito na dica), e os equipados marcados.
func _atualizarInventario() -> void:
	listaItens.clear()
	for id in p1.items:
		var nome := TmwItems.nameOf(id)
		if not nome:
			nome = Registry.getItem(id).name
		var texto := tr(nome)
		if p1.items[id] > 1:
			texto += ' x%d' % p1.items[id]
		if p1.isEquipped(id):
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
		if p1.isEquipped(id):
			listaItens.set_item_custom_fg_color(i, Color.GOLD)


## O clique pede ao servidor: equipa (ou tira, se já está equipado) o que se
## equipa e usa o que se usa. O servidor recusa o que não pode (conversando,
## gênero do item).
func _clicarItem(indice: int, _posicao: Vector2, botao: int) -> void:
	if botao != MOUSE_BUTTON_LEFT:
		return
	var id: int = listaItens.get_item_metadata(indice)
	if p1.isEquipped(id):
		p1.unequip(id)
	elif Registry.getItem(id).loc:
		p1.equip(id)
	elif ItemUse.canUse(id) and _livre():
		await p1.useItem(id)


## O que o p1 já tem equipado ao abrir a cena (o resto vem pelo equipChanged).
func _mostrarEquipamento() -> void:
	var posicoes: Dictionary[int, int] = {}
	for loc in p1.equipment:
		var item := p1.equipment[loc]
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


## O tile sem parede mais perto de [param cell] (procura em quadrados crescentes).
func _livreMaisPerto(cell: Vector2i) -> Vector2i:
	for raio in 20:
		for y in range(-raio, raio + 1):
			for x in range(-raio, raio + 1):
				var c := cell + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == raio and not mapa.isWall(c):
					return c
	return cell
