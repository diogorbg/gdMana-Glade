class_name CanalSimulado extends CanalDialogo

## Jogador simulado: responde sozinho a partir de uma lista de escolhas e
## registra o caminho da conversa (falas, next/close, opções mostradas, opção
## escolhida, quests alteradas). Use via PlayerServer.simular().
##
## Cada escolha é o índice entre as opções **mostradas** (o que o jogador
## clicaria). Se as escolhas acabarem ou o índice não existir, a simulação
## falha e a conversa é cancelada. Sobrar escolha no fim também é falha:
## o caminho do NPC mudou.

## Pedido para cancelar a conversa (PlayerServer.simular liga ao cancelarConversa).
signal falhou

## Segundos antes de cada resposta. 0 = no frame seguinte.
var atraso := 0.0
## Imprime o caminho enquanto roda.
var imprimir := true

## Caminho percorrido, em texto puro (bom para comparar com a saída esperada).
var caminho := PackedStringArray()
## Motivo da falha ('' = deu certo).
var erro := ''
var ok: bool:
	get: return erro == ''

var _escolhas: Array
var _proxima := 0

func _init(escolhas: Array = []) -> void:
	_escolhas = escolhas.duplicate()

## Linha de log fora da conversa (título, quests). `cor` só vale no console.
func anotar(texto: String, cor := 'a3a3f5') -> void:
	caminho.append(texto)
	if imprimir: print_rich('[color=#%s]%s[/color]' % [cor, texto])

## Ligado ao PlayerServer.questMudou.
func anotarQuest(nome: String, antes: Variant, depois: Variant) -> void:
	anotar('[quest] %s: %s → %s' % [nome, '—' if antes == null else str(antes), '—' if depois == null else str(depois)], 'a1ffe0')

## Ligado ao PlayerServer.itemMudou.
func anotarItem(item: Const.Item, antes: int, depois: int) -> void:
	anotar('[item] %s: %d → %d' % [Const.Item.find_key(item), antes, depois], 'a1ffe0')

## Chamado por PlayerServer.simular() ao fim da conversa.
func terminar(comecou: bool) -> void:
	if not comecou: _registrarErro('a conversa não começou')
	elif ok and _proxima < _escolhas.size():
		_registrarErro('sobraram %d escolha(s): %s' % [_escolhas.size() - _proxima, _escolhas.slice(_proxima)])

# --- CanalDialogo ---------------------------------------------------------

func mostrarFalas(falas: Array[Dictionary]) -> void:
	for f in falas:
		if f.get('estilo', Estilo.FALA) == Estilo.NARRACAO:
			anotar('[narração] ' + f.texto, 'b8b8b8')
		else:
			anotar('%s: %s' % [f.nome, f.texto] if f.nome else f.texto, 'ffeda1')

func mostrarNext() -> void:
	anotar('[next]', '66e5ff')
	_responder(avancar)

func mostrarClose() -> void:
	anotar('[close]', '66e5ff')
	_responder(avancar)

func mostrarOpcoes(opcoes: PackedStringArray) -> void:
	for i in opcoes.size():
		anotar('  %d) %s' % [i, opcoes[i]], 'cccccc')
	if _proxima >= _escolhas.size():
		_falhar('as escolhas acabaram (%d usada(s))' % _proxima)
		return
	var escolha = _escolhas[_proxima]
	_proxima += 1
	if escolha is not int or escolha < 0 or escolha >= opcoes.size():
		_falhar('escolha %s inválida entre %d opção(ões)' % [escolha, opcoes.size()])
		return
	anotar('→ %d) %s' % [escolha, opcoes[escolha]], 'ffffff')
	_responder(escolher.bind(escolha))

func fechar() -> void:
	anotar('[cancelado]' if cancelou else '[fim]', '66e5ff')

# --- interno --------------------------------------------------------------

func _responder(resposta: Callable) -> void:
	if atraso > 0:
		(Engine.get_main_loop() as SceneTree).create_timer(atraso).timeout.connect(resposta)
	else:
		resposta.call_deferred()

func _registrarErro(motivo: String) -> void:
	if erro: return
	erro = motivo
	anotar('[erro] ' + motivo, 'ff6b6b')

## Adiado: o cancelamento só funciona com o NPC já parado no await.
func _falhar(motivo: String) -> void:
	_registrarErro(motivo)
	falhou.emit.call_deferred()
