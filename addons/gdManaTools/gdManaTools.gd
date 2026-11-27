@tool
extends EditorPlugin

# Ferramentas de editor do gdMana:
# - importador da tabela de itens (.tsv → ItemTableRes + enum) e extrator das
#   chaves de tradução dela para o POT da Godot;
# - Projeto > Ferramentas > "Gerar POT do servidor": o .pot das falas dos NPCs
#   (l() e lg()), que o gerador de POT da Godot não conhece (ScriptLang).

const MENU_SERVER_POT := 'Gerar POT do servidor'

var importer: EditorImportPlugin
var itemParser: EditorTranslationParserPlugin

func _enter_tree() -> void:
	importer = preload("importer.gd").new()
	add_import_plugin(importer)
	itemParser = preload("itemParser.gd").new()
	add_translation_parser_plugin(itemParser)
	add_tool_menu_item(MENU_SERVER_POT, _exportServerPot)
	_describeSettings()

func _exit_tree() -> void:
	remove_import_plugin(importer)
	importer = null
	remove_translation_parser_plugin(itemParser)
	itemParser = null
	remove_tool_menu_item(MENU_SERVER_POT)

## Gera o .pot com os caminhos das configurações do projeto. Os avisos
## (l() sem texto literal) saem no Output, com o arquivo e a linha.
func _exportServerPot() -> void:
	var toaster := EditorInterface.get_editor_toaster()
	var pot := str(ProjectSettings.get_setting(ScriptLang.SETTING_POT, ''))
	if ScriptLang.exportPotFromSettings() != OK:
		toaster.push_toast('POT do servidor não foi gerado: veja o Output.', EditorToaster.SEVERITY_ERROR)
		return
	EditorInterface.get_resource_filesystem().scan()
	toaster.push_toast("POT do servidor gerado em '%s'. Atualize os .po a partir dele." % pot)

## Dá o tipo das configurações do ScriptLang, para as Configurações do Projeto
## mostrarem o seletor de arquivo. Os valores ficam no project.godot: sem
## set_initial_value, porque o valor igual ao inicial não é gravado, e o
## exportPot.gd pela linha de comando (sem o plugin) não o veria.
func _describeSettings() -> void:
	if ProjectSettings.has_setting(ScriptLang.SETTING_POT):
		ProjectSettings.add_property_info({
			name = ScriptLang.SETTING_POT, type = TYPE_STRING,
			hint = PROPERTY_HINT_SAVE_FILE, hint_string = '*.pot',
		})
	if ProjectSettings.has_setting(ScriptLang.SETTING_SOURCES):
		ProjectSettings.add_property_info({
			name = ScriptLang.SETTING_SOURCES, type = TYPE_PACKED_STRING_ARRAY,
			hint = PROPERTY_HINT_TYPE_STRING, hint_string = '%d/%d:' % [TYPE_STRING, PROPERTY_HINT_DIR],
		})
