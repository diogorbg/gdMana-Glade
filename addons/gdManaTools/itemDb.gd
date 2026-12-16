@tool
extends RefCounted

# Lê o item_db do eAthena (o do TMW-BR) e do tmwa (o do TMW) e junta os itens
# numa tabela de itens do gdMana (TsvData com o cabeçalho do items.tsv): só
# acrescenta os ids que faltam, sem mexer nas linhas que já estão lá. Os de/para
# de type, loc e mode ficam aqui. Não depende do editor. Ver docs/ferramentas.md.

const TsvData := preload("res://addons/tsvEditor/tsvData.gd")

## As 19 colunas de cada formato. O do TMW-BR tem o Label; o do tmwa, o Mode.
const COLUMNS_BR: PackedStringArray = ['id', 'name', 'label', 'type', 'price', 'sell', 'weight', 'atk', 'def', 'range', 'mbonus', 'slot', 'gender', 'loc', 'wlv', 'lvl', 'view', 'use', 'equip']
const COLUMNS_TMWA: PackedStringArray = ['id', 'name', 'type', 'price', 'sell', 'weight', 'atk', 'def', 'range', 'mbonus', 'slot', 'gender', 'loc', 'wlv', 'lvl', 'view', 'mode', 'use', 'equip']

## type do item_db → ItemRes.Type. O 6 (carta) e o 8 (equipamento de pet) não
## têm par: viram ETC, com aviso.
const TYPES := {
	0: ItemRes.Type.USABLE, 2: ItemRes.Type.USABLE, 11: ItemRes.Type.USABLE,
	3: ItemRes.Type.ETC, 4: ItemRes.Type.WEAPON, 5: ItemRes.Type.ARMOR,
	7: ItemRes.Type.COMPANION, 10: ItemRes.Type.AMMO,
}
## bit do loc do item_db → ItemRes.Loc
const LOCS := {
	1: ItemRes.Loc.LEGS, 2: ItemRes.Loc.WEAPON, 4: ItemRes.Loc.HANDS,
	8: ItemRes.Loc.BACK, 16: ItemRes.Loc.ACCESSORY_1, 32: ItemRes.Loc.SHIELD,
	64: ItemRes.Loc.FEET, 128: ItemRes.Loc.ACCESSORY_2, 256: ItemRes.Loc.HEAD,
	512: ItemRes.Loc.TORSO, 32768: ItemRes.Loc.AMMO,
}
## bit do Mode do tmwa → ItemRes.Lock
const MODES := {
	1: ItemRes.Lock.DROP, 2: ItemRes.Lock.TRADE,
	4: ItemRes.Lock.SELL, 8: ItemRes.Lock.STORAGE,
}
## o item usado não se gasta: o useScript não tem como dizer isso
const MODE_KEEP_AFTER_USE := 16
## a arma não gasta munição: ignorado
const MODE_DONT_USE_AMMO := 32
const ACCENTS := {'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'é': 'e', 'ê': 'e', 'í': 'i', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ú': 'u', 'ü': 'u', 'ç': 'c'}

static var _heal := RegEx.create_from_string('(?i)^(?:itemheal|heal)\\s+(-?\\d+)\\s*,\\s*(-?\\d+)(?:\\s*,\\s*\\d+)?$')
static var _getItem := RegEx.create_from_string('(?i)^getitem\\s+("[^"]*"|\\d+)\\s*,\\s*(\\d+)$')
static var _word := RegEx.create_from_string('[A-Za-z0-9]+')
static var _camel := RegEx.create_from_string('([a-z0-9])([A-Z])')

## As linhas lidas: {where, id, name, label?, type, ..., use, equip} (os textos
## das células, pelos nomes das COLUMNS_*).
var rows: Array[Dictionary] = []
var errors := PackedStringArray()
var warnings := PackedStringArray()

## O que o mergeInto() fez, para o relatório.
var added: Array[int] = []
## os ids que já estavam na tabela: {id: o name que veio}
var skipped: Dictionary[int, String] = {}
## os usos que precisam de um script ITEM_* (o useScript ficou vazio)
var needScript := PackedStringArray()
## os equipScripts não convertidos (o gdMana ainda não roda a coluna)
var equipScripts := PackedStringArray()

func readFile(path: String) -> bool:
	var text := FileAccess.get_file_as_string(path)
	if FileAccess.get_open_error() != OK:
		errors.append("%s: não abriu (%s)" % [path, error_string(FileAccess.get_open_error())])
		return false
	readText(text, path.get_file())
	return true

func readText(text: String, file: String) -> void:
	var lines := text.trim_prefix('﻿').split('\n')
	for i in lines.size():
		var line := lines[i].strip_edges()
		if line.is_empty() or line.begins_with('//') or line.begins_with('#'):
			continue
		var where := '%s:%d' % [file, i + 1]
		var cells := splitLine(line)
		# a vírgula sobrando no fim (o eAthena ignora)
		while cells.size() > 19 and cells[-1].is_empty():
			cells.resize(cells.size() - 1)
		if cells[0] == '0':
			continue # o DEFAULT do eAthena: o padrão dos campos, e não um item
		if cells.size() != 19:
			errors.append("%s: %d colunas (o item_db tem 19)" % [where, cells.size()])
			continue
		var cols := COLUMNS_TMWA if cells[2].is_valid_int() else COLUMNS_BR
		var row := {where = where}
		for c in cols.size():
			row[cols[c]] = cells[c]
		if not cells[0].is_valid_int() or cells[0].to_int() <= 0:
			errors.append("%s: id '%s' não é um número maior que zero" % [where, cells[0]])
			continue
		row.id = cells[0].to_int()
		rows.append(row)

## Separa pelas vírgulas de fora das chaves e das aspas (os scripts têm vírgulas).
static func splitLine(line: String) -> PackedStringArray:
	var out := PackedStringArray()
	var depth := 0
	var quote := false
	var start := 0
	for i in line.length():
		var ch := line[i]
		if quote:
			if ch == '"': quote = false
		elif ch == '"': quote = true
		elif ch == '{': depth += 1
		elif ch == '}': depth -= 1
		elif ch == ',' and depth == 0:
			out.append(line.substr(start, i - start).strip_edges())
			start = i + 1
	out.append(line.substr(start).strip_edges())
	return out

## Junta em `table` os itens lidos que ela não tem (pelo id), na ordem dos ids.
## `ids`: só estes (vazio = todos). `clientNames`: id → nome, para o formato sem
## Label. `lockEquip`: a arma, a armadura e o companheiro ganham Lock.DROP.
func mergeInto(table: TsvData, ids: Dictionary = {}, clientNames: Dictionary = {}, lockEquip := false) -> void:
	var idCol := table.header.find('id')
	var keyCol := table.header.find('key')
	if idCol < 0 or keyCol < 0:
		errors.append("a tabela não tem as colunas id e key")
		return
	var keys: Dictionary[int, String] = {}
	var usedKeys: Dictionary[String, int] = {}
	for r in table.rows:
		if r[idCol].is_valid_int():
			keys[r[idCol].to_int()] = r[keyCol]
			usedKeys[r[keyCol]] = r[idCol].to_int()
	var byName: Dictionary[String, int] = {}
	for row in rows:
		byName.get_or_add(String(row.name).to_lower(), row.id)

	var chosen: Array[Dictionary] = []
	var seen: Dictionary[int, bool] = {}
	for row in rows:
		var id: int = row.id
		if not ids.is_empty() and not ids.has(id):
			continue
		if seen.has(id):
			warnings.append("%s: id %d repetido no item_db: fica o primeiro" % [row.where, id])
			continue
		seen[id] = true
		if keys.has(id):
			skipped[id] = nameOf(row, clientNames)
			continue
		var key := makeKey(row.name)
		if usedKeys.has(key):
			warnings.append("%s: key '%s' já é do item %d: ficou '%s_%d'" % [row.where, key, usedKeys[key], key, id])
			key += '_%d' % id
		row.key = key
		keys[id] = key
		usedKeys[key] = id
		chosen.append(row)
	chosen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)

	var lost: Dictionary[String, bool] = {}
	for row in chosen:
		var values := convertRow(row, clientNames, lockEquip, keys, byName)
		var cells := table.emptyRow()
		for col: String in values:
			var c := table.header.find(col)
			if c >= 0: cells[c] = values[col]
			elif values[col] and not lost.has(col):
				lost[col] = true
				warnings.append("a tabela não tem a coluna '%s': os valores dela ficaram de fora" % col)
		table.rows.insert(_insertAt(table, idCol, row.id), cells)
		added.append(row.id)

# o índice da primeira linha de id maior (as linhas da tabela não mudam de ordem)
func _insertAt(table: TsvData, idCol: int, id: int) -> int:
	for i in table.rows.size():
		var cell: String = table.rows[i][idCol]
		if cell.is_valid_int() and cell.to_int() > id:
			return i
	return table.rows.size()

## As células da tabela (coluna → texto) de uma linha do item_db.
func convertRow(row: Dictionary, clientNames: Dictionary, lockEquip: bool, keys: Dictionary, byName: Dictionary) -> Dictionary:
	var where: String = row.where
	var dbType := _int(row, 'type')
	var type: int = TYPES.get(dbType, ItemRes.Type.ETC)
	if not TYPES.has(dbType):
		warnings.append("%s: type %d não existe no gdMana: virou %d (diversos)" % [where, dbType, type])
	var dbLoc := _int(row, 'loc')
	var loc := 0
	for bit: int in LOCS:
		if dbLoc & bit:
			loc |= LOCS[bit]
			dbLoc &= ~bit
	if dbLoc:
		warnings.append("%s: bits %d do loc sem par no gdMana: ficaram de fora" % [where, dbLoc])
	var mode := _int(row, 'mode') if row.has('mode') else 0
	var locks := 0
	for bit: int in MODES:
		if mode & bit: locks |= MODES[bit]
	if lockEquip and type in [ItemRes.Type.WEAPON, ItemRes.Type.ARMOR, ItemRes.Type.COMPANION]:
		locks |= ItemRes.Lock.DROP
	var key: String = row.key
	var use := ''
	var useRaw := stripBraces(row.use)
	if useRaw:
		var r := convertUse(useRaw, keys, byName)
		if mode & MODE_KEEP_AFTER_USE:
			r = {error = 'o item não se gasta (Mode 16)'}
		if r.has('error'):
			needScript.append("%d %s: { %s } (%s)" % [row.id, key, useRaw, r.error])
		else:
			use = r.text
	var equipRaw := stripBraces(row.equip)
	if equipRaw:
		equipScripts.append("%d %s: { %s }" % [row.id, key, equipRaw])
	return {
		id = str(row.id), key = key, name = nameOf(row, clientNames),
		type = str(type), price = str(_int(row, 'price')), sell = _cell(row, 'sell'),
		weight = str(_int(row, 'weight')), locks = _num(locks),
		atk = _cell(row, 'atk'), def = _cell(row, 'def'), range = _cell(row, 'range'),
		mbonus = _cell(row, 'mbonus'), gender = _cell(row, 'gender'), loc = _num(loc),
		wlv = _cell(row, 'wlv'), lvl = _cell(row, 'lvl'), view = _cell(row, 'view'),
		useScript = use,
	}

## O uso no formato do useScript, ou {error} se algum comando não tem par: aí
## nada se converte, porque o item seria gasto sem o resto do efeito.
func convertUse(script: String, keys: Dictionary, byName: Dictionary) -> Dictionary:
	var out := PackedStringArray()
	for part in ItemUse.splitCommands(script):
		var m := _heal.search(part)
		if m:
			out.append('itemHeal(%d, %d)' % [m.get_string(1).to_int(), m.get_string(2).to_int()])
			continue
		m = _getItem.search(part)
		if m:
			var arg := m.get_string(1)
			var id := arg.to_int()
			if not arg.is_valid_int():
				id = byName.get(arg.trim_prefix('"').trim_suffix('"').to_lower(), 0)
			if not keys.has(id):
				return {error = "o item %s do getitem não está na tabela" % arg}
			out.append('addItem(%s.%s, %d)' % [ItemUse.ITEM_INPUT, keys[id], m.get_string(2).to_int()])
			continue
		return {error = "'%s' não tem comando no ItemUse" % part.split(' ')[0]}
	return {text = '; '.join(out)}

## O name: o Label (TMW-BR), o do cliente ou o Name com espaços (CactusDrink →
## Cactus Drink).
static func nameOf(row: Dictionary, clientNames: Dictionary) -> String:
	if row.get('label', ''):
		return row.label
	if clientNames.has(row.id):
		return clientNames[row.id]
	return _camel.sub(row.name, '$1 $2', true)

## O nome no enum: o Name em camelCase, sem acento (CactusDrink → cactusDrink,
## "Poção de Cactus" → pocaoDeCactus).
static func makeKey(dbName: String) -> String:
	var plain := ''
	for ch in dbName:
		plain += ACCENTS.get(ch.to_lower(), ch)
	var key := ''
	for m in _word.search_all(plain):
		var w := m.get_string()
		key += w if key.is_empty() else w[0].to_upper() + w.substr(1)
	if key.is_empty() or key[0].is_valid_int():
		return 'item' + key
	# a sigla do começo vai inteira para minúsculas (TMWBirthdayGift → tmwBirthdayGift)
	var caps := 0
	while caps < key.length() and key[caps] != key[caps].to_lower():
		caps += 1
	if caps > 1 and caps < key.length():
		caps -= 1
	caps = maxi(caps, 1)
	return key.left(caps).to_lower() + key.substr(caps)

static func stripBraces(text: String) -> String:
	var t := text.strip_edges()
	if t.begins_with('{') and t.ends_with('}'):
		t = t.substr(1, t.length() - 2).strip_edges()
	return t

## Os itens de um items.xml de cliente (id → name), seguindo os <include> (que
## são relativos à pasta do primeiro arquivo, a raiz dos dados).
static func clientItems(path: String, out: Dictionary = {}, root := '') -> Dictionary:
	if root.is_empty():
		root = path.get_base_dir()
	var xml := XMLParser.new()
	if xml.open(path) != OK:
		ManaLog.warning("itemDb: não abriu o %s" % path)
		return out
	while xml.read() == OK:
		if xml.get_node_type() != XMLParser.NODE_ELEMENT:
			continue
		match xml.get_node_name():
			'include':
				clientItems(root.path_join(xml.get_named_attribute_value_safe('name')), out, root)
			'item':
				var id := xml.get_named_attribute_value_safe('id')
				if id.is_valid_int() and id.to_int() > 0:
					out[id.to_int()] = xml.get_named_attribute_value_safe('name')
	return out

func _int(row: Dictionary, col: String) -> int:
	var text: String = row.get(col, '')
	if text.is_empty():
		return 0
	if not text.is_valid_int():
		warnings.append("%s: %s '%s' não é um número: ficou 0" % [row.where, col, text])
		return 0
	return text.to_int()

# a célula como número, vazia se 0 (como no items.tsv)
func _cell(row: Dictionary, col: String) -> String:
	return _num(_int(row, col))

static func _num(n: int) -> String:
	return str(n) if n else ''
