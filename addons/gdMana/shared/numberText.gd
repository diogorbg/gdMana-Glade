@abstract class_name NumberText extends RefCounted

## Os números que o jogador lê, com a separação de milhar. Nos scripts, o atalho
## é o formatNumber() do ScriptRes.

## Os idiomas que separam com ponto; os outros, com vírgula.
const DOT_LANGS: Array[String] = ['pt', 'es', 'de', 'it']

## '1.000.000' com [param lang] em português, '1,000,000' em inglês.
static func format(value: int, lang: String) -> String:
	var separator := '.' if lang.get_slice('_', 0) in DOT_LANGS else ','
	var out := str(value)
	var first := 1 if value < 0 else 0
	for i in range(out.length() - 3, first, -3):
		out = out.insert(i, separator)
	return out
