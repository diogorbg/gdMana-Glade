class_name GladeContent
extends RefCounted
## O que o core/ pede ao jogo: a parte dos dados que não vem do servidor (o
## nome que o jogador vê, o ícone, a descrição). O jogo troca as peças antes de
## abrir o cliente; as padrão só sabem o que o [Registry] sabe. Ver
## docs/cliente-tmwBr.md, "Genérico e TMW".
##   GladeContent.items = TmwItems.new()

static var items: GladeItems = GladeItems.new()
static var skills: GladeSkills = GladeSkills.new()


## A imagem do alvo de uma página ("item:<id>", "skill:<id>"): o ícone. É o
## imageOf do [Markdown] (null com outro alvo).
static func pageImage(target: String) -> Texture2D:
	if target.begins_with(DialogChannel.ITEM_IMAGE):
		return items.iconOf(int(target.trim_prefix(DialogChannel.ITEM_IMAGE)))
	if target.begins_with(DialogChannel.SKILL_IMAGE):
		return skills.iconOf(int(target.trim_prefix(DialogChannel.SKILL_IMAGE)))
	return null
