@abstract class_name Enums

enum Quest {
	referalProg = 1,
	generalNarrator = 2,
	shipQuests_nard = 3,

	# TMW-BR (server-data/npcsTmwBr/). Os nomes vêm das variáveis do eAthena.
	tutVar = 4, # TUT_var: bit 0 = viu as regras, bit 1 = ganhou o chapéu do Fred
	mpQuest = 5, # MPQUEST: registrado como caçador (Igor)
	mobPt = 6, # Mobpt: pontos de monstro
	tvis = 7, # tvis: preço do próximo prêmio da Verônica, em pontos de monstro
	questMask1 = 8, # QUEST_MASK1: quests concluídas, um bit cada (Mask1)
	arcoFloresta = 9, # QUEST_arcoFloresta
	cordaPescador = 10, # QUEST_cordaPescador
	mobsCordaPescador = 11, # MOBS_cordaPescador
	praia = 12, # QUEST_praia (Cornélia e Pablo); a hora é o QUEST_praiaTime
	contaMobs = 13, # QUEST_contamobs
	tinta = 14, # QUEST_tinta (Selim)
	cacadorNecromantes = 15, # SeCacadorDeNecromantes
	gismoCapitulo = 16, # Gismo_capitulo
	espada = 17, # QUEST_ESPADA
	bauCamelia = 18, # QUEST_bauCamelia; a hora é o QUEST_bauCameliaTime
	oculos = 19, # QUEST_oculos (Rei dos Comerciantes)
	porto = 20, # porto (de onde o jogador embarcou no navio)
	# As contagens de monstros do 007 (o _mobs.txt, NPC_Mobs007).
	ursinho = 21, # QUEST_ursinho
	ursinhoAbelhas = 22, # QUEST_ursinhoAbelhas
	cogumelo = 23, # QUEST_cogumelo
	mobsCogumelo = 24, # MOBS_cogumelo
	trasgo = 25, # QUEST_trasgo
	mobsTrasgo = 26, # MOBS_trasgo
	pocaoQueimadura = 27, # QUEST_pocaoQueimadura
	mobsQueimaduraEscorpiao = 28, # MOBS_queimaduraEscorpiao
}

## Os efeitos com duração (o sc_start), com os números dos SC_* do eAthena do
## TMW-BR (src/map/skill.h). Só os que os scripts de lá usam. O que cada um faz
## ainda não existe: o gdMana só guarda o valor e o tempo.
enum Effect {
	blessing = 10, # SC_BLESSING
	increaseAgi = 12, # SC_INCREASEAGI
	slowPoison = 14, # SC_SLOWPOISON
	speedPotion0 = 37, # SC_SPEEDPOTION0 (Poção de Concentração, 568)
	poison = 132, # SC_POISON
	atkPot = 185, # SC_ATKPOT (Poção Energética, 567)
	matkPot = 186, # SC_MATKPOT
	brHide = 200, # SC_BR_HIDE: os monstros não veem o jogador
}

## Bits da quest questMask1 (os MASK1_* do const.txt do TMW-BR), pela posição:
## o MASK1_PRAIA1 = 1 é o bit 0. Use com getQuestBit/setQuestBit.
enum Mask1 {
	PRAIA1 = 0,
	PRAIA2 = 1,
	TRASGO = 2,
	SABETINTA = 3,
	SABETINTA2 = 4,
	COGUMELO = 5,
	MONGE = 6,
	DEMON = 7,
	ZUMBI = 8,
	ALAN = 9,
	WARP_SECRETO = 10,
	URSINHO = 11,
	CORDA_PESCADOR = 12,
	MADEIRA_RESIST = 13,
	ARCO_FLORESTA = 14,
	ESCUDO_MADEIRA = 15,
	PEDRA_AGUIA = 16,
	COLAR_AGUIA = 17,
	CAMELIA_BAU = 18,
	AGIRRAB = 19,
	MIRC = 20,
	SOPA_VERMES = 21,
	POCAO_QUEIMADURA = 22,
}

# Gerado pelo importador de server-data/db/items.tsv (coluna key): para criar um
# item, adicione uma linha na tabela.
const Item = preload("res://server-data/db/itemIds.gd").Item

# Gerado pelo importador de server-data/db/skills.tsv (coluna key), como o Item.
const Skill = preload("res://server-data/db/skillIds.gd").Skill
