extends SceneTree
## Monta a cena da Godot de cada mapa do Tiled: o TmxMap já com as camadas, o
## TileSet e a borda, salvo ao lado do .tmx (maps/007.tmx → maps/007.scn), e o
## mesmo mapa em 3D, o TmxMap3D (maps/007_3d.scn). Salva também as paredes
## para o servidor (o MapGrid do gdMana, 007_grid.res na pasta da configuração
## SETTING_GRIDS), que a cena do Map do servidor recebe no export grid.
## As cenas são binárias (.scn) porque as células das camadas e as malhas são
## dados binários: em texto, elas ficam enormes e a Godot avisa ao salvar. O
## TmxMap.loadScene carrega a cena no lugar do loadTmx, sem ler o XML nem
## montar nada na hora, e o TmxMap3D.forMap carrega a 3D. As texturas dos
## tilesets ficam como referências aos .png importados.
##
## godot --headless --path . --script res://addons/manaGlade/bakeTmx.gd -- 007 007-4
## (sem argumentos, monta todos os .tmx da pasta maps/)
##
## Rode de novo sempre que o .tmx mudar: as cenas não acompanham sozinhas.

## A pasta das paredes (MapGrid) de cada mapa: fora dos dados do cliente, porque
## quem as usa é o servidor.
const SETTING_GRIDS := 'managlade/bake/grids'

var _maps := TmwData.path('maps')
var _grids := str(ProjectSettings.get_setting(SETTING_GRIDS, ''))


func _initialize() -> void:
	if not _grids:
		push_error('bakeTmx: configure %s no project.godot (Configurações do Projeto, com "Avançado" ligado).' % SETTING_GRIDS)
		quit(1)
		return
	if not _maps.begins_with('res://'):
		push_error('bakeTmx: só monta os mapas de dentro do projeto, e os dados estão em %s.' % TmwData.root)
		quit(1)
		return
	var ids := OS.get_cmdline_user_args()
	if ids.is_empty():
		for file in DirAccess.get_files_at(_maps):
			if file.get_extension() == 'tmx':
				ids.append(file.get_basename())
	var falhas := 0
	for id in ids:
		if not _montar(id):
			falhas += 1
	quit(1 if falhas else 0)


func _montar(id: String) -> bool:
	var tmx := _maps.path_join(id + '.tmx')
	var gridPath := _grids.path_join(id + '_grid.res')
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
	var ok := _salvar(map, _maps.path_join(id + '.scn'))
	map.free()
	ok = _salvar(map3d, TmxMap3D.scenePathOf(tmx)) and ok
	var camadas3d := map3d.get_child_count()
	map3d.free()
	ok = _salvarGrade(grid, gridPath) and ok
	if ok:
		print('%s → %s, %s e %s (%d células, %d camadas em 3D, %d paredes)' % [tmx.get_file(), id + '.scn',
				TmxMap3D.scenePathOf(tmx).get_file(), gridPath.get_file(), cells, camadas3d, grid.cells.count(MapGrid.WALL)])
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
