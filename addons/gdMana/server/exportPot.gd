extends SceneTree

## Gera o .pot dos scripts do servidor (ScriptLang.exportPot) pela linha de
## comando. O primeiro argumento é o .pot; os outros, as pastas (com as
## subpastas) ou os .gd de onde saem os textos de l() e lg():
##   godot --headless --path . --script res://addons/gdMana/server/exportPot.gd -- res://server/locale/server.pot res://server res://addons/gdMana/server
## Depois, atualize os .po a partir do .pot (Poedit ou msgmerge).

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error('uso: --script res://addons/gdMana/server/exportPot.gd -- <arquivo.pot> <pasta ou .gd>...')
		quit(1)
		return
	quit(0 if ScriptLang.exportPot(args[0], args.slice(1)) == OK else 1)
