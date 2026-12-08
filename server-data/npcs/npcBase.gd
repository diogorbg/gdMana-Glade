## Base dos scripts deste jogo (NPC_* e ITEM_*). O gdMana (ScriptRes) só
## conhece ids; aqui os enums do jogo ganham nome, e os scripts escrevem
## Item.croconut, Quest.x e Skill.x (também como tipo: func f(i: Item)).
@abstract class_name NpcBase extends ScriptRes

const Item = Enums.Item
const Quest = Enums.Quest
const Skill = Enums.Skill
const Effect = Enums.Effect
const Mask1 = Enums.Mask1

# func _dica() -> String: a previsão do Oráculo (NPC_Oraculo) sobre a quest deste
# NPC, para o jogador da cópia; '' = nada a prever (a quest acabou ou o jogador
# ainda não tem os pré-requisitos dela). Não tem versão padrão: o Oráculo só
# copia os NPCs que a têm.

# Os erros devem apontar a linha do NPC, não a destes repasses.
static func _static_init() -> void:
	ScriptRes.hideFromStack(NpcBase)

# Os atalhos do gdMana recebem int. Aqui eles ganham os tipos do jogo, para a
# Godot recusar uma quest no lugar de um item (os números se repetem entre os
# enums: Quest.generalNarrator e Item.crystallizedNectar valem 2) e avisar de
# número solto. Se o gdMana mudar uma assinatura, acompanhe aqui.

func hasQuest(quest: Quest) -> bool: return super(quest)
func getQuest(quest: Quest, def := 0) -> int: return super(quest, def)
func setQuest(quest: Quest, value: int) -> int: return super(quest, value)
func delQuest(quest: Quest) -> void: super(quest)
func getQuestBit(quest: Quest, bit: int) -> bool: return super(quest, bit)
func setQuestBit(quest: Quest, bit: int, on := true) -> int: return super(quest, bit, on)
func compareAndSetQuest(quest: Quest, expected: int, value: int) -> bool: return super(quest, expected, value)
func getQuestTime(quest: Quest) -> int: return super(quest)
func setQuestTime(quest: Quest, time := now()) -> int: return super(quest, time)
func getQuestText(quest: Quest) -> String: return super(quest)
func setQuestText(quest: Quest, text: String) -> String: return super(quest, text)
func questStateError(quest: Quest, context := '') -> void: super(quest, context)

func getSkillLv(skill: Skill) -> int: return super(skill)
func setSkill(skill: Skill, level: int) -> int: return super(skill, level)
func getSkillName(skill: Skill) -> String: return super(skill)
func mdSkill(skill: Skill) -> MarkdownText: return super(skill)

func countItem(item: Item) -> int: return super(item)
func hasItem(item: Item, amount := 1) -> bool: return super(item, amount)
func addItem(item: Item, amount := 1) -> bool: return super(item, amount)
func delItem(item: Item, amount := 1) -> bool: return super(item, amount)
func delItemAll(item: Item) -> int: return super(item)
# Dicionário montado numa variável precisa do tipo (var d: Dictionary[Item, int]),
# senão é erro na execução. Os literais ({Item.x: 1}) se convertem sozinhos.
func checkItems(take: Dictionary[Item, int], give: Dictionary[Item, int] = {}) -> bool: return super(take, give)
func changeItems(take: Dictionary[Item, int], give: Dictionary[Item, int] = {}) -> bool: return super(take, give)
func getItemName(item: Item) -> String: return super(item)
func mdItem(item: Item) -> MarkdownText: return super(item)
func mdItems(items: Dictionary[Item, int], showOwned := false) -> MarkdownText: return super(items, showOwned)
