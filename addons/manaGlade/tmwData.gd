@abstract class_name TmwData
extends RefCounted
## Onde ficam os dados do cliente (o client data do TMW: graphics/, maps/,
## items.xml...). A pasta vem da configuração [constant SETTING_ROOT] do
## project.godot: o Mana GlaDe não cita os dados de nenhum jogo.

const SETTING_ROOT := 'managlade/data/root'


## O caminho de um arquivo dos dados (ex.: path('items.xml')).
static func path(file: String) -> String:
	var root := str(ProjectSettings.get_setting(SETTING_ROOT, ''))
	if not root:
		push_error('TmwData: configure %s no project.godot (Configurações do Projeto, com "Avançado" ligado).' % SETTING_ROOT)
	return root.path_join(file)
