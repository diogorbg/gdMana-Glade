@abstract class_name NetModule extends Node

## Um módulo da rede (conversa, estado, chat...): junta as mensagens do quadro
## numa fila por peer e manda cada fila numa RPC só (docs/rede.md).
##
## Uma mensagem é [tipo, campos...]. A classe filha tem os números dos tipos e
## as duas RPCs, uma por sentido, com o canal e a entrega do módulo.

## Muda quando uma mensagem muda de forma incompatível: outro significado ou
## outro tipo num campo. Tipo novo ou campo a mais no fim não precisam (quem não
## os conhece os ignora).
const PROTOCOL_VERSION := 1

## Na tabela dos campos (isValid): de qualquer tipo.
const ANY := TYPE_NIL

var _queues: Dictionary[int, Array] = {}
## Onde começam, em cada fila, as mensagens depois do último post().
var _mergeFrom: Dictionary[int, int] = {}

## Põe a mensagem na fila do `peer`, que sai no fim do quadro. Os campos são
## lidos só no envio: mande uma cópia do que ainda pode mudar.
func post(peer: int, type: int, ...fields: Array) -> void:
	if not isLinked(peer): return
	var queue := _queueOf(peer)
	queue.append([type] + fields)
	_mergeFrom[peer] = queue.size()

## Como o post(), para o que só importa o último valor (a vida, um item): troca a
## mensagem que já está na fila com o mesmo tipo e os mesmos `keys` primeiros
## campos. Não passa por cima de um post(): o que ele avisa vê o valor da hora
## (a morte, com a vida em 0).
func postState(peer: int, type: int, keys: int, ...fields: Array) -> void:
	if not isLinked(peer): return
	var message := [type] + fields
	var queue := _queueOf(peer)
	for i in range(_mergeFrom.get(peer, 0), queue.size()):
		if queue[i].slice(0, keys + 1) != message.slice(0, keys + 1): continue
		queue[i] = message
		return
	queue.append(message)

func _queueOf(peer: int) -> Array:
	if _queues.is_empty(): _flush.call_deferred()
	if peer not in _queues: _queues[peer] = []
	return _queues[peer]

## Descarta o que ainda não saiu para o `peer`.
func dropQueue(peer: int) -> void:
	_queues.erase(peer)
	_mergeFrom.erase(peer)

## O `peer` está conectado (no cliente, o servidor é o 1).
func isLinked(peer: int) -> bool:
	return is_inside_tree() and peer in multiplayer.get_peers()

func _flush() -> void:
	var queues := _queues
	_queues = {}
	_mergeFrom.clear()
	for peer in queues:
		if isLinked(peer): _transmit(peer, queues[peer])

## Manda a fila pela RPC do módulo.
@abstract func _transmit(peer: int, messages: Array) -> void

## A mensagem é de um tipo de `types` (tipo → os TYPE_* dos campos) e traz os
## campos dele. O que vem da rede pode ser qualquer coisa: confira antes de ler.
static func isValid(message: Variant, types: Dictionary[int, Array]) -> bool:
	if message is not Array or message.is_empty(): return false
	if typeof(message[0]) != TYPE_INT or message[0] not in types: return false
	var fields := types[message[0]]
	if message.size() <= fields.size(): return false
	for i in fields.size():
		if fields[i] != ANY and typeof(message[i + 1]) != fields[i]: return false
	return true
