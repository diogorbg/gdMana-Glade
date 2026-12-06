## Registro do jogo. O gdMana não conhece os enums nem a tabela de itens do
## jogo: quests e itens são só ids (int). O jogo preenche isto uma vez, ao
## iniciar (ex.: no _init de um autoload), com Registry.setup().
@abstract class_name Registry extends RefCounted

## Enum de quests do jogo (nome → id). Um enum da GDScript é um Dictionary.
static var quests: Dictionary = {}
## Enum de itens do jogo (nome → id).
static var items: Dictionary = {}
## Dados de cada item (id → ItemRes).
static var itemData: Dictionary = {}
## Dados de cada classe de monstro (id → MobRes).
static var mobData: Dictionary = {}
## Enum de skills do jogo (nome → id). O gdMana só guarda o nível de cada uma:
## o sentido (classe, escola de magia, profissão) é do jogo.
static var skills: Dictionary = {}
## Nível máximo de cada skill (id → nível). A que não está aqui não tem limite.
static var skillMaxLevels: Dictionary = {}
## Enum de efeitos com duração do jogo (nome → id; os SC_* do eAthena). O
## gdMana só guarda o valor e o tempo de cada um.
static var effects: Dictionary = {}

static func setup(questEnum: Dictionary, itemEnum: Dictionary, itemTable: Dictionary) -> void:
	quests = questEnum
	items = itemEnum
	itemData = itemTable

static func setupMobs(mobTable: Dictionary) -> void:
	mobData = mobTable

static func setupSkills(skillEnum: Dictionary, maxLevels: Dictionary = {}) -> void:
	skills = skillEnum
	skillMaxLevels = maxLevels

static func setupEffects(effectEnum: Dictionary) -> void:
	effects = effectEnum

## Nível máximo da skill (0 = sem limite).
static func skillMaxLevel(skill: int) -> int:
	return skillMaxLevels.get(skill, 0)

## Dados da classe de monstro (null se não está na tabela).
static func getMob(mobClass: int) -> MobRes:
	return mobData.get(mobClass) as MobRes

## Nome da quest no enum do jogo ('' se não existe).
static func questName(quest: Variant) -> String:
	var k: Variant = quests.find_key(quest) if quest is int else null
	return String(k) if k != null else ''

## Nome do item no enum do jogo ('' se não existe).
static func itemName(item: Variant) -> String:
	var k: Variant = items.find_key(item) if item is int else null
	return String(k) if k != null else ''

## Nome da skill no enum do jogo ('' se não existe).
static func skillName(skill: Variant) -> String:
	var k: Variant = skills.find_key(skill) if skill is int else null
	return String(k) if k != null else ''

## Nome do efeito no enum do jogo ('' se não existe).
static func effectName(effect: Variant) -> String:
	var k: Variant = effects.find_key(effect) if effect is int else null
	return String(k) if k != null else ''

## Dados do item (null se não está na tabela).
static func getItem(item: int) -> ItemRes:
	return itemData.get(item) as ItemRes

## Dica para as mensagens de erro quando o jogo esqueceu o setup().
static func setupHint() -> String:
	return ' (Registry vazio: o jogo precisa chamar Registry.setup())' if items.is_empty() and quests.is_empty() else ''
