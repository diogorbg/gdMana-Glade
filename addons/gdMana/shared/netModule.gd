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

# Os limites do que um peer manda a cada módulo (docs/rede.md, "O que o cliente
# pode mandar"). São saldos, e não intervalos secos: a rede junta os pedidos.
## Um pedido de cada tipo a cada tantos ms, se o módulo não disser outro.
const REQUEST_INTERVAL := 100
## Quanto tempo de pedidos pode chegar de uma vez, em ms (a conexão que engasgou).
const REQUEST_CREDIT := 3000
## Bytes por segundo, e quantos de uma vez (o maior lote que se aceita).
const BYTES_PER_SECOND := 8192
const BYTES_MAX := 32768
## O que uma RPC conta além das mensagens.
const RPC_BYTES := 32

## Servidor: até quando cada saldo de um peer já foi gasto, em ms.
class _Sender:
	var bytes := 0
	var requests: Dictionary[int, int] = {}

	@warning_ignore("integer_division")
	func payBytes(size: int) -> bool:
		var now := Time.get_ticks_msec()
		bytes = maxi(bytes, now - BYTES_MAX * 1000 / BYTES_PER_SECOND) + size * 1000 / BYTES_PER_SECOND
		return bytes <= now

	func payRequest(type: int, interval: int) -> bool:
		var now := Time.get_ticks_msec()
		var paid := maxi(requests.get(type, 0), now - REQUEST_CREDIT) + interval
		if paid > now: return false
		requests[type] = paid
		return true

var _senders: Dictionary[int, _Sender] = {}
## Servidor: os desconectados por excesso que ainda não saíram (de todos os módulos).
static var _kicked: Dictionary[int, bool] = {}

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
	return is_inside_tree() and peer not in _kicked and peer in multiplayer.get_peers()

func _flush() -> void:
	var queues := _queues
	_queues = {}
	_mergeFrom.clear()
	for peer in queues:
		if isLinked(peer): _transmit(peer, queues[peer])

## Manda a fila pela RPC do módulo.
@abstract func _transmit(peer: int, messages: Array) -> void

## Servidor: as mensagens da RPC de um cliente que valem, para o _fromClient. As
## malformadas e as que passam do intervalo do tipo (`intervals`, em ms; 0 = sem
## limite) ficam de fora, e quem passa dos bytes é desconectado.
func received(messages: Array, types: Dictionary[int, Array], intervals: Dictionary[int, int] = {}) -> Array[Array]:
	var valid: Array[Array] = []
	if not multiplayer.is_server(): return valid
	var peer := multiplayer.get_remote_sender_id()
	if peer in _kicked: return valid
	if not multiplayer.peer_disconnected.is_connected(_onSenderGone):
		multiplayer.peer_disconnected.connect(_onSenderGone)
	if peer not in _senders: _senders[peer] = _Sender.new()
	var sender := _senders[peer]
	if not sender.payBytes(var_to_bytes(messages).size() + RPC_BYTES):
		_kick(peer)
		return valid
	for m: Variant in messages:
		if isValid(m, types) and sender.payRequest(m[0], intervals.get(m[0], REQUEST_INTERVAL)): valid.append(m)
	return valid

func _kick(peer: int) -> void:
	ManaLog.warning('%s: o peer %d mandou dados demais e foi desconectado.' % [name, peer])
	_kicked[peer] = true
	multiplayer.multiplayer_peer.disconnect_peer(peer)

func _onSenderGone(peer: int) -> void:
	_senders.erase(peer)
	_kicked.erase(peer)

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
