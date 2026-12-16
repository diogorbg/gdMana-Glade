class_name GladeSkills
extends RefCounted
## As skills como o jogador as vê, na parte que não vem do servidor. O jogo
## estende esta base e a põe no [member GladeContent.skills] (ex.: o TmwSkills,
## do skills.xml). Os textos saem traduzidos.


## O nome da skill (sem dados, o número).
func displayNameOf(id: int) -> String:
	return '#%d' % id


## O ícone da skill (null = sem ícone).
func iconOf(_id: int) -> Texture2D:
	return null
