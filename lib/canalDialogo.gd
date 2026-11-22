@abstract class_name CanalDialogo extends RefCounted

## Ligação entre o NPC (que roda no servidor) e quem mostra a conversa:
## console, simulador, UI ou rede.
##
## O NPC (via NpcRes) chama pedirNext(), pedirClose() e pedirEscolha() com
## await. A implementação mostra o que foi pedido e, quando o jogador
## responder, chama avancar(), escolher(indice) ou cancelar(). Ela pode
## responder na hora (dentro do mostrar...) ou depois (frame seguinte,
## clique, RPC): os dois jeitos funcionam.

signal avancou
signal escolheu(indice: int)
signal cancelado

## Uso interno: é por ele que o NPC espera.
signal _respondeu

enum Espera { NADA, AVANCO, ESCOLHA }

var cancelou := false
var _espera := Espera.NADA
var _numOpcoes := 0
var _escolha := -1

# --- para a implementação sobrescrever -----------------------------------

## Começo de uma conversa.
func abrir() -> void: pass
## Falas no formato [{'nome': String, 'texto': String}]. 'nome' vazio = sem falante.
func mostrarFalas(_falas: Array[Dictionary]) -> void: pass
## Botão "próximo". Responda com avancar().
func mostrarNext() -> void: pass
## Botão "fechar". Responda com avancar().
func mostrarClose() -> void: pass
## Opções ativas. Responda com escolher(indice), índice nesta lista.
func mostrarOpcoes(_opcoes: PackedStringArray) -> void: pass
## Fim da conversa (normal ou cancelada).
func fechar() -> void: pass

# --- respostas do jogador (a implementação chama) ------------------------

func avancar() -> void:
	if _espera != Espera.AVANCO: return # fora de hora: ignora
	_espera = Espera.NADA
	avancou.emit()
	_respondeu.emit()

func escolher(indice: int) -> void:
	if _espera != Espera.ESCOLHA: return
	if indice < 0 or indice >= _numOpcoes:
		push_warning('CanalDialogo: escolha %d fora das %d opções.' % [indice, _numOpcoes])
		return
	_espera = Espera.NADA
	_escolha = indice
	escolheu.emit(indice)
	_respondeu.emit()

## Marca a conversa como cancelada e solta os pedidos pendentes deste canal.
## Quem impede o resto do script do NPC de rodar é o PlayerServer, que
## descarta a cópia do NPC antes de chamar isto (ver cancelarConversa).
func cancelar() -> void:
	if cancelou: return
	cancelou = true
	_espera = Espera.NADA
	cancelado.emit()
	_respondeu.emit()

# --- para o NpcRes --------------------------------------------------------

func reiniciar() -> void:
	cancelou = false
	_espera = Espera.NADA

func pedirNext() -> void:
	if cancelou: return
	_espera = Espera.AVANCO
	mostrarNext()
	await _aguardar()

func pedirClose() -> void:
	if cancelou: return
	_espera = Espera.AVANCO
	mostrarClose()
	await _aguardar()

## Devolve o índice escolhido entre as opções recebidas (-1 se cancelou).
func pedirEscolha(opcoes: PackedStringArray) -> int:
	if cancelou: return -1
	_numOpcoes = opcoes.size()
	_escolha = -1
	_espera = Espera.ESCOLHA
	mostrarOpcoes(opcoes)
	await _aguardar()
	return _escolha

func _aguardar() -> void:
	if _espera != Espera.NADA: # se a implementação já respondeu, não espera
		await _respondeu

## Referências às corrotinas que esperam este canal e a quem espera por elas
## (a cadeia de `await` até o NPC). Usado por PlayerServer.cancelarConversa().
##
## Contorno de um vazamento da Godot 4.6.1: ao liberar um objeto com awaits
## pendentes, a Godot desconecta cada estado (GDScriptFunctionState) e depois
## limpa a pilha dele. Se desconectar já destruir o estado, a pilha nunca é
## limpa e a corrotina guardada nela vaza (1 objeto por nível de await).
## Segurando os estados enquanto a cópia do NPC é liberada, todas as pilhas
## são limpas.
func segurarEsperas() -> Array[Object]:
	var estados: Array[Object] = []
	_coletarEstados(_respondeu, estados)
	return estados

static func _coletarEstados(sinal: Signal, estados: Array[Object]) -> void:
	for c in sinal.get_connections():
		for arg in c.callable.get_bound_arguments():
			if arg is Object and arg.is_class('GDScriptFunctionState') and arg not in estados:
				estados.append(arg)
				_coletarEstados(Signal(arg, 'completed'), estados)
