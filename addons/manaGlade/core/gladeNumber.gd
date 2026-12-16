class_name GladeNumber
extends RefCounted
## Os números que o jogador lê, com a separação de milhar do idioma dele.


## '1.000.000' em português, '1,000,000' em inglês.
static func text(value: int) -> String:
	return NumberText.format(value, TranslationServer.get_locale())
