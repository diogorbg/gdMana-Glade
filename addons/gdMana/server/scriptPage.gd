## Os textos do page(): um arquivo Markdown por página e por idioma, com o nome
## "<id>.<idioma>.md" (livroLilit.pt_BR.md). Sem o idioma no nome, vale o
## ScriptLang.sourceLang. O jogo diz as pastas uma vez, como no ScriptLang:
##   ScriptPage.setup(['res://server-data/pages'])
@abstract class_name ScriptPage extends RefCounted

## id → {idioma → arquivo}
static var _files: Dictionary[String, Dictionary] = {}

## Esquece as páginas e procura as de `folders` (sem subpastas). Com a mesma
## página em duas pastas, vale a primeira.
static func setup(folders: PackedStringArray) -> void:
	_files.clear()
	for folder in folders:
		if not DirAccess.dir_exists_absolute(folder):
			ManaLog.error("ScriptPage: a pasta '%s' não existe." % folder)
			continue
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() != 'md': continue
			var id := file.get_basename().get_basename()
			var lang := file.get_basename().get_extension()
			lang = TranslationServer.standardize_locale(lang) if lang else ScriptLang.sourceLang
			if id not in _files: _files[id] = {}
			if lang not in _files[id]: _files[id][lang] = folder.path_join(file)

static func has(id: String) -> bool: return id in _files

## O texto da página no idioma mais parecido com `lang`; sem nenhum parecido, no
## ScriptLang.sourceLang ou no primeiro que houver. '' se ela não existe. Lê do
## disco a cada vez: a mudança no arquivo aparece sem reiniciar o servidor.
static func read(id: String, lang: String) -> String:
	if id not in _files: return ''
	var langs := _files[id]
	var best: String = ScriptLang.sourceLang if ScriptLang.sourceLang in langs else langs.keys()[0]
	var bestScore := 0
	for candidate: String in langs:
		var score := TranslationServer.compare_locales(lang, candidate) if lang else 0
		if score > bestScore:
			best = candidate
			bestScore = score
	return FileAccess.get_file_as_string(langs[best])
