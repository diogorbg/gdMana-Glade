class_name StatusMonstro extends RefCounted
## O estado de combate de um monstro no servidor (o mob_data do eAthena do
## TMW-BR), enquanto o gdMana não tem monstros: os atributos da classe dele no
## mob_db (o server/npcsTmwBr/mobs.tsv), com as mutações sorteadas ao nascer
## (o mob_init), e a vida. Os números que o combate usa (hit, flee, def2,
## adelay...) são os battle_get_* de lá, só o caminho que o TMW-BR percorre
## (sem estados nem habilidades).
##
## Os nomes são os do PlayerServer (strength, hit, flee...), para as contas do
## combate ficarem iguais para os dois lados.
##   var status := StatusMonstro.new(dadosDaClasse)   # ver lerClasse()

## Os atributos que a mutação muda (o enum mob_stat do eAthena), na ordem de lá.
enum Atributo { LV, MAX_HP, STR, AGI, VIT, INT, DEX, LUK, ATK1, ATK2, ADELAY, DEF, MDEF, SPEED }

## As colunas do mob_db que o combate usa (todas números).
const COLUNAS: Array[String] = ['id', 'level', 'hp', 'exp', 'jobExp', 'range1', 'atk1', 'atk2',
	'def', 'mdef', 'str', 'agi', 'vit', 'int', 'dex', 'luk', 'element', 'mode', 'speed', 'adelay',
	'amotion', 'dmotion', 'mutationCount', 'mutationStrength',
	'drop1Id', 'drop1Per', 'drop2Id', 'drop2Per', 'drop3Id', 'drop3Per', 'drop4Id', 'drop4Per',
	'drop5Id', 'drop5Per', 'drop6Id', 'drop6Per', 'drop7Id', 'drop7Per', 'drop8Id', 'drop8Per']
## Os limites da chance de drop, em centésimos de % (o item_drop_*_min/max do
## battle_athena.conf do TMW-BR: os mesmos para todos os tipos de item).
const DROP_MIN := 1
const DROP_MAX := 10000
## A coluna de cada Atributo, na mesma ordem.
const COLUNA_DO_ATRIBUTO: Array[String] = ['level', 'hp', 'str', 'agi', 'vit', 'int', 'dex', 'luk',
	'atk1', 'atk2', 'adelay', 'def', 'mdef', 'speed']

## As tabelas da mutação do mob.c, por Atributo:
## quanto vale, em exp, cada 1/256 de mudança (em 1/1024 de exp: o mutation_value);
const MUTACAO_VALOR: Array[int] = [2, 3, 1, 2, 1, 0, 2, 2, 1, 1, 2, 2, 2, 2]
## o tamanho de cada passo da mutação, em 1/256 (o mutation_scale);
const MUTACAO_ESCALA: Array[int] = [16, 256, 32, 48, 48, 48, 48, 64, 48, 48, 80, 48, 48, 80]
## e o valor "médio" do atributo, que limita o bônus de exp (-1 = nenhum; o mutation_base).
const MUTACAO_BASE: Array[int] = [30, -1, 20, 20, 20, 20, 20, 20, -1, -1, -1, -1, 20, -1]
## O bônus de exp sem mutação (MOB_XP_BONUS_BASE): 1024 = 100%.
const XP_BONUS_BASE := 1024
## Do battle_athena.conf do TMW-BR: o monster_max_aspd (199 lá, que o servidor
## guarda como 2000 - 199 × 10 = 10 ms). O adelay não fica abaixo do dobro dele.
const MIN_ASPD := 10

## A classe (o id no mob_db).
var classe: int
## Os atributos depois da mutação (o md->stats), por Atributo.
var stats := PackedInt32Array()
## O bônus de exp das mutações (o MOB_XP_BONUS), em 1/1024: o monstro mais
## forte dá mais exp.
var xpBonus := XP_BONUS_BASE
## A vida agora. Nasce cheia.
var hp := 0

## Os atributos, pelo nome (os mesmos do PlayerServer).
var level: int: get = _lv
var maxHp: int: get = _maxHp
var strength: int: get = _str
var agility: int: get = _agi
var vitality: int: get = _vit
var intelligence: int: get = _int
var dexterity: int: get = _dex
var luck: int: get = _luk
## O ataque, de atk1 a atk2 (o mob_db; a mutação deixa o atk1 sempre ≤ atk2).
var atk1: int: get = _atk1
var atk2: int: get = _atk2
## A defesa (o def do mob_db) e a defesa mágica (o mdef).
var def: int: get = _def
var mdef: int: get = _mdef
## Milissegundos por tile (o speed, que a mutação também muda).
var speed: int: get = _speed

# Os que não mudam com a mutação (vêm direto do mob_db):
## Alcance do ataque, em tiles (o range1).
var attackRange := 1
## O tempo do golpe (amotion) e o tempo que o golpe recebido segura o monstro
## (dmotion), em ms.
var amotion := 0
var dmotion := 0
## Os bits de comportamento (o mode: 1 = anda, 4 = agressivo, 0x40 = planta,
## que só leva 1 de dano...).
var mode := 0
## O elemento (o element do mob_db: o tipo é o resto da divisão por 10, e o
## nível, o valor / 20). Ver Batalha.attrFix().
var element := 0
## Os drops: [[id do item, chance em centésimos de %], ...] (já com os limites).
var drops: Array = []
## Quanto de dano cada jogador causou (o dmglog): é o que divide a exp. O dano
## que passa da vida não conta.
var danos: Dictionary[PlayerServer, int] = {}
## A exp que ele dá (o exp do mob_db, ou a calculada por gerarExp() se lá é 0)
## e a de profissão, antes do xpBonus.
var baseExp := 0
var jobExp := 0

# Os battle_get_* do eAthena, calculados ao nascer (só a vida muda depois):
## Acerto (destreza + nível) e esquiva (agilidade + nível).
var hit := 1
var flee := 1
## Esquiva perfeita (sorte + 1) e chance de crítico (sorte × 3 + 1), em décimos de %.
var flee2 := 1
var critical := 1
## Ataque da força (força + (força / 10)²).
var baseAtk := 1
## Defesa da vitalidade (o def2) e a defesa mágica dos atributos (o mdef2).
var def2 := 1
var mdef2 := 0
## O tempo entre dois golpes, em ms (o adelay, mutado).
var adelay := 0

# O estado da IA (os campos do mob_data que o mob_ai_sub_hard usa), em
# segundos do servidorMonstros._agora(). Ver servidorMonstros._pensar.
## O jogador que ele persegue e ataca (o target_id; null = nenhum).
var alvo: PlayerServer
## Quem bateu nele e ainda não foi visto pela IA (o attacked_id): vira o alvo
## no próximo pensamento.
var atacadoPor: PlayerServer
## O alvo veio do revide (o attack_type): o primeiro golpe espera o amotion.
var revide := false
## Até que distância (em tiles) ele persegue o alvo (o min_chase).
var perseguir := 13
## Atacando (o MS_ATTACK): o próximo golpe é em proximoGolpe.
var atacando := false
var proximoGolpe := 0.0
## Quando pode golpear de novo (o attackabletime) e andar de novo, depois de
## apanhar (o canmove_tick, pelo dmotion).
var podeGolpearEm := 0.0
var podeAndarEm := 0.0
## O próximo pensamento (a IA pensa a cada 100 ms, o MIN_MOBTHINKTIME).
var pensarEm := 0.0
## O resultado do último golpe dele (o target_lv), para a penalidade de quem
## apanha de muitos (Batalha.CONTA_ESQUIVA). -1 = ainda não golpeou.
var ultimoGolpe := -1


# as contas são as do C, com divisão de inteiros
@warning_ignore_start("integer_division")

## Nasce um monstro da classe [param dados] (um Dictionary do lerClasse()):
## o mob_init do eAthena, com as mutações sorteadas, e a vida cheia.
func _init(dados: Dictionary) -> void:
	classe = dados['id']
	stats.resize(Atributo.size())
	for a in Atributo.size():
		# o md->stats do original é unsigned short: o que passa de 65535 dá a
		# volta (a vida de 100000 dos reinos vira 34464), como lá
		stats[a] = dados[COLUNA_DO_ATRIBUTO[a]] & 0xFFFF
	attackRange = dados['range1']
	amotion = maxi(dados['amotion'], MIN_ASPD)
	dmotion = dados['dmotion']
	mode = dados['mode']
	element = dados['element']
	drops = dados['drops']
	baseExp = dados['exp']
	jobExp = dados['jobExp']
	var potencia: int = dados['mutationStrength']
	for _i in dados['mutationCount']:
		var a := randi() % (Atributo.size() + 1)
		# o sorteio passa um do último: esse vira mais uma chance para a vida
		if a >= Atributo.size():
			a = Atributo.MAX_HP
		var forca := ((_mrand(potencia >> 1) + _mrand(potencia >> 1) + 2) * MUTACAO_ESCALA[a]) / 100
		if randi() % 2 == 0:
			forca = -forca
		forca = maxi(forca, -240) # para não chegar perto de zero
		_mutar(a, forca)
	if not stats[Atributo.SPEED]:
		stats[Atributo.SPEED] = dados['speed']
	_calcular()
	hp = maxHp


## O mob_mutate do eAthena: muda o atributo [param a] em [param intensidade]/256
## (positivo = mais forte) e ajusta o bônus de exp.
func _mutar(a: int, intensidade: int) -> void:
	if intensidade == 0:
		return
	var escala := MUTACAO_ESCALA[a]
	# a mutação grande vira vários passos, para dar mais exp
	while intensidade > escala:
		_mutar(a, escala)
		intensidade -= escala
	while intensidade < -escala:
		# assim no original: o passo fortalece, em vez de enfraquecer. Com os
		# mutationStrength do TMW-BR (até 60), a força nunca chega aqui
		_mutar(a, escala)
		intensidade += escala
	if intensidade == 0:
		return
	# no adelay e no speed, menor é mais forte
	var sinal := -1 if a == Atributo.ADELAY or a == Atributo.SPEED else 1
	var antes := stats[a]
	var depois := maxi(antes + (antes * sinal * intensidade) / 256, 0) & 0xFFFF
	var real := 0 if antes == 0 else ((depois - antes) * 256) / antes
	if MUTACAO_BASE[a] != -1:
		# vale o menor dos dois: a mudança relativa e a relativa ao valor médio
		var real2 := ((depois - antes) * 256) / MUTACAO_BASE[a]
		if real < 0 and real2 > real:
			real = real2
		if real > 0 and real2 < real:
			real = real2
	real *= sinal
	stats[a] = depois
	xpBonus = maxi(xpBonus + MUTACAO_VALOR[a] * real, 1)
	if stats[Atributo.ATK1] > stats[Atributo.ATK2]:
		var troca := stats[Atributo.ATK2]
		stats[Atributo.ATK2] = stats[Atributo.ATK1]
		stats[Atributo.ATK1] = troca


## Os battle_get_* do eAthena para monstro (sem os estados).
func _calcular() -> void:
	hit = maxi(dexterity + level, 1)
	flee = maxi(agility + level, 1)
	flee2 = maxi(luck + 1, 1)
	critical = maxi(luck * 3 + 1, 1)
	var dstr := strength / 10
	baseAtk = maxi(dstr * dstr + strength, 1)
	def2 = maxi(vitality, 1)
	mdef2 = maxi(intelligence + (vitality >> 1), 0)
	adelay = maxi(stats[Atributo.ADELAY], MIN_ASPD * 2)


## Morto (sem vida).
func morto() -> bool:
	return hp <= 0


## O MRAND do eAthena (rand() % n). Com n = 0, o original divide por zero; aqui dá 0.
static func _mrand(n: int) -> int:
	return randi() % n if n > 0 else 0


## A linha [param i] do mob_db [param tabela] como um Dictionary com as COLUNAS
## (números; vazio = 0, como o atoi). A exp 0 vira a calculada (gerarExp), e
## os drops vão juntos em 'drops' ([[id, chance], ...], como o mob_readdb: a
## chance fica entre DROP_MIN e DROP_MAX, e o id 0 não entra).
static func lerClasse(tabela: TsvTable, i: int) -> Dictionary:
	var dados := {}
	for coluna in COLUNAS:
		dados[coluna] = int(tabela.value(i, coluna))
	if dados['exp'] == 0:
		dados['exp'] = gerarExp(dados)
	var lista := []
	for n in range(1, 9):
		var id: int = dados['drop%dId' % n]
		if id > 0:
			lista.append([id, clampi(dados['drop%dPer' % n], DROP_MIN, DROP_MAX)])
	dados['drops'] = lista
	return dados


## O mob_gen_exp do eAthena: a exp de um monstro com 0 no mob_db, pela vida,
## pelo ataque, pela esquiva e pela perseguição dele.
static func gerarExp(dados: Dictionary) -> int:
	var maxHp_: int = dados['hp']
	if maxHp_ <= 1:
		return 1
	var luk: int = dados['luk']
	var modDef: float = 100.0 - dados['def']
	if modDef == 0:
		modDef = 1
	var vidaEfetiva := ((50 - luk) * maxHp_ / 50.0) + (2 * luk * maxHp_ / modDef)
	var ataque: float = (dados['atk1'] + dados['atk2'] + dados['str'] / 3.0 + dados['dex'] / 2.0 + luk) \
		* (1872.0 / maxi(dados['adelay'], 1)) / 4
	var esquiva: float = pow(dados['level'] + dados['agi'] + luk / 2.0, 4.0 / 3.0)
	# no original, esta é uma divisão de inteiros
	var perseguicao: int = (3 + dados['range1']) * (dados['mode'] % 2) * 1000 / maxi(dados['speed'], 1)
	var agressao := 10.0 / 9.0 if dados['mode'] & 4 else 1.0
	var xp := floori(vidaEfetiva * pow(sqrt(ataque) + sqrt(esquiva) + sqrt(perseguicao) + 55, 3) \
		* agressao / 2000000.0)
	return maxi(xp, 1)
@warning_ignore_restore("integer_division")


func _lv() -> int: return stats[Atributo.LV]
func _maxHp() -> int: return stats[Atributo.MAX_HP]
func _str() -> int: return stats[Atributo.STR]
func _agi() -> int: return stats[Atributo.AGI]
func _vit() -> int: return stats[Atributo.VIT]
func _int() -> int: return stats[Atributo.INT]
func _dex() -> int: return stats[Atributo.DEX]
func _luk() -> int: return stats[Atributo.LUK]
func _atk1() -> int: return stats[Atributo.ATK1]
func _atk2() -> int: return stats[Atributo.ATK2]
func _def() -> int: return stats[Atributo.DEF]
func _mdef() -> int: return stats[Atributo.MDEF]
func _speed() -> int: return stats[Atributo.SPEED]
