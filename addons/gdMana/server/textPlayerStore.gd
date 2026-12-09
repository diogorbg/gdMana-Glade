## PlayerStore em texto: um arquivo por jogador, no formato do ConfigFile, para
## ler e conferir à mão o que se salva. Os valores simples ficam em [player], e
## cada Dictionary (quests, items...) numa seção com o nome dele; itens,
## equipamento, skills e efeitos levam o nome num comentário, e os tempos das
## quests, a data.
## A última linha é END: sem ela, o arquivo parou no meio e não é lido. Antes
## de gravar, copia o arquivo inteiro para <nome>.cfg.bak, que o loadData usa se
## o .cfg não se lê. Serve para testes, não para produção.
class_name TextPlayerStore extends PlayerStore

## A última linha do arquivo inteiro.
const END := '; fim'

## A pasta dos arquivos.
var folder: String

func _init(path := 'user://players') -> void:
	folder = path

## O arquivo do jogador (o nome vira um nome de arquivo válido).
func pathOf(playerName: String) -> String:
	return folder.path_join(playerName.validate_filename() + '.cfg')

func hasPlayer(playerName: String) -> bool:
	return FileAccess.file_exists(pathOf(playerName))

func loadData(playerName: String) -> Dictionary:
	var path := pathOf(playerName)
	if not FileAccess.file_exists(path): return {}
	var data := _readFile(path, playerName)
	if data.is_empty() and FileAccess.file_exists(path + '.bak'):
		ManaLog.warning("TextPlayerStore: usei a cópia '%s.bak'." % path)
		data = _readFile(path + '.bak', playerName)
	return data

func _readFile(path: String, playerName: String) -> Dictionary:
	var cfg := _loadWhole(path, true)
	if not cfg: return {}
	var data := {}
	for section in cfg.get_sections():
		var dict := {}
		for key in cfg.get_section_keys(section):
			dict[int(key) if key.is_valid_int() else key] = cfg.get_value(section, key)
		if section == 'player': data.merge(dict)
		else: data[section] = dict
	# dois nomes podem dar o mesmo arquivo ('a/b' e 'a_b')
	if data.get('name') != playerName:
		ManaLog.error("TextPlayerStore: '%s' é de '%s', não de '%s'." % [path, data.get('name'), playerName])
		return {}
	return data

func saveData(playerName: String, data: Dictionary) -> Error:
	if not playerName:
		ManaLog.error('TextPlayerStore: jogador sem nome.')
		return ERR_INVALID_PARAMETER
	var path := pathOf(playerName)
	var other := _nameIn(path)
	if other and other != playerName:
		ManaLog.error("TextPlayerStore: '%s' já é de '%s', não salvei '%s'." % [path, other, playerName])
		return ERR_ALREADY_EXISTS
	var err := DirAccess.make_dir_recursive_absolute(folder)
	if err: return err
	# só o arquivo que se lê vira cópia, senão um save quebrado apagaria a boa
	if other and _loadWhole(path): DirAccess.copy_absolute(path, path + '.bak')
	var f := FileAccess.open(path, FileAccess.WRITE)
	if not f:
		ManaLog.error("TextPlayerStore: não consegui gravar '%s' (%s)." % [path, error_string(FileAccess.get_open_error())])
		return FileAccess.get_open_error()
	f.store_string(_toText(playerName, data))
	return OK

func erasePlayer(playerName: String) -> Error:
	if not hasPlayer(playerName): return ERR_DOES_NOT_EXIST
	var path := pathOf(playerName)
	if _nameIn(path) != playerName: return ERR_FILE_NO_PERMISSION
	if FileAccess.file_exists(path + '.bak'): DirAccess.remove_absolute(path + '.bak')
	return DirAccess.remove_absolute(path)

func playerNames() -> PackedStringArray:
	var names := PackedStringArray()
	if not DirAccess.dir_exists_absolute(folder): return names
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() != 'cfg': continue
		var playerName := _nameIn(folder.path_join(file))
		if playerName: names.append(playerName)
	return names

## O arquivo lido, se foi gravado até o END (null se não).
func _loadWhole(path: String, report := false) -> ConfigFile:
	var text := FileAccess.get_file_as_string(path)
	# rstrip: editado à mão, pode vir com CRLF ou sem a quebra final
	if not text.rstrip(' \t\r\n').ends_with('\n' + END):
		if report:
			ManaLog.error("TextPlayerStore: '%s' parou no meio (falta a última linha, '%s')." % [path, END])
		return null
	var cfg := ConfigFile.new()
	var err := cfg.parse(text)
	if err:
		if report: ManaLog.error("TextPlayerStore: não consegui ler '%s' (%s)." % [path, error_string(err)])
		return null
	return cfg

## O nome do jogador gravado no arquivo ('' se não há arquivo ou nome).
func _nameIn(path: String) -> String:
	var cfg := ConfigFile.new()
	if cfg.load(path): return ''
	return str(cfg.get_value('player', 'name', ''))

func _toText(playerName: String, data: Dictionary) -> String:
	var lines := PackedStringArray(['; %s, salvo em %s (TextPlayerStore)' % [
		playerName, Time.get_datetime_string_from_system(false, true)], '', '[player]'])
	var sections := PackedStringArray()
	for key in data:
		if data[key] is Dictionary: sections.append(key)
		else: lines.append('%s=%s' % [_key(key), var_to_str(data[key])])
	for section in sections:
		lines.append_array(['', '[%s]' % section])
		var dict: Dictionary = data[section]
		for key in dict:
			var line := '%s=%s' % [_key(key), var_to_str(dict[key])]
			var note := _note(section, key, dict[key])
			lines.append(line + (' ; ' + note if note else ''))
	lines.append_array(['', END])
	return '\n'.join(lines) + '\n'

## A chave no formato do ConfigFile (entre aspas, se não é só letras, números e _).
static func _key(key: Variant) -> String:
	var text := str(key)
	for c in text:
		if not (c.is_valid_identifier() or c.is_valid_int()):
			return '"%s"' % text.c_escape()
	return text

## O comentário da linha: o nome do item (e a posição, no equipamento), da
## skill ou do efeito, ou a data do tempo da quest.
static func _note(section: String, key: Variant, value: Variant) -> String:
	match section:
		'questTimes':
			if value is int and value > 0:
				return Time.get_datetime_string_from_unix_time(value, true) + ' UTC'
		'items': return Registry.itemName(key)
		'skills': return Registry.skillName(key)
		'effects':
			if value is Array and value.size() == 2:
				return '%s: faltam %.1f s, valor %s' % [Registry.effectName(key), value[0] / 1000.0, value[1]]
		'equipment':
			var loc: Variant = ItemRes.Loc.find_key(key)
			return '%s: %s' % [loc if loc != null else key, Registry.itemName(value)]
	return ''
