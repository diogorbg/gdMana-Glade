extends SceneTree
## Monta a cena da Godot de cada mapa do Tiled: o TmxMap já com as camadas, o
## TileSet e a borda, salvo ao lado do .tmx (maps/007.tmx → maps/007.scn), e o
## mesmo mapa em 3D, o TmxMap3D (maps/007_3d.scn). Salva também as paredes
## para o servidor (o MapGrid do gdMana, em res://shared/maps/007_grid.res),
## que a cena do Map do servidor recebe no export grid.
## As cenas são binárias (.scn) porque as células das camadas e as malhas são
## dados binários: em texto, elas ficam enormes e a Godot avisa ao salvar. O
## TmxMap.loadScene carrega a cena no lugar do loadTmx, sem ler o XML nem
## montar nada na hora, e o TmxMap3D.forMap carrega a 3D. As texturas dos
## tilesets ficam como referências aos .png importados.
##
## godot --headless --path . --script res://client/tmwBr/bakeTmx.gd -- 007 007-4
## (sem argumentos, monta todos os .tmx da pasta maps/)
##
## Rode de novo sempre que o .tmx mudar: as cenas não acompanham sozinhas.

const MAPS := 'res://client/tmwBr/maps/'
## Onde ficam as paredes (MapGrid) de cada mapa: em shared/, porque o servidor
## usa (e o servidor não lê nada de client/).
const GRIDS := 'res://shared/maps/%s_grid.res'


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
	var map3d := TmxMap3D.build(map)
	var cells := 0
	for layer in map.layers:
		cells += layer.get_used_cells().size()
	var grid := map.grid()
	var ok := _salvar(map, MAPS + id + '.scn')
	map.free()
	ok = _salvar(map3d, TmxMap3D.scenePathOf(tmx)) and ok
	var camadas3d := map3d.get_child_count()
	map3d.free()
	ok = _salvarGrade(grid, GRIDS % id) and ok
	if ok:
		print('%s → %s, %s e %s (%d células, %d camadas em 3D, %d paredes)' % [tmx.get_file(), id + '.scn',
				TmxMap3D.scenePathOf(tmx).get_file(), (GRIDS % id).get_file(), cells, camadas3d, grid.cells.count(MapGrid.WALL)])
	return ok


## Salva as paredes em [param path] (binário e comprimido: uma célula por tile).
## Mantém o uid do arquivo que já existia, para as cenas que o citam.
func _salvarGrade(grid: MapGrid, path: String) -> bool:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var uid := ResourceLoader.get_resource_uid(path)
	if uid == ResourceUID.INVALID_ID:
		uid = ResourceUID.create_id()
	var err := ResourceSaver.save(grid, path, ResourceSaver.FLAG_COMPRESS)
	if err == OK:
		err = ResourceSaver.set_uid(path, uid)
	if err != OK:
		push_error('bakeTmx: não deu para salvar %s (%s)' % [path, error_string(err)])
		return false
	return true


## Salva o nó [param raiz] (com todos os descendentes) como cena em [param path].
func _salvar(raiz: Node, path: String) -> bool:
	# o pack só guarda os nós que têm a raiz como dona
	for node in raiz.find_children('*', '', true, false):
		node.owner = raiz
	var scene := PackedScene.new()
	var err := scene.pack(raiz)
	if err != OK:
		push_error('bakeTmx: não deu para montar a cena %s (%s)' % [path, error_string(err)])
		return false
	# comprimida, como o editor salva (as malhas do 3D caem para menos da metade)
	err = ResourceSaver.save(scene, path, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error('bakeTmx: não deu para salvar %s (%s)' % [path, error_string(err)])
		return false
	return true
