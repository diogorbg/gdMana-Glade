@tool
extends EditorPlugin

const nameMenuItem2 = 'Localization/Listar Itens'
const nameMenuItem = 'Localization/Gerar Chaves de Item'

func _enter_tree():
	add_tool_menu_item(nameMenuItem2, Callable(self, 'listItems'))
	add_tool_menu_item(nameMenuItem, Callable(self, 'gen_trItems'))	
	#TranslationServer.add_translation(load("res://locale/pt_BR.po"))
	#TranslationServer.set_locale(TranslationServer.get_tool_locale())

func _exit_tree():
	remove_tool_menu_item(nameMenuItem)
	remove_tool_menu_item(nameMenuItem2)
	#TranslationServer.remove_translation(load("res://locale/pt_BR.po"))

func listItems(): dbData.listItems()

func gen_trItems():
	var file_path = "res://db/gen_items.gd"
	var file: FileAccess
	file = FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		print("Erro ao abrir o arquivo '%s'" % file_path)
		return
	print("Gerando chaves de tradução de itens para '%s' ..." % file_path)
	file.store_line('# gerado automaticamente em: Projeto > Ferramentas > Localization/Gerar Chaves de Item')
	file.store_line('')
	file.store_line('func items():')
	for id in dbData.ItemData:
		var item = dbData.ItemData.get(id) as ItemRes
		if item == null:
			continue # Pula para o próximo item
		file.store_line('\ttr("%s")' % item.name)
		file.store_line('\ttr("%s")' % item.desc)
		file.store_line('')
	print('finalizado')
