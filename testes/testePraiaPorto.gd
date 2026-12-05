extends Node2D
## O cliente do Mana GlaDe (o nó Cliente, um TmwClient) com o servidor no mesmo
## processo, nos mapas 007 (Praia do Porto) e 007-4 (Vila dos Pescadores) do
## TMW-BR. Os controles: docs/cliente-tmwBr.md, "O controle". O resto da cena:
## docs/cenas-de-teste.md.
##
## O servidor são os mapas em Servidor, com o jogador p1, que começa no p1.cell,
## na frente do hospital, com os ITENS_INICIAIS. O cliente só conhece a
## LocalSession do p1.
##
## O p1 é salvo em texto (TextPlayerStore, em PASTA_SAVE) e, salvo, volta de
## onde parou: ver docs/cenas-de-teste.md.
##
## Aqui fica só o que é do teste: a pasta dos dados pela linha de comando, os
## itens iniciais, o salvamento, os números do monstro selecionado (lidos do
## servidor) e as medições da troca de mapa.

const Item = Enums.Item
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
const DICAS := 'setas/WASD/controle ou clique: andar · clique no NPC ou A/Enter/Espaço: falar · direito, Ctrl ou X: atacar · clique no item, Z ou A: pegar · segurando: repete · Shift + direito/item: automático · Shift + clique: selecionar · roda: zoom · 0: zoom 1 · F11: tela cheia · I: inventário'
## O argumento (depois de --) que troca a pasta dos dados do cliente.
const ARG_DADOS := '--dados='
## O argumento que ignora o p1 salvo: ele começa da cena (e o save novo
## substitui o antigo).
const ARG_NOVO := '--novo'
## Onde o p1 é salvo, e de quanto em quanto tempo (segundos).
const PASTA_SAVE := 'user://players'
const INTERVALO_SAVE := 10.0

## Mostra no console quanto a troca de mapa levou: o mapa, os seres e até o
## primeiro quadro do mapa novo ser desenhado.
@export var medirTroca := true
## Carrega e salva o p1. Desligado, ele começa da cena e nada é gravado (a
## testeCliente desliga, para o roteiro não depender do save).
@export var salvar := true

var store := TextPlayerStore.new(PASTA_SAVE)
## O p1 veio do save (senão, começa da cena, com os ITENS_INICIAIS).
var carregado := false

@onready var cliente: TmwClient = $Cliente
## O jogador, que a cena põe no 007 e o save pode levar a outro mapa.
var p1: PlayerServer
@onready var rotuloInfo: Label = $Textos/Info
@onready var rotuloSelecionado: Label = $Textos/Selecionado


## Antes do _ready dos filhos, que já leem os dados, e antes de o p1 entrar no
## mapa (o fromData só funciona aí).
func _enter_tree() -> void:
	p1 = get_node('Servidor/007/p1')
	var novo := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(ARG_DADOS):
			TmwData.root = arg.trim_prefix(ARG_DADOS)
		elif arg == ARG_NOVO:
			novo = true
	if salvar and not novo: _carregar()


func _ready() -> void:
	cliente.mapLoaded.connect(_mapaCarregado)
	cliente.control.selectionChanged.connect(_atualizarSelecionado)
	cliente.control.unreachable.connect(func(ser: TmwBeing) -> void: print('não dá para chegar até %s' % ser.displayName))
	# os números do monstro selecionado mudam a cada golpe
	cliente.view.playerHitMob.connect(_atualizarSelecionado.unbind(5))
	cliente.view.mobHitPlayer.connect(_atualizarSelecionado.unbind(5))
	if not carregado:
		for item in ITENS_INICIAIS:
			p1.addItem(item, ITENS_INICIAIS[item])
	if salvar: _ligarSave()
	cliente.enter(LocalSession.new(p1))


## Põe no p1 os dados salvos e o leva ao mapa em que ele estava.
func _carregar() -> void:
	var p := p1
	var err := store.loadPlayer(p)
	if err == ERR_DOES_NOT_EXIST:
		return
	if err:
		# não grava por cima do que não deu para ler
		push_error('testePraiaPorto: o save de %s não carregou (%s); o salvamento ficou desligado.' % [p.playerName, error_string(err)])
		salvar = false
		return
	carregado = true
	var mapa := get_node_or_null('Servidor/' + p.loadedMap)
	if not mapa:
		push_warning("testePraiaPorto: o mapa salvo '%s' não está na cena: %s fica no 007." % [p.loadedMap, p.playerName])
	elif mapa != p.get_parent():
		p.get_parent().remove_child(p)
		p.owner = null # o 007-4 é outra cena instanciada
		mapa.add_child(p)
	print('%s carregado de %s (%s %s)' % [p.playerName, ProjectSettings.globalize_path(store.pathOf(p.playerName)), p.loadedMap, p.cell])


## Salva agora e a cada INTERVALO_SAVE, ao trocar de mapa, ao fim de cada
## conversa e ao sair (_exit_tree).
func _ligarSave() -> void:
	var relogio := Timer.new()
	relogio.wait_time = INTERVALO_SAVE
	relogio.autostart = true
	relogio.timeout.connect(_salvar)
	add_child(relogio)
	p1.warped.connect(_salvar.unbind(2))
	p1.talkEnded.connect(_salvar.unbind(2))
	_salvar()
	if not carregado:
		print('%s novo, salvo em %s' % [p1.playerName, ProjectSettings.globalize_path(store.pathOf(p1.playerName))])


func _salvar() -> void:
	var err := store.savePlayer(p1)
	if err: push_error('testePraiaPorto: não consegui salvar %s (%s).' % [p1.playerName, error_string(err)])


func _exit_tree() -> void:
	if salvar and is_instance_valid(p1): _salvar()


func _mapaCarregado() -> void:
	var mapa := cliente.map
	var nome: String = mapa.properties.get('name', '?')
	rotuloInfo.text = '%s (%s, %s)\n%s' % [nome, mapa.tmxPath.get_file(),
			'cena montada' if cliente.loadedFromScene else 'montado na hora', DICAS]
	print('mapa %s: %s, %dx%d tiles, %d NPCs com sprite de %d, %d monstros' % [cliente.view.mapId, nome,
			mapa.mapSize.x, mapa.mapSize.y, cliente.world.npcs.size(), cliente.view.npcs.size(), cliente.world.mobs.size()])
	if medirTroca:
		var tempo := cliente.loadTime
		print('  carregado em %.1f ms (mapa %.1f, seres %.1f)' % [tempo.x + tempo.y, tempo.x, tempo.y])
		@warning_ignore("missing_await")
		_medirPrimeiroQuadro(Time.get_ticks_usec() - (tempo.x + tempo.y) * 1000.0)


## Do [param inicio] da troca (Time.get_ticks_usec) até o fim do primeiro quadro
## desenhado com o mapa novo: inclui liberar o mapa antigo (o queue_free, no fim
## do quadro) e mandar as texturas para a placa de vídeo.
func _medirPrimeiroQuadro(inicio: float) -> void:
	await RenderingServer.frame_post_draw
	print('  primeiro quadro em %.1f ms' % ((Time.get_ticks_usec() - inicio) / 1000.0))


func _atualizarSelecionado() -> void:
	var ser := cliente.control.selected
	var texto := ''
	if ser is TmwMob:
		texto = 'Selecionado: monstro %s' % _descrever(ser as TmwMob)
	elif ser is TmwFloorItem:
		texto = 'Selecionado: item no chão %s (%d)' % [ser.displayName, (ser as TmwFloorItem).item]
	elif ser:
		texto = 'Selecionado: NPC %s' % ser.displayName
	match cliente.control.auto:
		TmwControl.Auto.ATTACK: texto += '\nAutomático: atacando em volta (Esc desliga)'
		TmwControl.Auto.TAKE: texto += '\nAutomático: pegando os itens em volta (Esc desliga)'
	rotuloSelecionado.text = texto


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
