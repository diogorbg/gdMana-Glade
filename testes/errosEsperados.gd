class_name ErrosEsperados extends RefCounted
## Os erros que um teste provoca de propósito (docs/cenas-de-teste.md, "Erros
## esperados"): entre o inicio() e o fim(), os do ManaLog vêm para cá, sem
## saírem no console nem no depurador, e o fim() confere se são os esperados.
##   ErrosEsperados.inicio()
##   checa(map.monster(0, 0, 999).is_empty(), 'classe inexistente é recusada')
##   checa(ErrosEsperados.fim(['classe 999']), 'e avisa')

static var _erros: Array[String] = []

## Com [param doMotor], cala também os do motor e das extensões (ex.: o do
## godot-sqlite), mas só no console: no depurador do editor eles continuam.
static func inicio(doMotor := false) -> void:
	_erros.clear()
	ManaLog.handler = func(msg: String, _aviso: bool) -> void: _erros.append(msg)
	if doMotor: Engine.print_error_messages = false

## Se vieram só os erros de [param trechos], na ordem (cada um contém o seu
## trecho). Se não, imprime os que vieram.
static func fim(trechos: Array[String]) -> bool:
	var ok := _erros.size() == trechos.size()
	for i in mini(_erros.size(), trechos.size()):
		ok = ok and trechos[i] in _erros[i]
	return _terminar(ok, str(trechos))

## Se todos os que vieram (quantos forem, até nenhum) contêm [param trecho]:
## para os que dependem de sorteio.
static func fimSo(trecho: String) -> bool:
	return _terminar(_erros.all(func(e: String) -> bool: return trecho in e), "só '%s'" % trecho)

static func _terminar(ok: bool, esperados: String) -> bool:
	Engine.print_error_messages = true
	ManaLog.handler = Callable()
	if not ok:
		print('    erros que vieram (esperados: %s):' % esperados)
		for e in _erros: print('      ' + e.replace('\n', '\n      '))
	_erros.clear()
	return ok
