extends Resource
class_name ItemTableRes

# Tabela de itens do jogo (id → ItemRes), na ordem do arquivo. É o que o
# importador de .tsv gera; o jogo entrega `items` ao Registry.setup().

@export var items: Dictionary[int, ItemRes] = {}
