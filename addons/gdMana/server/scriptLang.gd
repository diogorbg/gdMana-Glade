## Tradução dos scripts (NPCs e usos de item) pelo idioma de cada jogador:
## é o que está por trás do l(), do lg() e do requestLang() do ScriptRes.
## O tr() da Godot usa um idioma só por processo, e no servidor cada jogador
## tem o seu (PlayerServer.lang), como o Lang do Evol.
##
## As traduções são arquivos .po comuns (lidos pelo load() da Godot, com
## msgctxt), fora das traduções do projeto: o servidor não depende do
## TranslationServer, e o .po dos NPCs não precisa ir para o cliente.
## O jogo carrega os arquivos uma vez, como o Registry.setup():
##   ScriptLang.setup(['res://server-data/locale', 'res://locale'])
## Os textos saem dos scripts para o .pot com exportPot(): no editor, pelo
## menu Projeto > Ferramentas (plugin gdManaTools), ou pela linha de comando,
## com o exportPot.gd desta pasta.
@abstract class_name ScriptLang extends RefCounted

## Contextos (msgctxt) do lg(): no Evol, as chaves "texto#0" e "texto#1".
const FEMALE := 'female'
const MALE := 'male'

## Idioma em que os textos estão escritos nos scripts (o msgid): não precisa
## de .po. Um jogador neste idioma (ou com lang vazio) vê o texto como está.
static var sourceLang := 'en'
## O maior código de idioma que se procura. Ele vem do cliente, e cada um pedido
## fica no _resolved.
const LANG_MAX := 32

## Traduções carregadas, por idioma (o "Language" do cabeçalho do .po). Com
## mais de um arquivo no mesmo idioma, vale o primeiro que tem o texto.
static var _translations: Dictionary[String, Array] = {}
## Idioma pedido → idioma carregado mais parecido ('' = nenhum).
static var _resolved: Dictionary[String, String] = {}

## Esquece as traduções e carrega as de `paths` (pastas ou arquivos .po), na
## ordem: um texto que está em dois arquivos fica com a tradução do primeiro.
## Chamar de novo relê os arquivos (sem reiniciar o servidor).
static func setup(paths: PackedStringArray) -> void:
	clear()
	for path in paths: loadPath(path)

static func clear() -> void:
	_translations.clear()
	_resolved.clear()

## Carrega um .po, ou todos os .po de uma pasta (sem subpastas). Devolve
## quantos arquivos carregou.
static func loadPath(path: String) -> int:
	if path.get_extension() in ['po', 'mo']:
		return 1 if loadFile(path) else 0
	if not DirAccess.dir_exists_absolute(path):
		ManaLog.error("ScriptLang: a pasta '%s' não existe." % path)
		return 0
	var count := 0
	for file in DirAccess.get_files_at(path):
		if file.get_extension() in ['po', 'mo'] and loadFile(path.path_join(file)): count += 1
	return count

## Carrega um .po. Lê sempre do disco (sem o cache do ResourceLoader), para o
## setup() de novo pegar a versão nova do arquivo.
static func loadFile(path: String) -> bool:
	var t := ResourceLoader.load(path, '', ResourceLoader.CACHE_MODE_IGNORE) as Translation
	if not t:
		ManaLog.error("ScriptLang: não consegui ler '%s'." % path)
		return false
	if not t.locale:
		ManaLog.error("ScriptLang: '%s' não tem o idioma no cabeçalho (Language)." % path)
		return false
	addTranslation(t)
	return true

static func addTranslation(t: Translation) -> void:
	var lang := TranslationServer.standardize_locale(t.locale)
	if lang not in _translations: _translations[lang] = []
	_translations[lang].append(t)
	_resolved.clear()

## Idiomas disponíveis: o dos textos (sourceLang) e os carregados.
static func langs() -> PackedStringArray:
	var out := PackedStringArray([sourceLang])
	for lang in _translations:
		if lang not in out: out.append(lang)
	return out

## O idioma disponível mais parecido com `lang` ('' se nenhum serve). Um
## cliente em "pt_PT" recebe o "pt_BR", se só ele existe; "en_US" recebe o
## sourceLang. É o que o requestLang() devolve.
static func findLang(lang: String) -> String:
	if not lang or lang.length() > LANG_MAX: return ''
	if lang in _resolved: return _resolved[lang]
	var best := ''
	var bestScore := 0
	for candidate in langs():
		var score := TranslationServer.compare_locales(lang, candidate)
		if score > bestScore:
			best = candidate
			bestScore = score
	_resolved[lang] = best
	return best

## `text` traduzido para `lang` (o idioma mais parecido, ver findLang).
## Sem tradução com o `context`, tenta a sem contexto; sem nenhuma, devolve
## o texto como está.
static func translate(text: String, lang: String, context := '') -> String:
	if not text: return text
	var found := findLang(lang)
	if not found: return text
	var list: Array = _translations.get(found, [])
	for t: Translation in list:
		var msg := String(t.get_message(text, context))
		if msg: return msg
	if context:
		for t: Translation in list:
			var msg := String(t.get_message(text))
			if msg: return msg
	return text

## O formatNumber() do ScriptRes: com a separação de milhar do idioma em que se
## lê `lang` (sem tradução para ele, a do inglês).
static func formatNumber(value: int, lang: String) -> String:
	return NumberText.format(value, findLang(lang))

# --- Exportar o .pot ----------------------------------------------------------

## Funções cujos textos vão para o .pot. Os argumentos que são texto literal
## entram; no lg(), os dois textos, com os contextos FEMALE e MALE.
const _FUNCS := ['l', 'lg']

## Configurações do projeto (no project.godot) com o .pot e as pastas de onde
## saem os textos. São o que o menu Projeto > Ferramentas do gdManaTools e o
## exportPot.gd sem argumentos usam.
const SETTING_POT := 'gdmana/translation/server_pot'
const SETTING_SOURCES := 'gdmana/translation/server_pot_sources'

## exportPot() com o .pot e as pastas das configurações do projeto.
static func exportPotFromSettings() -> Error:
	var pot := str(ProjectSettings.get_setting(SETTING_POT, ''))
	var sources := PackedStringArray(ProjectSettings.get_setting(SETTING_SOURCES, PackedStringArray()))
	if not pot or sources.is_empty():
		ManaLog.error('ScriptLang: configure %s e %s no project.godot (Configurações do Projeto, com "Avançado" ligado).' % [SETTING_POT, SETTING_SOURCES])
		return ERR_UNCONFIGURED
	return exportPot(pot, sources)

## Gera o .pot com os textos de l() e lg() dos scripts em `sources` (pastas,
## com as subpastas, ou arquivos .gd). Os .po se atualizam a partir dele
## (Poedit: Traduzir > Atualizar a partir do arquivo POT; ou msgmerge).
## Chamada com algo que não é texto literal (l(variavel)) não entra, e sai
## um aviso com o arquivo e a linha. Devolve o erro de gravação (ou OK).
static func exportPot(potPath: String, sources: PackedStringArray) -> Error:
	var entries: Dictionary[String, Dictionary] = {}
	var files := PackedStringArray()
	for source in sources: _findScripts(source, files)
	for file in files: _extractFile(file, entries)

	var out := PackedStringArray([
		'# Textos dos scripts do servidor (l() e lg()), para traduzir por jogador.',
		'# Gerado por ScriptLang.exportPot(): não edite, gere de novo.',
		'#',
		'#, fuzzy',
		'msgid ""',
		'msgstr ""',
		'"Project-Id-Version: %s\\n"' % _escape(str(ProjectSettings.get_setting('application/config/name', ''))),
		'"MIME-Version: 1.0\\n"',
		'"Content-Type: text/plain; charset=UTF-8\\n"',
		'"Content-Transfer-Encoding: 8-bit\\n"',
	])
	for key in entries:
		var e := entries[key]
		out.append('')
		out.append('#: ' + ' '.join(PackedStringArray(e.refs)))
		if e.context: out.append('msgctxt "%s"' % _escape(e.context))
		out.append('msgid "%s"' % _escape(e.id))
		out.append('msgstr ""')

	var f := FileAccess.open(potPath, FileAccess.WRITE)
	if not f:
		ManaLog.error("ScriptLang: não consegui gravar '%s' (%s)." % [potPath, error_string(FileAccess.get_open_error())])
		return FileAccess.get_open_error()
	f.store_string('\n'.join(out) + '\n')
	print("ScriptLang: %d texto(s) de %d script(s) em '%s'." % [entries.size(), files.size(), potPath])
	return OK

static func _findScripts(path: String, files: PackedStringArray) -> void:
	if path.get_extension() == 'gd':
		if FileAccess.file_exists(path): files.append(path)
		else: ManaLog.error("ScriptLang: '%s' não existe." % path)
		return
	if not DirAccess.dir_exists_absolute(path):
		ManaLog.error("ScriptLang: a pasta '%s' não existe." % path)
		return
	for file in DirAccess.get_files_at(path):
		if file.get_extension() == 'gd': files.append(path.path_join(file))
	for dir in DirAccess.get_directories_at(path):
		if not dir.begins_with('.'): _findScripts(path.path_join(dir), files)

## Acha as chamadas l("...") e lg("...", "...") de um script. É um leitor
## simples da GDScript: pula comentários e textos (para não pegar "l(" dentro
## deles) e a definição (func l(...)).
static func _extractFile(path: String, entries: Dictionary[String, Dictionary]) -> void:
	var src := FileAccess.get_file_as_string(path)
	var ref := path.trim_prefix('res://')
	var s := _Scanner.new(src)
	var prevWord := ''
	while not s.atEnd():
		var c := s.peek()
		if c == '#':
			s.skipComment()
		elif _Scanner.startsString(src, s.pos):
			s.readString()
			prevWord = ''
		elif _Scanner.isIdentStart(c):
			var word := s.readIdent()
			if word in _FUNCS and prevWord != 'func':
				var line := s.line
				s.skipSpace()
				if s.peek() == '(':
					s.advance()
					_extractCall(word, s, '%s:%d' % [ref, line], '%s:%d' % [path, line], entries)
			prevWord = word
		else:
			s.advance()

## Os argumentos de uma chamada, logo depois do "(". `where` é a referência
## do .pot (sem o res://); `location`, o caminho completo para o aviso.
static func _extractCall(funcName: String, s: _Scanner, where: String, location: String, entries: Dictionary[String, Dictionary]) -> void:
	var texts := PackedStringArray()
	var maxArgs := 2 if funcName == 'lg' else 1
	while texts.size() < maxArgs:
		s.skipSpace()
		var text: Variant = s.readString() if _Scanner.startsString(s.src, s.pos) else null
		s.skipSpace()
		var next := s.peek()
		if text == null or next not in [',', ')']:
			if texts.is_empty():
				ManaLog.warning('ScriptLang: %s() sem texto literal não entra no .pot\n    em %s' % [funcName, location])
			break
		texts.append(text)
		if next == ')': break
		s.advance() # a vírgula
	if texts.is_empty(): return
	if funcName == 'l':
		_addEntry(entries, texts[0], '', where)
	else: # lg(feminino, masculino = feminino)
		_addEntry(entries, texts[0], FEMALE, where)
		_addEntry(entries, texts[1] if texts.size() > 1 else texts[0], MALE, where)

static func _addEntry(entries: Dictionary[String, Dictionary], id: String, context: String, where: String) -> void:
	if not id: return
	var key := context + '\u0004' + id
	if key not in entries: entries[key] = {'id': id, 'context': context, 'refs': []}
	var refs: Array = entries[key].refs
	if where not in refs: refs.append(where)

static func _escape(text: String) -> String:
	return text.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n').replace('\t', '\\t').replace('\r', '\\r')

## Leitor de caracteres para o exportPot: posição, linha e textos da GDScript.
class _Scanner:
	var src: String
	var pos := 0
	var line := 1

	func _init(source: String) -> void: src = source

	func atEnd() -> bool: return pos >= src.length()
	func peek(offset := 0) -> String: return src[pos + offset] if pos + offset < src.length() else ''

	func advance(count := 1) -> void:
		for i in count:
			if pos >= src.length(): return
			if src[pos] == '\n': line += 1
			pos += 1

	static func isIdentStart(c: String) -> bool:
		return c == '_' or (c >= 'a' and c <= 'z') or (c >= 'A' and c <= 'Z')

	static func isIdentChar(c: String) -> bool:
		return isIdentStart(c) or (c >= '0' and c <= '9')

	## Um texto começa em `at`: aspas, ou um prefixo (r, &, ^) e aspas.
	static func startsString(text: String, at: int) -> bool:
		if at >= text.length(): return false
		var c := text[at]
		if c == '"' or c == "'": return true
		if c in ['r', '&', '^'] and at + 1 < text.length() and text[at + 1] in ['"', "'"]:
			# "r" no fim de um nome (ex.: for"...") não é prefixo
			return at == 0 or not isIdentChar(text[at - 1])
		return false

	func readIdent() -> String:
		var start := pos
		while not atEnd() and isIdentChar(peek()): advance()
		return src.substr(start, pos - start)

	func skipComment() -> void:
		while not atEnd() and peek() != '\n': advance()

	## Espaços, quebras de linha, "\" de continuação e comentários.
	func skipSpace() -> void:
		while not atEnd():
			var c := peek()
			if c in [' ', '\t', '\n', '\r', '\\']: advance()
			elif c == '#': skipComment()
			else: return

	## Lê um texto da GDScript (já sabendo que começa aqui) e devolve o valor,
	## com os escapes resolvidos (o texto cru, r"...", fica como está).
	func readString() -> String:
		var raw := false
		if peek() in ['r', '&', '^']:
			raw = peek() == 'r'
			advance()
		var quote := peek()
		var triple := peek(1) == quote and peek(2) == quote
		advance(3 if triple else 1)
		var out := ''
		while not atEnd():
			var c := peek()
			if triple and c == quote and peek(1) == quote and peek(2) == quote:
				advance(3)
				return out
			if not triple and c == quote:
				advance()
				return out
			if not triple and c == '\n': return out # texto sem fim: o compilador reclama
			if c == '\\':
				if raw:
					# no texto cru, a barra fica, mas ainda protege a aspa
					out += c + peek(1)
					advance(2)
					continue
				out += _escapeValue()
				continue
			out += c
			advance()
		return out

	## O valor de um escape (\n, \t, \", \uXXXX...), a partir da barra.
	func _escapeValue() -> String:
		var e := peek(1)
		advance(2)
		match e:
			'n': return '\n'
			't': return '\t'
			'r': return '\r'
			'a': return '\a'
			'b': return '\b'
			'f': return '\f'
			'v': return '\v'
			'\n': return '' # continuação de linha dentro do texto
			'u', 'U':
				var size := 4 if e == 'u' else 6
				var hex := src.substr(pos, size)
				advance(size)
				return char(hex.hex_to_int())
			_: return e # \\, \", \' e o resto
