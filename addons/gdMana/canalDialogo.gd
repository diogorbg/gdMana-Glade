@abstract class_name CanalDialogo extends RefCounted

## Ligação entre o NPC (que roda no servidor) e quem mostra a conversa:
## console, simulador, UI ou rede.
##
## O NPC (via ScriptRes) chama pedirNext(), pedirClose() e pedirEscolha() com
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

## Como uma fala é apresentada. FALA = alguém falando (janela de diálogo);
## NARRACAO = narrador, sem falante (no Evol aparecia como legenda).
enum Estilo { FALA, NARRACAO }

var cancelou := false
var _espera := Espera.NADA
var _numOpcoes := 0
var _escolha := -1

# --- para a implementação sobrescrever -----------------------------------

## Começo de uma conversa.
func abrir() -> void: pass
## Falas no formato [{'nome': String, 'texto': String, 'estilo': Estilo}].
## 'nome' vazio = sem falante. 'estilo' é opcional (padrão FALA): use
## f.get('estilo', Estilo.FALA).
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

# --- para o ScriptRes -----------------------------------------------------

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
