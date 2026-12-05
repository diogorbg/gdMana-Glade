extends Node

## O limite do inventário: o maxStack de cada item, os espaços (com poucos, pela
## configuração), as bolsas que não contam (o gold), o changeItems e o pegar do
## chão. Termina com "N verificação(ões) ok" ou as falhas, e sai sozinha. Ver
## docs/cenas-de-teste.md.
##   godot --headless --path . res://testes/testeInventario.tscn

const I := Enums.Item
const Fail := PlayerSession.PickupFail

var map: Map
var p1: PlayerServer
var p2: PlayerServer
var falhas := PackedStringArray()
var verificacoes := 0
var recusas: Array[Fail] = []

func _ready() -> void:
	map = load('res://server-data/npcsTmwBr/007_PraiaPorto/praiaPorto.tscn').instantiate()
	map.name = '007'
	p1 = _jogador('p1')
	p2 = _jogador('p2')
	p1.pickupFailed.connect(func(_id: int, reason: Fail) -> void: recusas.append(reason))
	add_child(map)
	await get_tree().process_frame
	_pilha()
	_espacos()
	_troca()
	_alemDoLimite()
	_chao()
	print()
	if falhas.is_empty():
		print_rich('[color=green]%d verificação(ões) ok[/color]' % verificacoes)
	else:
		print_rich('[color=red]%d falha(s):[/color]\n  %s' % [falhas.size(), '\n  '.join(falhas)])
	map.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if falhas else 0)

func _jogador(nome: String) -> PlayerServer:
	var p := PlayerServer.new()
	p.name = nome
	p.playerName = nome
	p.cell = Vector2i(58, 77)
	map.add_child(p)
	return p

func checa(ok: bool, oQue: String) -> void:
	verificacoes += 1
	print_rich(('  [color=green]ok[/color]  ' if ok else '  [color=red]FALHOU[/color]  ') + oQue)
	if not ok: falhas.append(oQue)

func _espacosDe(n: int) -> void:
	ProjectSettings.set_setting(PlayerItems.SETTING_SLOTS, n)

func _pilha() -> void:
	print('--- o máximo da pilha')
	_espacosDe(100)
	p1.items.clear()
	checa(p1.addItem(I.croconut, 30000), 'cabem 30000 croconuts (o padrão)')
	checa(not p1.addItem(I.croconut), 'o 30001º não entra')
	checa(p1.countItem(I.croconut) == 30000, 'e o inventário não muda')
	checa(p1.fitItems({I.croconut: 1}) == Fail.STACK_FULL, 'fitItems diz STACK_FULL')
	checa(p1.addItem(I.gold, 100000), 'o gold tem stack próprio (100000 entram)')
	checa(not p1.addItem(I.gold, 1000000000), 'mas não passa de 1000000000')

func _espacos() -> void:
	print('--- os espaços (3)')
	_espacosDe(3)
	p1.items.clear()
	checa(p1.addItem(I.knife, 2), '2 facas: um espaço cada')
	checa(p1.usedSlots() == 2, 'ocupam 2')
	checa(p1.addItem(I.croconut), 'o croconut ocupa o 3º')
	checa(not p1.addItem(I.bebidaCactus), 'a bebida não cabe')
	checa(p1.fitItems({I.bebidaCactus: 1}) == Fail.INV_FULL, 'fitItems diz INV_FULL')
	checa(p1.addItem(I.croconut, 5), 'mais croconut entra na pilha dele')
	checa(not p1.addItem(I.knife), 'mais uma faca não')
	checa(p1.addItem(I.gold, 500), 'o gold não ocupa espaço')
	checa(p1.usedSlots() == 3, 'continuam 3 espaços')

func _troca() -> void:
	print('--- changeItems e checkItems')
	_espacosDe(3)
	p1.items.clear()
	p1.addItem(I.knife, 2)
	p1.addItem(I.croconut, 2)
	checa(not p1.checkItems({I.gold: 1}, {I.bebidaCactus: 1}), 'sem gold, recusa')
	p1.addItem(I.gold, 10)
	checa(not p1.changeItems({I.gold: 5}, {I.bebidaCactus: 1}), 'a bebida não cabe: troca recusada')
	checa(p1.countItem(I.gold) == 10, 'e o gold fica')
	checa(p1.changeItems({I.croconut: 2}, {I.bebidaCactus: 1}), 'tirando o croconut, a bebida cabe')
	checa(p1.changeItems({I.knife: 1}, {I.halfCroconut: 1}), 'a faca vale um espaço')
	checa(not p1.changeItems({I.bebidaCactus: 1}, {I.croconut: 1, I.slimeSoap: 1}), 'um espaço não dá para dois')
	checa(p1.changeItems({I.halfCroconut: 1}, {I.halfCroconut: 2}), 'o mesmo item nos dois lados')
	checa(p1.countItem(I.halfCroconut) == 2, 'fica com 2')

func _alemDoLimite() -> void:
	print('--- inventário além do limite (a configuração mudou)')
	_espacosDe(3)
	p1.items.clear()
	p1.addItem(I.knife, 3)
	_espacosDe(1)
	checa(p1.usedSlots() == 3, '3 espaços de 1')
	checa(not p1.addItem(I.croconut), 'não cresce')
	checa(p1.delItem(I.knife), 'mas tira')
	checa(p1.changeItems({I.knife: 2}, {I.croconut: 1}), 'e troca, se não cresce')

func _chao() -> void:
	print('--- pegar do chão')
	_espacosDe(1)
	p1.items.clear()
	p1.addItem(I.knife)
	var id := map.addFloorItem(I.bebidaCactus, 1, p1.cell)
	checa(not p1.takeItem(id), 'sem espaço, não pega')
	checa(recusas == [Fail.INV_FULL], 'pickupFailed com INV_FULL')
	checa(id in map.floorItems, 'o item fica no chão')
	p1.delItem(I.knife)
	checa(p1.takeItem(id), 'com espaço, pega')
	checa(p1.countItem(I.bebidaCactus) == 1, 'e ele vai para o inventário')
	var owners: Array[PlayerServer] = [p2]
	id = map.addFloorItem(I.bebidaCactus, 1, p1.cell, owners)
	recusas.clear()
	checa(not p1.takeItem(id), 'o item de outro não')
	checa(recusas == [Fail.DROP_STEAL], 'pickupFailed com DROP_STEAL')
	p1.addItem(I.gold, 10)
	checa(not p1.dropItem(I.gold, 5), 'a moeda não se larga')
	checa(p1.countItem(I.gold) == 10, 'e fica no inventário')
