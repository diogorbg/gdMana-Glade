## PlayerStore num banco SQLite (o godot-sqlite, uma GDExtension fora do git:
## ver docs/gdmana.md, "Salvar e carregar"). Uma linha por jogador, com os dados
## em texto (var_to_str). O saveMany grava todos numa transação: ou todos, ou
## nenhum, para uma troca não duplicar item numa queda.
## Sem a extensão, o script compila e o open() falha: confira com available().
class_name SqlitePlayerStore extends PlayerStore

## A versão das tabelas (PRAGMA user_version), para uma mudança futura saber converter.
const SCHEMA := 1

## O arquivo do banco.
var path: String
## A conexão (um SQLite; sem tipo, para compilar sem a extensão). null = fechado.
var _db: Object

func _init(dbPath := 'user://players.db') -> void:
	path = dbPath

## Se a extensão godot-sqlite está carregada.
static func available() -> bool:
	return ClassDB.class_exists(&'SQLite')

## Abre (ou cria) o banco. Os outros métodos abrem sozinhos, se preciso.
func open() -> Error:
	if _db: return OK
	if not available():
		ManaLog.error('SqlitePlayerStore: falta a extensão godot-sqlite (addons/gdManaTools/installSqlite.gd).')
		return ERR_UNAVAILABLE
	var err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if err: return err
	var db: Object = ClassDB.instantiate(&'SQLite')
	db.set('path', path)
	db.set('default_extension', '')
	db.set('verbosity_level', 0)
	if not db.call('open_db'):
		ManaLog.error("SqlitePlayerStore: não consegui abrir '%s' (%s)." % [path, db.get('error_message')])
		return ERR_CANT_OPEN
	_db = db
	# WAL com FULL: o COMMIT que voltou OK já está no disco
	for sql in ['PRAGMA journal_mode = WAL', 'PRAGMA synchronous = FULL', 'PRAGMA busy_timeout = 5000',
			'CREATE TABLE IF NOT EXISTS players (name TEXT PRIMARY KEY, version INTEGER NOT NULL, '
			+ 'saved INTEGER NOT NULL, data TEXT NOT NULL)']:
		if not _query(sql):
			close()
			return ERR_CANT_OPEN
	var version: int = _select('PRAGMA user_version')[0].user_version
	if version > SCHEMA:
		ManaLog.error("SqlitePlayerStore: '%s' tem as tabelas da versão %d, e eu só conheço até a %d." % [path, version, SCHEMA])
		close()
		return ERR_INVALID_DATA
	if version < SCHEMA: _query('PRAGMA user_version = %d' % SCHEMA)
	return OK

func close() -> void:
	if _db: _db.call('close_db')
	_db = null

func _notification(what: int) -> void:
	# no PREDELETE, chamar o close() dá "null instance"
	if what == NOTIFICATION_PREDELETE and _db: _db.call('close_db')

func hasPlayer(playerName: String) -> bool:
	if open(): return false
	return not _select('SELECT 1 FROM players WHERE name = ?', [playerName]).is_empty()

func loadData(playerName: String) -> Dictionary:
	if open(): return {}
	var rows := _select('SELECT data FROM players WHERE name = ?', [playerName])
	if rows.is_empty(): return {}
	var data: Variant = str_to_var(rows[0].data)
	if data is not Dictionary:
		ManaLog.error("SqlitePlayerStore: os dados de '%s' em '%s' não se leem." % [playerName, path])
		return {}
	return data

func saveData(playerName: String, data: Dictionary) -> Error:
	return saveMany({playerName: data})

## Todos numa transação: se um falha, nenhum é salvo.
func saveMany(datas: Dictionary[String, Dictionary]) -> Error:
	var err := open()
	if err: return err
	for playerName in datas:
		if not playerName:
			ManaLog.error('SqlitePlayerStore: jogador sem nome.')
			return ERR_INVALID_PARAMETER
	if not _query('BEGIN IMMEDIATE'): return ERR_BUSY
	var now := int(Time.get_unix_time_from_system())
	for playerName in datas:
		var data := datas[playerName]
		if not _query('INSERT INTO players (name, version, saved, data) VALUES (?, ?, ?, ?) '
				+ 'ON CONFLICT (name) DO UPDATE SET version = excluded.version, saved = excluded.saved, '
				+ 'data = excluded.data', [playerName, int(data.get('version', 0)), now, var_to_str(data)]):
			_query('ROLLBACK')
			return FAILED
	if not _query('COMMIT'):
		_query('ROLLBACK')
		return FAILED
	return OK

func erasePlayer(playerName: String) -> Error:
	var err := open()
	if err: return err
	if not hasPlayer(playerName): return ERR_DOES_NOT_EXIST
	return OK if _query('DELETE FROM players WHERE name = ?', [playerName]) else FAILED

func playerNames() -> PackedStringArray:
	var names := PackedStringArray()
	if open(): return names
	for row in _select('SELECT name FROM players ORDER BY name'):
		names.append(row.name)
	return names

## Roda o SQL, avisando o erro.
func _query(sql: String, bindings := []) -> bool:
	if _db.call('query_with_bindings', sql, bindings): return true
	ManaLog.error("SqlitePlayerStore: '%s' falhou em '%s' (%s)." % [sql, path, _db.get('error_message')])
	return false

## As linhas do SELECT ([] se falhou).
func _select(sql: String, bindings := []) -> Array:
	return _db.get('query_result') if _query(sql, bindings) else []
