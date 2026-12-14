class_name TmwNumber
extends RefCounted
## Os números que o jogador lê, com a separação de milhar do idioma dele.

## Os idiomas que separam com ponto; os outros, com vírgula.
const DOT_LANGS: Array[String] = ['pt', 'es', 'de', 'it']


## '1.000.000' em português, '1,000,000' em inglês.
static func text(value: int) -> String:
	var separator := '.' if TranslationServer.get_locale().get_slice('_', 0) in DOT_LANGS else ','
	var out := str(value)
	var first := 1 if value < 0 else 0
	for i in range(out.length() - 3, first, -3):
		out = out.insert(i, separator)
	return out
