extends SceneTree
## Importa itens do item_db (o do TMW-BR ou o do tmwa) para uma tabela de itens
## do gdMana: só acrescenta os ids que faltam (itemDb.gd). Confere a tabela com
## o importador antes de gravar. Ver docs/ferramentas.md.
##
## godot --headless --path . --script res://addons/gdManaTools/importItemDb.gd -- <items.tsv> <item_db.txt>... [opções]
##   --ids=501-599,3000   só estes ids
##   --lock-equip         a arma, a armadura e o companheiro não se largam
##   --client=<items.xml> nomes do cliente de origem (para o item_db sem Label)
##   --check-client=<items.xml> avisa os itens novos que faltam neste cliente
##   --dry-run            só mostra o relatório
##   --verbose            lista também os ids que já estavam e os equipScripts

const ItemDb := preload("itemDb.gd")
const ItemTsv := preload("itemTsv.gd")
const TsvData := preload("res://addons/tsvEditor/tsvData.gd")

func _initialize() -> void:
	quit(_run(OS.get_cmdline_user_args()))

func _run(args: PackedStringArray) -> int:
	var files := PackedStringArray()
	var opts := {}
	for arg in args:
		if arg.begins_with('--'):
			var kv := arg.substr(2).split('=', true, 1)
			opts[kv[0]] = kv[1] if kv.size() > 1 else 'true'
		else:
			files.append(_path(arg))
	if files.size() < 2:
		printerr('uso: -- <items.tsv> <item_db.txt>... [--ids=501-599,3000] [--lock-equip] [--client=<items.xml>] [--check-client=<items.xml>] [--dry-run] [--verbose]')
		return 1
	var ids: Variant = _ids(opts.get('ids', ''))
	if ids == null:
		printerr("--ids: use números e faixas separados por vírgula (ex.: 501-599,3000)")
		return 1

	var db := ItemDb.new()
	for f in files.slice(1):
		db.readFile(f)
	if not db.errors.is_empty():
		_list('Erros no item_db:', db.errors, true)
		return 1
	var target := files[0]
	var table := TsvData.new()
	if FileAccess.file_exists(target):
		var err := table.loadFile(target)
		if err != OK:
			printerr('%s: não abriu (%s)' % [target, error_string(err)])
			return 1
	else:
		table.header = PackedStringArray(ItemTsv.new().itemProperties().keys())
		table.comments = PackedStringArray([' Tabela de itens, importada do item_db (importItemDb.gd).', ' !unique: id', ' !unique: key'])
	var names := ItemDb.clientItems(_path(opts.client)) if opts.has('client') else {}
	db.mergeInto(table, ids, names, opts.has('lock-equip'))
	if not db.errors.is_empty():
		_list('Erros:', db.errors, true)
		return 1

	print('%d linha(s) lida(s) do item_db; %d item(ns) novo(s) em %s; %d já estava(m) lá.' % [db.rows.size(), db.added.size(), target, db.skipped.size()])
	if opts.has('verbose'):
		var same := PackedStringArray()
		for id in db.skipped: same.append('%d (%s)' % [id, db.skipped[id]])
		_list('Já estavam (pelo id; não mudaram):', same)
	_list('Avisos:', db.warnings)
	_list('Precisam de um script ITEM_* (o useScript ficou vazio; docs/gdmana.md, "Uso de item"):', db.needScript)
	if opts.has('verbose'):
		_list('equipScripts não convertidos (o gdMana ainda não roda a coluna):', db.equipScripts)
	elif not db.equipScripts.is_empty():
		print('%d equipScript(s) não convertido(s) (o gdMana ainda não roda a coluna; --verbose lista).' % db.equipScripts.size())
	if opts.has('check-client'):
		var client := ItemDb.clientItems(_path(opts['check-client']))
		var missing := PackedStringArray()
		for id in db.added:
			if not client.has(id): missing.append(str(id))
		if missing: _list('Faltam no cliente (%s): o item, o ícone e o sprite' % opts['check-client'], [', '.join(missing)])

	# confere como o importador da Godot, pelo texto que seria gravado (as linhas certas)
	var check := TsvData.new()
	check.fromText(table.toText())
	var conv := ItemTsv.new()
	if conv.convert(check, target) == null:
		_list('A tabela não passou na importação (nada foi gravado):', conv.errors, true)
		return 1
	if db.added.is_empty() or opts.has('dry-run'):
		print('Nada gravado.' if db.added.is_empty() else 'Nada gravado (--dry-run).')
		return 0
	var err := table.saveFile(target)
	if err != OK:
		printerr('%s: não gravou (%s)' % [target, error_string(err)])
		return 1
	print('Gravado. Rode o --import (ou abra o editor) para gerar o enum dos itens.')
	return 0

func _list(title: String, lines: Array, error := false) -> void:
	if lines.is_empty(): return
	var text := title + '\n  ' + '\n  '.join(PackedStringArray(lines))
	if error: printerr(text)
	else: print(text)

# relativo = do projeto; ~ = a pasta do usuário
func _path(p: String) -> String:
	if p.begins_with('~/'):
		return OS.get_environment('HOME').path_join(p.substr(2))
	if p.begins_with('res://') or p.is_absolute_path():
		return p
	return 'res://' + p

# "501-599,3000" → {501: true, ..., 3000: true}; null se não serve
func _ids(text: String) -> Variant:
	var out := {}
	for part in text.split(',', false):
		var ab := part.strip_edges().split('-')
		if ab.size() > 2 or not Array(ab).all(func(s: String) -> bool: return s.is_valid_int()):
			return null
		for id in range(ab[0].to_int(), ab[-1].to_int() + 1):
			out[id] = true
	return out
