## Base dos scripts deste jogo (NPC_* e ITEM_*). O gdMana (ScriptRes) só
## conhece ids; aqui os enums do jogo ganham nome, e os scripts escrevem
## Item.croconut e Quest.x (também como tipo: func f(i: Item)).
@abstract class_name NpcBase extends ScriptRes

const Item = Enums.Item
const Quest = Enums.Quest
