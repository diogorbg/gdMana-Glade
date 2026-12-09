extends SceneTree

## Gera o .pot dos scripts do servidor (ScriptLang.exportPot) pela linha de
## comando. Sem argumentos, usa as configurações do projeto
## (ScriptLang.SETTING_POT e SETTING_SOURCES), as mesmas do menu
## Projeto > Ferramentas do gdManaTools:
##   godot --headless --path . --script res://addons/gdMana/server/exportPot.gd
## Ou o .pot e as pastas (com as subpastas) ou os .gd, nesta ordem:
##   godot --headless --path . --script res://addons/gdMana/server/exportPot.gd -- res://server-data/locale/server.pot res://server-data res://addons/gdMana/server
## Depois, atualize os .po a partir do .pot (Poedit ou msgmerge).

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var err: Error
	if args.is_empty(): err = ScriptLang.exportPotFromSettings()
	elif args.size() >= 2: err = ScriptLang.exportPot(args[0], args.slice(1))
	else:
		ManaLog.error('uso: --script res://addons/gdMana/server/exportPot.gd [-- <arquivo.pot> <pasta ou .gd>...]')
		err = ERR_INVALID_PARAMETER
	quit(0 if err == OK else 1)
