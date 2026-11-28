extends SceneTree
## Monta a cena da Godot de cada mapa do Tiled: o TmxMap já com as camadas, o
## TileSet e a borda, salvo ao lado do .tmx (maps/007.tmx → maps/007.scn).
## A cena é binária (.scn) porque as células das camadas são dados binários: em
## texto, ela fica enorme e a Godot avisa ao salvar. O TmxMap.loadScene carrega a cena no lugar do loadTmx, sem
## ler o XML nem montar nada na hora. As texturas dos tilesets ficam como
## referências aos .png importados.
##
## godot --headless --path . --script res://client/tmwBr/bakeTmx.gd -- 007 007-4
## (sem argumentos, monta todos os .tmx da pasta maps/)
##
## Rode de novo sempre que o .tmx mudar: a cena não acompanha sozinha.

const MAPS := 'res://client/tmwBr/maps/'


func _initialize() -> void:
	var ids := OS.get_cmdline_user_args()
	if ids.is_empty():
		for file in DirAccess.get_files_at(MAPS):
			if file.get_extension() == 'tmx':
				ids.append(file.get_basename())
	var falhas := 0
	for id in ids:
		if not _montar(id):
			falhas += 1
	quit(1 if falhas else 0)


func _montar(id: String) -> bool:
	var tmx := MAPS + id + '.tmx'
	var map := TmxMap.new()
	map.name = 'Mapa'
	if not map.loadTmx(tmx):
		map.free()
		return false
	# o pack só guarda os nós que têm o mapa como dono
	for node in map.find_children('*', '', true, false):
		node.owner = map
	var scene := PackedScene.new()
	var err := scene.pack(map)
	var cells := 0
	for layer in map.layers:
		cells += layer.get_used_cells().size()
	map.free()
	if err != OK:
		push_error('bakeTmx: não deu para montar a cena de %s (%s)' % [tmx, error_string(err)])
		return false
	var path := MAPS + id + '.scn'
	err = ResourceSaver.save(scene, path)
	if err != OK:
		push_error('bakeTmx: não deu para salvar %s (%s)' % [path, error_string(err)])
		return false
	print('%s → %s (%d células)' % [tmx.get_file(), path.get_file(), cells])
	return true
