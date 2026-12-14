@tool
extends RefCounted

# Converte uma tabela de itens (TsvData) em ItemTableRes e gera o enum.
# As colunas são as propriedades exportadas do ItemRes, pelo nome: um campo
# novo no ItemRes vira coluna sem mexer aqui. Coluna que o ItemRes não tem é
# erro (pega erro de digitação no cabeçalho). Não depende do editor.

const TsvData := preload("res://addons/tsvEditor/tsvData.gd")
const REQUIRED: PackedStringArray = ["id", "key", "name"]

var errors := PackedStringArray()
var warnings := PackedStringArray()
var file := ""

## null se houve erro (ver `errors`)
func convert(data: TsvData, sourcePath: String) -> ItemTableRes:
	errors.clear()
	warnings.clear()
	file = sourcePath.get_file()
	var props := itemProperties()
	var cols: Dictionary[int, Dictionary] = {} # coluna → propriedade
	for c in data.columnCount():
		var h := data.header[c].strip_edges()
		if h.is_empty():
			errors.append("%s:1: coluna %d sem nome no cabeçalho" % [file, c + 1])
		elif not props.has(h):
			errors.append("%s:1: coluna '%s' não existe no ItemRes (existem: %s)" % [file, h, ", ".join(PackedStringArray(props.keys()))])
		elif cols.values().any(func(p: Dictionary) -> bool: return p.name == h):
			errors.append("%s:1: coluna '%s' repetida" % [file, h])
		elif int(props[h].type) not in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_STRING, TYPE_STRING_NAME]:
			errors.append("%s:1: coluna '%s': o tipo %s do ItemRes não dá para ler de texto" % [file, h, type_string(props[h].type)])
		else:
			cols[c] = props[h]
	for r in REQUIRED:
		if r not in data.header:
			errors.append("%s:1: falta a coluna '%s'" % [file, r])
	if not errors.is_empty():
		return null

	var table := ItemTableRes.new()
	var items: Dictionary[int, ItemRes] = {}
	var idLine: Dictionary[int, int] = {}
	var keyLine: Dictionary[String, int] = {}
	for i in data.rows.size():
		var row := data.rows[i]
		var line := data.lineOf(i)
		if "".join(row).strip_edges().is_empty():
			warnings.append("%s:%d: linha vazia ignorada" % [file, line])
			continue
		var item := ItemRes.new()
		var ok := true
		for c in cols:
			var p := cols[c]
			var text := row[c].strip_edges()
			var value: Variant = parseCell(text, p)
			if value == null:
				errors.append("%s:%d: coluna '%s': '%s' %s" % [file, line, p.name, text, expected(p)])
				ok = false
			else:
				item.set(p.name, value)
		if not ok:
			continue
		if item.id <= 0:
			errors.append("%s:%d: id precisa ser um inteiro maior que zero" % [file, line])
		elif idLine.has(item.id):
			errors.append("%s:%d: id %d repetido (já está na linha %d)" % [file, line, item.id, idLine[item.id]])
		if not item.key.is_valid_ascii_identifier():
			errors.append("%s:%d: key '%s' não serve de nome no enum (letras, números e _, sem começar por número)" % [file, line, item.key])
		elif keyLine.has(item.key):
			errors.append("%s:%d: key '%s' repetida (já está na linha %d)" % [file, line, item.key, keyLine[item.key]])
		if item.name.is_empty():
			errors.append("%s:%d: item sem name" % [file, line])
		# o de quest não pesa (senão um NPC não o daria a quem está carregado), e o
		# useScript o gastaria: para usá-lo, só por um script (ItemUse.setup)
		if item.type == ItemRes.Type.QUEST:
			for prop in ["weight", "loc", "useScript"]:
				if item.get(prop):
					errors.append("%s:%d: item de quest com %s (veio %s): deixe vazio" % [file, line, prop, item.get(prop)])
		idLine[item.id] = line
		keyLine[item.key] = line
		items[item.id] = item
	# os comandos do useScript, com os itens desta tabela (e não os do Registry,
	# que ainda é a tabela anterior)
	for id in items:
		var use := items[id].useScript
		if use.is_empty(): continue
		var err := ItemUse.check(use, keyLine)
		if err: errors.append("%s:%d: useScript: %s" % [file, idLine[id], err])
	if not errors.is_empty():
		return null
	table.items = items
	return table

## texto do script com o enum (as keys, na ordem do arquivo)
func enumSource(table: ItemTableRes, enumName: String, sourcePath: String) -> String:
	var out := "# Gerado pelo importador a partir de %s. Não edite: mude a tabela.\n\nenum %s {\n" % [sourcePath, enumName]
	for id in table.items:
		out += "\t%s = %d,\n" % [table.items[id].key, id]
	return out + "}\n"

# propriedades exportadas do script do ItemRes (sem as de prévia de tradução)
func itemProperties() -> Dictionary[String, Dictionary]:
	var out: Dictionary[String, Dictionary] = {}
	for p in ItemRes.new().get_property_list():
		var u: int = p.usage
		if u & PROPERTY_USAGE_SCRIPT_VARIABLE and u & PROPERTY_USAGE_STORAGE:
			out[p.name] = p
	return out

# valor da célula para a propriedade, ou null se não serve. Vazio = padrão.
# O enum aceita o nome (usable) ou o número (2), como no item_db.
func parseCell(text: String, p: Dictionary) -> Variant:
	var t: int = p.type
	if t == TYPE_INT and p.hint == PROPERTY_HINT_ENUM:
		if text.is_empty():
			return 0
		var want := normalize(text)
		for opt in String(p.hint_string).split(","):
			var kv := opt.split(":")
			if normalize(kv[0]) == want or (text.is_valid_int() and kv[1].to_int() == text.to_int()):
				return kv[1].to_int()
		return null
	match t:
		TYPE_INT:
			if text.is_empty(): return 0
			return text.to_int() if text.is_valid_int() else null
		TYPE_FLOAT:
			if text.is_empty(): return 0.0
			return text.to_float() if text.is_valid_float() else null
		TYPE_BOOL:
			match text.to_lower():
				"", "0", "false", "não", "nao": return false
				"1", "true", "sim": return true
			return null
		TYPE_STRING, TYPE_STRING_NAME:
			return text
	return null

func expected(p: Dictionary) -> String:
	if p.type == TYPE_INT and p.hint == PROPERTY_HINT_ENUM:
		var names := PackedStringArray()
		for opt in String(p.hint_string).split(","):
			var kv := opt.split(":")
			names.append("%s = %s" % [kv[1], normalize(kv[0])])
		return "não é um valor válido (use o número ou o nome: %s)" % ", ".join(names)
	match int(p.type):
		TYPE_INT: return "não é um número inteiro"
		TYPE_FLOAT: return "não é um número"
		TYPE_BOOL: return "não é sim/não (true/false, 1/0)"
	return "não é suportado (tipo %s)" % type_string(p.type)

# "Heal Item", "HEAL_ITEM" e "heal_item" → "healitem"
static func normalize(s: String) -> String:
	return s.to_lower().replace(" ", "").replace("_", "")
