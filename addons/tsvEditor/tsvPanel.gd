@tool
extends VBoxContainer

# Tela principal do tsvEditor: a tabela num Tree com colunas editáveis.
# Ordenar e filtrar só mudam a visão: o arquivo é gravado na ordem original.
# No modo de seleção múltipla, o Tree só pinta a célula clicada: o fundo da
# linha selecionada e o da linha sob o mouse são pintados aqui (paintItem).
# Pelo tipo da coluna (setupCell): enum é uma lista (CELL_MODE_RANGE com as
# opções no texto) e flags abre o painel de caixas de marcar (CELL_MODE_CUSTOM
# → custom_popup_edited → openFlags). Célula fora do tipo fica como texto,
# para dar para corrigir digitando.

const TsvData := preload("tsvData.gd")
const META := "tsv_editor"
const DUP_COLOR := Color(0.9, 0.25, 0.25, 0.35)
const INVALID_COLOR := Color(1.0, 0.55, 0.1, 0.4)
const HOVER_COLOR := Color(1, 1, 1, 0.04)
## a cor de destaque do editor com esta transparência
const SELECT_ALPHA := 0.22
## a última opção da lista do enum: apaga a célula
const EMPTY_OPTION := "(vazio)"

var data := TsvData.new()
## o tipo de cada coluna (do "# @coluna(tipo):"), no último rebuild
var colTypes: Array[TsvData.ColumnType] = []
## o texto da lista de cada coluna enum (as opções separadas por vírgula)
var enumTexts := PackedStringArray()
## o painel das flags e a célula que ele está mudando
var flagsPopup: PopupPanel
var flagsBox: VBoxContainer
var flagsItem: TreeItem
var flagsCol := -1
var flagsUpdating := false
## valores repetidos da primeira coluna, no último paintAll
var dups: Dictionary[String, int] = {}
var hovered: TreeItem
var selectColor := Color(0.4, 0.6, 1.0, SELECT_ALPHA)
var paintQueued := false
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
	tree.multi_selected.connect(func(_i: TreeItem, _c: int, _s: bool) -> void: queuePaint())
	tree.gui_input.connect(onTreeInput)
	tree.mouse_exited.connect(setHovered.bind(null))
	tree.custom_popup_edited.connect(func(_arrow: bool) -> void: openFlags(tree.get_edited(), tree.get_edited_column()))
	add_child(tree)
	flagsPopup = PopupPanel.new()
	flagsBox = VBoxContainer.new()
	flagsPopup.add_child(flagsBox)
	flagsPopup.popup_hide.connect(func() -> void: flagsItem = null)
	add_child(flagsPopup)
	selectColor = get_theme_color("accent_color", "Editor")
	selectColor.a = SELECT_ALPHA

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
		if not dups.is_empty():
			parts.append("repetidos em '%s': %s" % [data.header[0], ", ".join(PackedStringArray(dups.keys()))])
	var invalid := invalidCells()
	if invalid > 0:
		parts.append("%d célula(s) fora do tipo da coluna (em laranja)" % invalid)
	var problems := data.typeProblems()
	for col in problems:
		parts.append("coluna '%s': %s" % [col, problems[col]])
	if data.movedComments > 0:
		parts.append("%d comentário(s) fora do topo: vão para o topo ao salvar" % data.movedComments)
	if data.longRows > 0:
		parts.append("%d linha(s) com colunas a mais que o cabeçalho" % data.longRows)
	if not warning.is_empty():
		parts.append(warning)
	statusLabel.text = "  ·  ".join(parts)

# --- tabela ---

func rebuild() -> void:
	if flagsPopup.visible:
		flagsPopup.hide()  # a linha dele vai deixar de existir
	tree.clear()
	hovered = null
	var n := data.columnCount()
	tree.columns = maxi(n, 1)
	var root := tree.create_item()
	colTypes.clear()
	enumTexts.resize(n)
	for c in n:
		var t := data.columnTypeInfo(data.header[c])
		colTypes.append(t)
		var texts := PackedStringArray()
		for k in t.options.size():
			texts.append(t.optionText(k))
		texts.append(EMPTY_OPTION)
		enumTexts[c] = ",".join(texts)
	for c in n:
		tree.set_column_title(c, titleOf(c))
		var doc := data.columnDoc(data.header[c])
		var tip := data.header[c] + (" (%s)" % colTypes[c].name if colTypes[c].name else "")
		tree.set_column_title_tooltip_text(c, tip + ("\n\n" + doc if doc else ""))
		tree.set_column_title_alignment(c, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_clip_content(c, true)
		tree.set_column_expand(c, c == n - 1)
		tree.set_column_custom_minimum_width(c, widthOf(c))
	for i in visibleRows():
		var item := tree.create_item(root)
		item.set_metadata(0, i)
		for c in n:
			setupCell(item, c)
	paintAll()
	updateLabels()

# o modo da célula pelo tipo da coluna (ver o começo do arquivo)
func setupCell(item: TreeItem, c: int) -> void:
	var i: int = item.get_metadata(0)
	var v := data.rows[i][c]
	var t := colTypes[c]
	if t.name == "enum" and not t.error(v):
		item.set_cell_mode(c, TreeItem.CELL_MODE_RANGE)
		item.set_text(c, enumTexts[c])
		item.set_range_config(c, 0, t.options.size(), 1)
		item.set_range(c, t.indexOf(v) if v else t.options.size())
	elif t.name == "flags" and not t.error(v):
		item.set_cell_mode(c, TreeItem.CELL_MODE_CUSTOM)
		item.set_text(c, v)
	else:
		item.set_cell_mode(c, TreeItem.CELL_MODE_STRING)
		item.set_text(c, v)
	item.set_editable(c, true)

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
	var t := colTypes[col]
	if t.name in ["enum", "flags"]:
		# a seta da lista ocupa espaço; no enum, a célula mostra o rótulo
		var arrow := tree.get_theme_icon("select_arrow").get_width()
		if t.name == "enum":
			for k in t.options.size():
				w = maxf(w, font.get_string_size(t.optionText(k), HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		w += arrow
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

# --- cores e dicas das células ---

# pinta todas as linhas (os repetidos da primeira coluna mudam com qualquer edição nela)
func paintAll() -> void:
	paintQueued = false
	if data.columnCount() == 0 or tree.get_root() == null:
		return
	dups = data.duplicates(0)
	for item in tree.get_root().get_children():
		paintItem(item)

# a seleção muda várias linhas de uma vez (e emite um sinal por célula)
func queuePaint() -> void:
	if not paintQueued:
		paintQueued = true
		paintAll.call_deferred()

# fundo e dica de cada célula, do mais importante para o menos: fora do tipo,
# repetido (só a primeira coluna), linha selecionada, linha sob o mouse. A
# dica só aparece quando diz algo além do que está na célula (o erro, o
# repetido, as flags em texto).
func paintItem(item: TreeItem) -> void:
	var selected := isRowSelected(item)
	var i: int = item.get_metadata(0)
	for c in data.columnCount():
		var v := data.rows[i][c]
		var t := colTypes[c]
		var err := t.error(v)
		var tip := ""
		var color := Color.TRANSPARENT
		if err:
			color = INVALID_COLOR
			tip = "'%s' %s (a coluna é %s)" % [v, err, t.name]
		elif c == 0 and dups.has(v):
			color = DUP_COLOR
			tip = "'%s' aparece %d vezes" % [v, dups[v]]
		elif selected:
			color = selectColor
		elif item == hovered:
			color = HOVER_COLOR
		if not err and t.name == "flags" and v:
			var labels := t.flagLabels(v.to_int())
			var flags := "\n".join(labels) if labels else "(nenhuma flag)"
			tip = flags if tip.is_empty() else tip + "\n\n" + flags
		if color.a > 0.0:
			item.set_custom_bg_color(c, color)
		else:
			item.clear_custom_bg_color(c)
		item.set_tooltip_text(c, tip)

func isRowSelected(item: TreeItem) -> bool:
	for c in data.columnCount():
		if item.is_selected(c):
			return true
	return false

func invalidCells() -> int:
	var count := 0
	for r in data.rows:
		for c in mini(r.size(), colTypes.size()):
			if colTypes[c].error(r[c]):
				count += 1
	return count

func onTreeInput(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		setHovered(tree.get_item_at_position(event.position))

func setHovered(item: TreeItem) -> void:
	if item == hovered:
		return
	var old := hovered
	hovered = item
	if old:
		paintItem(old)
	if item:
		paintItem(item)

func onItemEdited() -> void:
	var item := tree.get_edited()
	var col := tree.get_edited_column()
	match item.get_cell_mode(col):
		TreeItem.CELL_MODE_RANGE:  # a lista do enum (a última opção é o vazio)
			var t := colTypes[col]
			var k := int(item.get_range(col))
			setValue(item, col, t.options[k][0] if k < t.options.size() else "")
		TreeItem.CELL_MODE_CUSTOM:  # o clique nas flags: quem muda é o painel
			pass
		_:
			setValue(item, col, TsvData.clean(item.get_text(col)))

# grava o valor da célula e refaz o modo dela (ex.: um enum que passou a valer
# vira lista), a cor e a dica
func setValue(item: TreeItem, col: int, v: String) -> void:
	var i: int = item.get_metadata(0)
	if v == data.rows[i][col]:
		if item.get_cell_mode(col) == TreeItem.CELL_MODE_STRING and item.get_text(col) != v:
			item.set_text(col, v)
		return
	data.setCell(i, col, v)
	setupCell(item, col)
	if col == 0:
		paintAll()
	else:
		paintItem(item)
	setDirty(true)

# --- painel das flags ---

# uma caixa de marcar por flag e o número (a soma) embaixo, que também aceita
# bits sem nome; muda a célula na hora
func openFlags(item: TreeItem, col: int) -> void:
	if item == null or col < 0 or colTypes[col].name != "flags":
		return
	flagsItem = item
	flagsCol = col
	for child in flagsBox.get_children():
		flagsBox.remove_child(child)  # o queue_free só apaga no fim do quadro
		child.queue_free()
	var t := colTypes[col]
	var title := Label.new()
	title.text = data.header[col]
	title.add_theme_color_override("font_color", get_theme_color("accent_color", "Editor"))
	flagsBox.add_child(title)
	for o in t.options:
		var check := CheckBox.new()
		check.text = "%s  (%s)" % [o[1], o[0]]
		check.set_meta("bit", o[0].to_int())
		check.toggled.connect(func(_on: bool) -> void: onFlagToggled())
		flagsBox.add_child(check)
	flagsBox.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "Valor:"
	row.add_child(label)
	var spin := SpinBox.new()
	spin.name = "Valor"
	spin.max_value = 2147483647
	spin.size_flags_horizontal = SIZE_EXPAND_FILL
	spin.value_changed.connect(func(value: float) -> void: onFlagValue(int(value)))
	row.add_child(spin)
	flagsBox.add_child(row)
	showFlags(currentFlags())
	# abaixo da célula, como a lista do enum
	var rect := tree.get_custom_popup_rect()
	var pos := tree.get_screen_position() + (Vector2(rect.position) - tree.get_global_position())
	flagsPopup.reset_size()
	flagsPopup.popup(Rect2i(Vector2i(pos), Vector2i(maxi(rect.size.x, 0), 0)))

func currentFlags() -> int:
	var i: int = flagsItem.get_metadata(0)
	return data.rows[i][flagsCol].to_int()

# marca as caixas e o número sem disparar as mudanças
func showFlags(value: int) -> void:
	flagsUpdating = true
	for child in flagsBox.get_children():
		if child is CheckBox:
			var bit: int = child.get_meta("bit")
			child.button_pressed = value & bit == bit
	var spin: SpinBox = flagsBox.find_child("Valor", true, false)
	spin.value = value
	flagsUpdating = false

func onFlagToggled() -> void:
	if flagsUpdating or flagsItem == null:
		return
	# os bits sem nome que já estavam no valor continuam
	var value := currentFlags() & ~colTypes[flagsCol].mask()
	for child in flagsBox.get_children():
		if child is CheckBox and child.button_pressed:
			value |= child.get_meta("bit")
	showFlags(value)
	setValue(flagsItem, flagsCol, str(value))

func onFlagValue(value: int) -> void:
	if flagsUpdating or flagsItem == null:
		return
	showFlags(value)
	setValue(flagsItem, flagsCol, str(value))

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
