@tool
extends VBoxContainer

# Tela principal do tsvEditor: a tabela num Tree com colunas editáveis.
# Ordenar e filtrar só mudam a visão: o arquivo é gravado na ordem original.
# No modo de seleção múltipla, o Tree só pinta a célula clicada: o fundo da
# linha selecionada e o da linha sob o mouse são pintados aqui (paintItem).
# Pelo tipo da coluna (setupCell): enum e key são uma lista (CELL_MODE_RANGE
# com as opções no texto) ou, com mais de PICKER_MIN opções, uma célula que
# abre a lista com busca (CELL_MODE_CUSTOM → custom_popup_edited →
# openPicker); flags abre o painel de caixas de marcar (openFlags). Célula
# fora do tipo fica como texto, para dar para corrigir digitando.
#
# O botão direito num título abre a lista das colunas, para esconder e mostrar
# (o Tree não esconde coluna: ele só tem as visíveis). Por isso há dois
# índices: a coluna do arquivo (data, colTypes, sortCol...) e a do Tree
# (item.set_text...). "shown" leva de uma para a outra (treeCol volta).

const TsvData := preload("tsvData.gd")
const META := "tsv_editor"
const DUP_COLOR := Color(0.9, 0.25, 0.25, 0.35)
const INVALID_COLOR := Color(1.0, 0.55, 0.1, 0.4)
const HOVER_COLOR := Color(1, 1, 1, 0.04)
## a cor de destaque do editor com esta transparência
const SELECT_ALPHA := 0.22
## a última opção da lista do enum: apaga a célula
const EMPTY_OPTION := "(vazio)"
## a partir de quantas opções o enum vira a lista com busca
const PICKER_MIN := 20
## o id de "Mostrar todas" na lista das colunas (as colunas usam o índice delas)
const SHOW_ALL_ID := 100000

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
## a lista com busca do enum grande, e a célula que ela está mudando
var pickerPopup: PopupPanel
var pickerSearch: LineEdit
var pickerList: ItemList
var pickerItem: TreeItem
var pickerCol := -1
## os problemas nos tipos (data.typeProblems()), no último rebuild
var typeErrors: Dictionary[String, String] = {}
## as colunas escondidas, pelo nome (guardadas por arquivo nos metadados do projeto)
var hiddenCols: Dictionary[String, bool] = {}
## a coluna do arquivo de cada coluna do Tree, no último rebuild
var shown := PackedInt32Array()
var columnsMenu: PopupMenu
## a coluna do Tree sob o mouse (-1 = nenhuma) e o problema da célula dela,
## mostrado na barra de status (as células não têm dica, fora as flags)
var hoveredCol := -1
var cellMessage := ""
## as linhas repetidas nas chaves únicas (data.duplicates()), no último paintAll
var dups: Dictionary[int, Array] = {}
## as colunas que estão em alguma chave única, e os problemas do !unique, no último rebuild
var uniqueCols: Dictionary[int, bool] = {}
var uniqueErrors := PackedStringArray()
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
	# sem dica, o Tree mostraria o texto da célula (no enum, a lista de opções)
	tree.auto_tooltip = false
	tree.item_edited.connect(onItemEdited)
	tree.column_title_clicked.connect(onTitleClicked)
	tree.multi_selected.connect(func(_i: TreeItem, _c: int, _s: bool) -> void: queuePaint())
	tree.gui_input.connect(onTreeInput)
	tree.mouse_exited.connect(setHovered.bind(null))
	tree.mouse_exited.connect(setCellMessage.bind(""))
	tree.custom_popup_edited.connect(func(_arrow: bool) -> void: onCustomPopup(tree.get_edited(), shown[tree.get_edited_column()]))
	add_child(tree)
	flagsPopup = PopupPanel.new()
	flagsBox = VBoxContainer.new()
	flagsPopup.add_child(flagsBox)
	flagsPopup.popup_hide.connect(func() -> void: flagsItem = null)
	add_child(flagsPopup)
	makePicker()
	visibility_changed.connect(func() -> void: if is_visible_in_tree(): refreshTypes())
	columnsMenu = PopupMenu.new()
	columnsMenu.hide_on_checkable_item_selection = false  # dá para mudar várias de uma vez
	columnsMenu.id_pressed.connect(onColumnsMenu)
	add_child(columnsMenu)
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
		refreshTypes()

## refaz a tabela se as opções de alguma coluna mudaram (a fonte foi editada)
func refreshTypes() -> void:
	if path.is_empty() or colTypes.size() != data.columnCount():
		return
	for c in data.columnCount():
		var t := data.columnTypeInfo(data.header[c])
		if t.options != colTypes[c].options or t.sourceError != colTypes[c].sourceError:
			rebuild()
			return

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
	hiddenCols.clear()
	for column: String in EditorInterface.get_editor_settings().get_project_metadata(META, "hidden:" + p, []):
		hiddenCols[column] = true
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
	if cellMessage:
		parts.append(cellMessage)
	var visibleCount := tree.get_root().get_child_count() if tree.get_root() else 0
	parts.append("%d linha(s)" % data.rows.size())
	if visibleCount != data.rows.size():
		parts.append("%d visível(is)" % visibleCount)
	if shown.size() < data.columnCount():
		parts.append("%d coluna(s), %d escondida(s) (botão direito no título)" % [data.columnCount(), data.columnCount() - shown.size()])
	else:
		parts.append("%d coluna(s)" % data.columnCount())
	if data.columnCount() > 0:
		var groups := {}
		for i in dups:
			for d: Array in dups[i]:
				groups.get_or_add(keyNames(d[0]), {})[" / ".join(data.keyValues(i, d[0]))] = true
		for g: String in groups:
			parts.append("repetidos em '%s': %s" % [g, ", ".join(PackedStringArray(groups[g].keys()))])
	var invalid := invalidCells()
	if invalid > 0:
		parts.append("%d célula(s) fora do tipo da coluna (em laranja)" % invalid)
	for col in typeErrors:
		parts.append("coluna '%s': %s" % [col, typeErrors[col]])
	parts.append_array(uniqueErrors)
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
	if pickerPopup.visible:
		pickerPopup.hide()
	tree.clear()
	hovered = null
	cellMessage = ""
	var n := data.columnCount()
	shown = PackedInt32Array()
	for c in n:
		if not hiddenCols.has(data.header[c]):
			shown.append(c)
	if shown.is_empty() and n > 0:
		shown.append(0)  # sempre sobra uma
	tree.columns = maxi(shown.size(), 1)
	var root := tree.create_item()
	colTypes.clear()
	enumTexts.resize(n)
	typeErrors = data.typeProblems()
	uniqueErrors = data.uniqueProblems()
	uniqueCols.clear()
	for names in data.uniqueKeys():
		for name in names:
			if data.header.has(name):
				uniqueCols[data.header.find(name)] = true
	for c in n:
		var t := data.columnTypeInfo(data.header[c])
		colTypes.append(t)
		enumTexts[c] = ""
		if t.isList() and t.options.size() <= PICKER_MIN:
			var texts := PackedStringArray()
			for k in t.options.size():
				texts.append(t.optionText(k))
			texts.append(EMPTY_OPTION)
			enumTexts[c] = ",".join(texts)
	for k in shown.size():
		var c := shown[k]
		tree.set_column_title(k, titleOf(c))
		var doc := data.columnDoc(data.header[c])
		var tip := data.header[c] + (" (%s)" % colTypes[c].name if colTypes[c].name else "")
		tip += "\n\n" + doc if doc else ""
		tree.set_column_title_tooltip_text(k, tip + "\n\n(botão direito: mostrar ou esconder colunas)")
		tree.set_column_title_alignment(k, HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_clip_content(k, true)
		tree.set_column_expand(k, k == shown.size() - 1)
		tree.set_column_custom_minimum_width(k, widthOf(c))
	for i in visibleRows():
		var item := tree.create_item(root)
		item.set_metadata(0, i)
		for c in shown:
			setupCell(item, c)
	paintAll()
	updateLabels()

## a coluna do Tree que mostra a coluna [param c] do arquivo (-1 = escondida)
func treeCol(c: int) -> int:
	return shown.find(c)

# o modo da célula pelo tipo da coluna (ver o começo do arquivo); c é a
# coluna do arquivo
func setupCell(item: TreeItem, c: int) -> void:
	var k := treeCol(c)
	if k < 0:
		return
	var i: int = item.get_metadata(0)
	var v := data.rows[i][c]
	var t := colTypes[c]
	if t.isList() and t.options and not t.error(v) and enumTexts[c]:
		item.set_cell_mode(k, TreeItem.CELL_MODE_RANGE)
		item.set_text(k, enumTexts[c])
		item.set_range_config(k, 0, t.options.size(), 1)
		item.set_range(k, t.indexOf(v) if v else t.options.size())
	elif t.isList() and t.options and not t.error(v):
		item.set_cell_mode(k, TreeItem.CELL_MODE_CUSTOM)
		item.set_text(k, t.labelOf(v))
	elif t.name == "flags" and not t.error(v):
		item.set_cell_mode(k, TreeItem.CELL_MODE_CUSTOM)
		item.set_text(k, v)
	else:
		item.set_cell_mode(k, TreeItem.CELL_MODE_STRING)
		item.set_text(k, v)
	item.set_editable(k, true)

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
	if t.isList() or t.name == "flags":
		# a seta da lista ocupa espaço; no enum, a célula mostra o rótulo
		var arrow := tree.get_theme_icon("select_arrow").get_width()
		if t.isList():
			for k in t.options.size():
				w = maxf(w, font.get_string_size(t.optionText(k), HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
		w += arrow
	var scale := EditorInterface.get_editor_scale()
	return clampi(int(w + 20 * scale), int(40 * scale), int(320 * scale))

func visibleRows() -> Array[int]:
	var out: Array[int] = []
	var f := filter.text.strip_edges().to_lower()
	for i in data.rows.size():
		if f.is_empty() or rowText(i).contains(f):
			out.append(i)
	if sortCol >= 0:
		var numeric := data.isNumeric(sortCol)
		out.sort_custom(func(a: int, b: int) -> bool: return rowLess(a, b, numeric))
	return out

# o texto em que o filtro procura: as células e os rótulos das listas
func rowText(i: int) -> String:
	var texts := PackedStringArray(data.rows[i])
	for c in mini(colTypes.size(), texts.size()):
		if colTypes[c].isList() and texts[c]:
			texts.append(colTypes[c].labelOf(texts[c]))
	return "\t".join(texts).to_lower()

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

# pinta todas as linhas (os repetidos mudam com qualquer edição numa coluna de chave)
func paintAll() -> void:
	paintQueued = false
	if data.columnCount() == 0 or tree.get_root() == null:
		return
	dups = data.duplicates()
	for item in tree.get_root().get_children():
		paintItem(item)

# a seleção muda várias linhas de uma vez (e emite um sinal por célula)
func queuePaint() -> void:
	if not paintQueued:
		paintQueued = true
		paintAll.call_deferred()

# fundo de cada célula, do mais importante para o menos: fora do tipo,
# repetido (só as colunas da chave), linha selecionada, linha sob o mouse. Só
# têm dica as células com problema (o erro, o repetido), as de flags (os
# nomes dos bits ligados) e as listas cujo rótulo não é o valor (o valor).
func paintItem(item: TreeItem) -> void:
	var selected := isRowSelected(item)
	var i: int = item.get_metadata(0)
	for k in shown.size():
		var c := shown[k]
		var v := data.rows[i][c]
		var t := colTypes[c]
		var err := t.error(v)
		var dup := dupText(i, c)
		var tip := ""
		var color := Color.TRANSPARENT
		if err:
			color = INVALID_COLOR
			tip = "'%s' %s (a coluna é %s)" % [v, err, t.name]
		elif dup:
			color = DUP_COLOR
			tip = dup
		elif selected:
			color = selectColor
		elif item == hovered:
			color = HOVER_COLOR
		if not err and t.name == "flags" and v:
			var labels := t.flagLabels(v.to_int())
			var flags := "\n".join(labels) if labels else "(nenhuma flag)"
			tip = flags if tip.is_empty() else tip + "\n\n" + flags
		elif not err and t.isList() and v and t.labelOf(v) != v:
			tip = v if tip.is_empty() else tip + "\n\n" + v
		if color.a > 0.0:
			item.set_custom_bg_color(k, color)
		else:
			item.clear_custom_bg_color(k)
		item.set_tooltip_text(k, tip)

func isRowSelected(item: TreeItem) -> bool:
	for k in shown.size():
		if item.is_selected(k):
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
		hoveredCol = tree.get_column_at_position(event.position)
		setHovered(tree.get_item_at_position(event.position))
		updateCellMessage()

# o problema da célula sob o mouse: fora do tipo ou repetida
func updateCellMessage() -> void:
	if hovered == null or hoveredCol < 0 or hoveredCol >= shown.size():
		setCellMessage("")
		return
	var c := shown[hoveredCol]
	var i: int = hovered.get_metadata(0)
	var v := data.rows[i][c]
	var err := colTypes[c].error(v)
	var dup := dupText(i, c)
	if err:
		setCellMessage("%s: '%s' %s (a coluna é %s)" % [data.header[c], v, err, colTypes[c].name])
	elif dup:
		setCellMessage("%s: %s" % [data.header[c], dup])
	else:
		setCellMessage("")

# a célula (linha i, coluna c do arquivo) repetida numa chave única ('' = não)
func dupText(i: int, c: int) -> String:
	for d: Array in dups.get(i, []):
		var cols: PackedInt32Array = d[0]
		if cols.has(c):
			var text := "'%s' aparece %d vezes" % [" / ".join(data.keyValues(i, cols)), d[1]]
			return text if cols.size() == 1 else text + " (%s)" % keyNames(cols)
	return ""

func keyNames(cols: PackedInt32Array) -> String:
	var names := PackedStringArray()
	for c in cols:
		names.append(data.header[c])
	return " + ".join(names)

func setCellMessage(message: String) -> void:
	if message == cellMessage:
		return
	cellMessage = message
	updateLabels()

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
	var k := tree.get_edited_column()
	var col := shown[k]
	match item.get_cell_mode(k):
		TreeItem.CELL_MODE_RANGE:  # a lista do enum (a última opção é o vazio)
			var t := colTypes[col]
			var option := int(item.get_range(k))
			setValue(item, col, t.options[option][0] if option < t.options.size() else "")
		TreeItem.CELL_MODE_CUSTOM:  # o clique nas flags ou na lista grande: quem muda é o painel
			pass
		_:
			setValue(item, col, TsvData.clean(item.get_text(k)))

# grava o valor da célula (col é a coluna do arquivo) e refaz o modo dela
# (ex.: um enum que passou a valer vira lista), a cor e a dica
func setValue(item: TreeItem, col: int, v: String) -> void:
	var i: int = item.get_metadata(0)
	var k := treeCol(col)
	if v == data.rows[i][col]:
		if k >= 0 and item.get_cell_mode(k) == TreeItem.CELL_MODE_STRING and item.get_text(k) != v:
			item.set_text(k, v)
		return
	data.setCell(i, col, v)
	setupCell(item, col)
	if uniqueCols.has(col):
		paintAll()
	else:
		paintItem(item)
	updateCellMessage()  # a célula sob o mouse pode ter sido corrigida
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
	popupBelowCell(flagsPopup)

# abaixo da célula, como a lista do enum
func popupBelowCell(popup: PopupPanel, minSize := Vector2i.ZERO) -> void:
	var rect := tree.get_custom_popup_rect()
	var pos := tree.get_screen_position() + (Vector2(rect.position) - tree.get_global_position())
	popup.reset_size()
	popup.popup(Rect2i(Vector2i(pos), Vector2i(maxi(rect.size.x, minSize.x), minSize.y)))

func onCustomPopup(item: TreeItem, col: int) -> void:
	if colTypes[col].isList():
		openPicker(item, col)
	else:
		openFlags(item, col)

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

# --- lista com busca (enum e key grandes) ---

# o campo de busca filtra as opções (pelo rótulo, pelo valor e pelo id ou key
# da tabela); as setas andam na lista, Enter escolhe a marcada (ou a primeira),
# o clique escolhe na hora. "(vazio)" fica no fim, sem busca.
func makePicker() -> void:
	pickerPopup = PopupPanel.new()
	var box := VBoxContainer.new()
	pickerPopup.add_child(box)
	pickerSearch = LineEdit.new()
	pickerSearch.placeholder_text = "Buscar..."
	pickerSearch.clear_button_enabled = true
	pickerSearch.right_icon = get_theme_icon("Search", "EditorIcons")
	pickerSearch.text_changed.connect(func(_t: String) -> void: fillPicker())
	pickerSearch.text_submitted.connect(func(_t: String) -> void: choosePicked())
	pickerSearch.gui_input.connect(onPickerKey)
	box.add_child(pickerSearch)
	pickerList = ItemList.new()
	pickerList.size_flags_vertical = SIZE_EXPAND_FILL
	pickerList.item_clicked.connect(func(index: int, _p: Vector2, button: int) -> void:
		if button == MOUSE_BUTTON_LEFT:
			pickerList.select(index)
			choosePicked())
	box.add_child(pickerList)
	pickerPopup.popup_hide.connect(func() -> void: pickerItem = null)
	add_child(pickerPopup)

func openPicker(item: TreeItem, col: int) -> void:
	if item == null or col < 0:
		return
	pickerItem = item
	pickerCol = col
	pickerSearch.text = ""
	fillPicker()
	var scale := EditorInterface.get_editor_scale()
	popupBelowCell(pickerPopup, Vector2i(int(320 * scale), int(360 * scale)))
	pickerSearch.grab_focus()

# as opções que a busca acha, com a atual marcada; o índice da opção (-1 =
# vazio) fica no metadado
func fillPicker() -> void:
	pickerList.clear()
	if pickerItem == null:
		return
	var t := colTypes[pickerCol]
	var f := pickerSearch.text.strip_edges().to_lower()
	var current: String = data.rows[pickerItem.get_metadata(0)][pickerCol]
	for i in t.options.size():
		if f and not t.searchText(i).contains(f):
			continue
		var o := t.options[i]
		var idx := pickerList.add_item(o[1] if o[1] == o[0] else "%s  (%s)" % [o[1], o[0]])
		pickerList.set_item_metadata(idx, i)
		if o[0] == current:
			pickerList.select(idx)
	if f.is_empty():
		var idx := pickerList.add_item(EMPTY_OPTION)
		pickerList.set_item_metadata(idx, -1)
		if current.is_empty():
			pickerList.select(idx)
	if pickerList.is_anything_selected():
		pickerList.ensure_current_is_visible.call_deferred()

func onPickerKey(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or pickerList.item_count == 0:
		return
	var step := 0
	match key.keycode:
		KEY_DOWN: step = 1
		KEY_UP: step = -1
		KEY_PAGEDOWN: step = 10
		KEY_PAGEUP: step = -10
	if step == 0:
		return
	var sel := pickerList.get_selected_items()
	var i := clampi((sel[0] + step) if sel else 0, 0, pickerList.item_count - 1)
	pickerList.select(i)
	pickerList.ensure_current_is_visible()
	pickerSearch.accept_event()

func choosePicked() -> void:
	if pickerItem == null or pickerList.item_count == 0:
		return
	var sel := pickerList.get_selected_items()
	var option: int = pickerList.get_item_metadata(sel[0] if sel else 0)
	var item := pickerItem
	pickerPopup.hide()
	setValue(item, pickerCol, colTypes[pickerCol].options[option][0] if option >= 0 else "")

# esquerdo: ▲ → ▼ → ordem do arquivo. Direito: a lista das colunas.
func onTitleClicked(k: int, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		showColumnsMenu()
		return
	if button != MOUSE_BUTTON_LEFT:
		return
	var col := shown[k]
	if col != sortCol:
		sortCol = col
		sortAsc = true
	elif sortAsc:
		sortAsc = false
	else:
		sortCol = -1
	rebuild()

# --- colunas visíveis ---

# no mouse: "Mostrar todas" e uma caixa por coluna (a descrição dela na dica)
func showColumnsMenu() -> void:
	if data.columnCount() == 0:
		return
	fillColumnsMenu()
	columnsMenu.reset_size()
	columnsMenu.popup(Rect2i(Vector2i(tree.get_screen_position() + tree.get_local_mouse_position()), Vector2i.ZERO))

func fillColumnsMenu() -> void:
	columnsMenu.clear()
	columnsMenu.add_item("Mostrar todas", SHOW_ALL_ID)
	columnsMenu.set_item_disabled(0, shown.size() == data.columnCount())
	columnsMenu.add_separator()
	for c in data.columnCount():
		var title := data.header[c] if data.header[c] else "(coluna %d)" % (c + 1)
		columnsMenu.add_check_item(title, c)
		var idx := columnsMenu.get_item_count() - 1
		columnsMenu.set_item_checked(idx, treeCol(c) >= 0)
		# a última visível não sai
		columnsMenu.set_item_disabled(idx, shown.size() == 1 and treeCol(c) >= 0)
		var doc := data.columnDoc(data.header[c])
		if doc:
			columnsMenu.set_item_tooltip(idx, doc)

func onColumnsMenu(id: int) -> void:
	if id == SHOW_ALL_ID:
		hiddenCols.clear()
	elif id >= 0 and id < data.columnCount():
		var column := data.header[id]
		if hiddenCols.has(column):
			hiddenCols.erase(column)
		else:
			hiddenCols[column] = true
		if sortCol == id and hiddenCols.has(column):
			sortCol = -1  # ordenar por uma coluna que não aparece confunde
	EditorInterface.get_editor_settings().set_project_metadata(META, "hidden:" + path, hiddenCols.keys())
	rebuild()
	fillColumnsMenu()  # o menu continua aberto: atualiza as caixas

func selectedRows() -> Array[int]:
	var out: Array[int] = []
	var item := tree.get_next_selected(null)
	while item:
		out.append(item.get_metadata(0))
		item = tree.get_next_selected(item)
	return out

# seleciona a linha do arquivo e, se pedir, começa a editar a célula (col é
# a coluna do arquivo; escondida, vai a primeira visível)
func focusRow(row: int, col := -1) -> void:
	for item in tree.get_root().get_children():
		if item.get_metadata(0) == row:
			tree.set_selected(item, maxi(treeCol(col), 0) if col >= 0 else 0)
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
