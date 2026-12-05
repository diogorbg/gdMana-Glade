extends SceneTree
## Baixa o godot-sqlite (GDExtension, MIT) para addons/godot-sqlite/, que fica
## fora do git: o SqlitePlayerStore precisa dele. Confere o SHA-256 do zip e
## extrai só o Windows e o Linux x86_64. Depois, roda o --import, que registra
## a extensão no .godot/extension_list.cfg. Ver docs/ferramentas.md.
##
## godot --headless --path . --script res://addons/gdManaTools/installSqlite.gd
## (-- <arquivo.zip> usa um zip já baixado; -- --force instala de novo a mesma versão)

const VERSION := 'v4.9'
const URL := 'https://github.com/2shady4u/godot-sqlite/releases/download/%s/addons.zip' % VERSION
const SHA256 := '95e91b72fe32984a84edaf6357a78753661f37a170cb362f5b948e0ede7c2cb0'
const DEST := 'res://addons/godot-sqlite'
## A versão instalada, para não baixar de novo.
const VERSION_FILE := DEST + '/VERSION'
const ZIP_PREFIX := 'addons/godot-sqlite/'
## O que se extrai (o plugin.cfg e o godot-sqlite.gd são um EditorPlugin vazio).
const FILES: PackedStringArray = [
	'LICENSE.md', 'gdsqlite.gdextension', 'gdsqlite.gdextension.uid',
	'bin/libgdsqlite.windows.template_debug.x86_64.dll',
	'bin/libgdsqlite.windows.template_release.x86_64.dll',
	'bin/libgdsqlite.linux.template_debug.x86_64.so',
	'bin/libgdsqlite.linux.template_release.x86_64.so',
]
const DOWNLOAD := 'user://godot-sqlite-%s.zip' % VERSION


func _initialize() -> void:
	var force := false
	var zip := ''
	for arg in OS.get_cmdline_user_args():
		if arg == '--force': force = true
		else: zip = arg
	if not force and FileAccess.get_file_as_string(VERSION_FILE).strip_edges() == VERSION:
		print('installSqlite: o godot-sqlite %s já está em %s (-- --force instala de novo).' % [VERSION, DEST])
		if _registered(): quit()
		else: _finish(OK)
		return
	if zip:
		_finish(_install(zip))
		return
	print('installSqlite: baixando %s ...' % URL)
	var http := HTTPRequest.new()
	http.download_file = DOWNLOAD
	http.use_threads = true
	http.timeout = 600
	root.add_child(http)
	http.request_completed.connect(_downloaded)
	# no _initialize, o root ainda não está na árvore
	await process_frame
	var err := http.request(URL)
	if err:
		push_error('installSqlite: não consegui começar o download (%s).' % error_string(err))
		quit(1)


func _downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		push_error('installSqlite: o download falhou (resultado %d, HTTP %d).' % [result, code])
		quit(1)
		return
	var err := _install(DOWNLOAD)
	DirAccess.remove_absolute(DOWNLOAD)
	_finish(err)


func _install(zip: String) -> Error:
	var sha := FileAccess.get_sha256(zip)
	if sha != SHA256:
		push_error("installSqlite: o SHA-256 de '%s' é %s, e o da %s é %s." % [zip, sha, VERSION, SHA256])
		return ERR_FILE_CORRUPT
	var reader := ZIPReader.new()
	var err := reader.open(zip)
	if err:
		push_error("installSqlite: não consegui abrir '%s' (%s)." % [zip, error_string(err)])
		return err
	for file in FILES:
		var bytes := reader.read_file(ZIP_PREFIX + file)
		if bytes.is_empty():
			push_error("installSqlite: falta '%s' no zip." % file)
			return ERR_FILE_NOT_FOUND
		var path := DEST.path_join(file)
		err = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		# grava ao lado e troca: escrever por cima da biblioteca carregada derruba o processo
		var f := FileAccess.open(path + '.tmp', FileAccess.WRITE) if not err else null
		if not f:
			push_error("installSqlite: não consegui gravar '%s'." % path)
			return ERR_CANT_CREATE
		f.store_buffer(bytes)
		f.close()
		err = DirAccess.rename_absolute(path + '.tmp', path)
		if err:
			DirAccess.remove_absolute(path + '.tmp')
			push_error("installSqlite: não consegui trocar '%s' (%s). Feche o editor e tente de novo." % [path, error_string(err)])
			return err
	FileAccess.open(VERSION_FILE, FileAccess.WRITE).store_line(VERSION)
	print('installSqlite: godot-sqlite %s instalado em %s.' % [VERSION, DEST])
	return OK


## Registra a extensão (o --import faz o editor varrer o projeto).
func _finish(err: Error) -> void:
	if not err:
		var output := []
		var code := OS.execute(OS.get_executable_path(),
			['--headless', '--path', ProjectSettings.globalize_path('res://'), '--import'], output, true)
		if code:
			push_error('installSqlite: o --import saiu com %d. Rode-o à mão:\n%s' % [code, ''.join(output)])
			err = FAILED
		elif not _registered():
			push_warning('installSqlite: a extensão não apareceu no .godot/extension_list.cfg. Abra o projeto no editor.')
	quit(1 if err else 0)


func _registered() -> bool:
	return FileAccess.get_file_as_string('res://.godot/extension_list.cfg').contains(DEST)
