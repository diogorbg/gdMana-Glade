@tool
extends VBoxContainer

# Tela principal do tsvEditor: a tabela num Tree com colunas editáveis.
# Ordenar e filtrar só mudam a visão: o arquivo é gravado na ordem original.

const TsvData := preload("tsvData.gd")
const META := "tsv_editor"
const DUP_COLOR := Color(0.9, 0.25, 0.25, 0.35)

var data := TsvData.new()
var path := ""
var dirty := false
var diskTime := 0
var sortCol := -1
var sortAsc := true

var tree: Tree
var filter: LineEdit
var fileLabel: Label
var statusLabel: Label
var fileDialog: EditorFileDialog
var confirm: ConfirmationDialog
var pending: Callable

func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	var bar := HBoxContainer.new()
	add_child(bar)
	bar.add_child(makeButton("Abrir", "Load", "Abrir um arquivo .tsv", askOpen))
	bar.add_child(makeButton("Recarregar", "Reload", "Ler de novo do disco (descarta as mudanças)", askReload))
	var save := makeButton("Salvar", "Save", "Salvar (Ctrl+S)", saveFile)
	var key := InputEventKey.new()
	key.keycode = KEY_S
	key.command_or_control_autoremap = true
	save.shortcut = Shortcut.new()
	save.shortcut.events = [key]
	save.shortcut_context = self
	bar.add_child(save)
	bar.add_child(VSeparator.new())
	bar.add_child(makeButton("Linha", "Add", "Adicionar uma linha no fim", addRow))
	bar.add_child(makeButton("Duplicar", "Duplicate", "Duplicar as linhas selecionadas", duplicateRows))
	bar.add_child(makeButton("Remover", "Remove", "Remover as linhas selecionadas", removeRows))
	bar.add_child(VSeparator.new())
	filter = LineEdit.new()
	filter.placeholder_text = "Filtrar..."
	filter.clear_button_enabled = true
	filter.right_icon = get_theme_icon("Search", "EditorIcons")
	filter.custom_minimum_size.x = 200 * EditorInterface.get_editor_scale()
	filter.text_changed.connect(func(_t: String) -> void: rebuild())
	bar.add_child(filter)
	fileLabel = Label.new()
	fileLabel.size_flags_horizontal = SIZE_EXPAND_FILL
	fileLabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fileLabel.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	fileLabel.mouse_filter = Control.MOUSE_FILTER_PASS  # para a dica com os comentários
	bar.add_child(fileLabel)

	tree = Tree.new()
	tree.size_flags_vertical = SIZE_EXPAND_FILL
	tree.hide_root = true
	tree.select_mode = Tree.SELECT_MULTI
	tree.column_titles_visible = true
	tree.item_edited.connect(onItemEdited)
	tree.column_title_clicked.connect(onTitleClicked)
	add_child(tree)

	statusLabel = Label.new()
	add_child(statusLabel)

	fileDialog = EditorFileDialog.new()
	fileDialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	fileDialog.access = EditorFileDialog.ACCESS_RESOURCES
	fileDialog.filters = PackedStringArray(["*.tsv ; Tabela TSV"])
	fileDialog.file_selected.connect(openFile)
	add_child(fileDialog)

	confirm = ConfirmationDialog.new()
	confirm.dialog_text = "Há mudanças não salvas. Descartar?"
	confirm.confirmed.connect(func() -> void: pending.call())
	add_child(confirm)

	var last: String = EditorInterface.get_editor_settings().get_project_metadata(META, "last_file", "")
	if FileAccess.file_exists(last):
		openFile(last)
	else:
		updateLabels()

func _notification(what: int) -> void:
	# voltou de outro programa (LibreOffice, git...): confere o disco
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_visible_in_tree():
		checkDisk()

func makeButton(text: String, icon: String, tip: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.icon = get_theme_icon(icon, "EditorIcons")
	b.tooltip_text = tip
	b.flat = true
	b.pressed.connect(action)
	return b

# --- arquivo ---

func askDiscard(action: Callable) -> void:
	if not dirty:
		action.call()
		return
	pending = action
	confirm.popup_centered()

func askOpen() -> void:
	askDiscard(func() -> void: fileDialog.popup_file_dialog())

func askReload() -> void:
	if not path.is_empty():
		askDiscard(func() -> void: openFile(path))

func openFile(p: String) -> void:
	var err := data.loadFile(p)
	if err != OK:
		push_error("tsvEditor: não deu para ler '%s' (%s)" % [p, error_string(err)])
		return
	path = p
	diskTime = FileAccess.get_modified_time(p)
	sortCol = -1
	setDirty(false)
	EditorInterface.get_editor_settings().set_project_metadata(META, "last_file", p)
	rebuild()

func saveFile() -> void:
	if path.is_empty() or not dirty:
		return
	var err := data.saveFile(path)
	if err != OK:
		push_error("tsvEditor: não deu para salvar '%s' (%s)" % [path, error_string(err)])
		return
	diskTime = FileAccess.get_modified_time(path)
	setDirty(false)
	# se o .tsv tem importador, reimporta já. Forçado: o editor compara a data
	# em segundos, e dois saves no mesmo segundo passariam batido.
	if FileAccess.file_exists(path + ".import"):
		EditorInterface.get_resource_filesystem().reimport_files([path])

## aberto pelo FileSystem (duplo clique num .tsv importado)
func openFromEditor(p: String) -> void:
	if p != path:
		askDiscard(func() -> void: openFile(p))

func checkDisk() -> void:
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var t := FileAccess.get_modified_time(path)
	if t == diskTime:
		return
	if dirty:
		updateLabels("O arquivo mudou no disco. Salvar sobrescreve; Recarregar descarta as suas mudanças.")
	else:
		openFile(path)

func setDirty(on: bool) -> void:
	dirty = on
	updateLabels()

func updateLabels(warning := "") -> void:
	if path.is_empty():
		fileLabel.text = "nenhum arquivo aberto"
		fileLabel.tooltip_text = ""
		statusLabel.text = ""
		return
	var notes := data.generalComments()
	fileLabel.text = path + (" (*)" if dirty else "") + ("  (?)" if notes else "")
	fileLabel.tooltip_text = notes
	var parts := PackedStringArray()
	var shown := tree.get_root().get_child_count() if tree.get_root() else 0
	parts.append("%d linha(s)" % data.rows.size())
	if shown != data.rows.size():
		parts.append("%d visível(is)" % shown)
	parts.append("%d coluna(s)" % data.columnCount())
	if data.columnCount() > 0:
		var dups := data.duplicates(0)
		if not dups.is_empty():
			parts.append("repetidos em '%s': %s" % [data.header[0], ", ".join(PackedStringArray(dups.keys()))])
	if data.movedComments > 0:
		parts.append("%d comentário(s) fora do topo: vão para o topo ao salvar" % data.movedComments)
	if data.longRows > 0:
		parts.append("%d linha(s) com colunas a mais que o cabeçalho" % data.longRows)
	if not warning.is_empty():
		parts.append(warning)
	statusLabel.text = "  ·  ".join(parts)

# --- tabela ---

func rebuild() -> void:
	tree.clear()
	var n := data.columnCount()
	tree.columns = maxi(n, 1)
	var root := tree.create_item()
	for c in n:
		tree.set_column_title(c, titleOf(c))
		var doc := data.columnDoc(data.header[c])
		tree.set_column_title_tooltip_text(c, data.header[c] + ("\n\n" + doc if doc else ""))
		tree.set_column_title_alignment(c, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_clip_content(c, true)
		tree.set_column_expand(c, c == n - 1)
		tree.set_column_custom_minimum_width(c, widthOf(c))
	for i in visibleRows():
		var item := tree.create_item(root)
		item.set_metadata(0, i)
		for c in n:
			var v := data.rows[i][c]
			item.set_text(c, v)
			item.set_tooltip_text(c, v)
			item.set_editable(c, true)
	paintDuplicates()
	updateLabels()

func titleOf(col: int) -> String:
	var t := data.header[col] if not data.header[col].is_empty() else "(coluna %d)" % (col + 1)
	if col == sortCol:
		t += " ▲" if sortAsc else " ▼"
	return t

# largura pelo conteúdo, com limite (o texto cortado aparece na dica)
func widthOf(col: int) -> int:
	var font := tree.get_theme_font("font")
	var fsize := tree.get_theme_font_size("font_size")
	var w := font.get_string_size(titleOf(col) + "  ▲", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	for i in mini(data.rows.size(), 300):
		w = maxf(w, font.get_string_size(data.rows[i][col], HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
	var scale := EditorInterface.get_editor_scale()
	return clampi(int(w + 20 * scale), int(40 * scale), int(320 * scale))

func visibleRows() -> Array[int]:
	var out: Array[int] = []
	var f := filter.text.strip_edges().to_lower()
	for i in data.rows.size():
		if f.is_empty() or "\t".join(data.rows[i]).to_lower().contains(f):
			out.append(i)
	if sortCol >= 0:
		var numeric := data.isNumeric(sortCol)
		out.sort_custom(func(a: int, b: int) -> bool: return rowLess(a, b, numeric))
	return out

# vazios sempre no fim; empate fica na ordem do arquivo
func rowLess(a: int, b: int, numeric: bool) -> bool:
	var va := data.rows[a][sortCol]
	var vb := data.rows[b][sortCol]
	if va.is_empty() != vb.is_empty():
		return vb.is_empty()
	var cmp := 0
	if numeric and not va.is_empty():
		cmp = signi(int(signf(va.to_float() - vb.to_float())))
	else:
		cmp = va.naturalnocasecmp_to(vb)
	if cmp == 0:
		return a < b
	return cmp < 0 if sortAsc else cmp > 0

func paintDuplicates() -> void:
	if data.columnCount() == 0 or tree.get_root() == null:
		return
	var dups := data.duplicates(0)
	for item in tree.get_root().get_children():
		if dups.has(item.get_text(0)):
			item.set_custom_bg_color(0, DUP_COLOR)
			item.set_tooltip_text(0, "'%s' aparece %d vezes" % [item.get_text(0), dups[item.get_text(0)]])
		else:
			item.clear_custom_bg_color(0)
			item.set_tooltip_text(0, item.get_text(0))

func onItemEdited() -> void:
	var item := tree.get_edited()
	var col := tree.get_edited_column()
	var i: int = item.get_metadata(0)
	var v := TsvData.clean(item.get_text(col))
	if v != item.get_text(col):
		item.set_text(col, v)
	if v == data.rows[i][col]:
		return
	data.setCell(i, col, v)
	item.set_tooltip_text(col, v)
	if col == 0:
		paintDuplicates()
	setDirty(true)

# ▲ → ▼ → ordem do arquivo
func onTitleClicked(col: int, button: int) -> void:
	if button != MOUSE_BUTTON_LEFT:
		return
	if col != sortCol:
		sortCol = col
		sortAsc = true
	elif sortAsc:
		sortAsc = false
	else:
		sortCol = -1
	rebuild()

func selectedRows() -> Array[int]:
	var out: Array[int] = []
	var item := tree.get_next_selected(null)
	while item:
		out.append(item.get_metadata(0))
		item = tree.get_next_selected(item)
	return out

# seleciona a linha do arquivo e, se pedir, começa a editar a célula
func focusRow(row: int, col := -1) -> void:
	for item in tree.get_root().get_children():
		if item.get_metadata(0) == row:
			tree.set_selected(item, maxi(col, 0))
			tree.scroll_to_item(item)
			if col >= 0:
				editSelected.call_deferred()
			return

# adiado: o Tree precisa do frame para posicionar a célula
func editSelected() -> void:
	if tree.get_selected():
		tree.edit_selected(true)

func addRow() -> void:
	if path.is_empty():
		return
	var r := data.emptyRow()
	var next := data.nextInt(0)
	if next > 0:
		r[0] = str(next)
	data.rows.append(r)
	filter.text = ""
	setDirty(true)
	rebuild()
	focusRow(data.rows.size() - 1, 1 if next > 0 and data.columnCount() > 1 else 0)

# a cópia entra logo abaixo do original; id inteiro ganha o próximo número
func duplicateRows() -> void:
	var sel := selectedRows()
	if sel.is_empty():
		return
	sel.sort()
	var last := -1
	for k in range(sel.size() - 1, -1, -1):
		var r := data.rows[sel[k]].duplicate()
		var next := data.nextInt(0)
		if next > 0:
			r[0] = str(next)
		data.rows.insert(sel[k] + 1, r)
		last = sel[k] + 1
	setDirty(true)
	rebuild()
	focusRow(last)

func removeRows() -> void:
	var sel := selectedRows()
	if sel.is_empty():
		return
	sel.sort()
	for k in range(sel.size() - 1, -1, -1):
		data.rows.remove_at(sel[k])
	setDirty(true)
	rebuild()
