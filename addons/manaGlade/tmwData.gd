@abstract class_name TmwData
extends RefCounted
## Onde ficam os dados do cliente (o client data do TMW: graphics/, maps/,
## items.xml...) e como abri-los. A pasta pode ser do projeto (res://) ou
## qualquer outra do disco (user://, caminho absoluto), como a dos dados
## baixados de um servidor.
##
## O que vem de fora do projeto é só dado: imagem e XML. Nada dali passa pelo
## load() da Godot, que abriria cenas e recursos com scripts dentro.

const SETTING_ROOT := 'managlade/data/root'

## A pasta dos dados; começa com a da configuração [constant SETTING_ROOT].
## Troque antes de carregar qualquer coisa: o que já foi lido fica guardado.
static var root := str(ProjectSettings.get_setting(SETTING_ROOT, '')):
	set(value):
		root = value.replace('\\', '/')

## caminho → imagem de fora do projeto (as de res:// a Godot já guarda)
static var _textures: Dictionary[String, Texture2D] = {}


## O caminho de um arquivo dos dados (ex.: path('items.xml')).
static func path(file: String) -> String:
	if not root:
		push_error('TmwData: configure %s no project.godot (Configurações do Projeto, com "Avançado" ligado).' % SETTING_ROOT)
	return root.path_join(file)


## A imagem do caminho completo [param file] (null se não existe ou não abre).
static func texture(file: String) -> Texture2D:
	if _isInProject(file):
		return load(file) as Texture2D if ResourceLoader.exists(file) else null
	if not _textures.has(file):
		var image := Image.load_from_file(file) if FileAccess.file_exists(file) else null
		_textures[file] = ImageTexture.create_from_image(image) if image else null
	return _textures[file]


## Se há uma cena montada pelo bakeTmx.gd em [param file]. Fora do projeto,
## nunca: uma cena pode trazer código.
static func hasScene(file: String) -> bool:
	return _isInProject(file) and ResourceLoader.exists(file)


static func _isInProject(file: String) -> bool:
	return file.begins_with('res://')
