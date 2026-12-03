@abstract class_name ItemTable extends RefCounted

# Tabela de itens: vem de server-data/db/items.tsv, importada pelo addons/gdManaTools
# (que também gera o enum Item em server-data/db/itemIds.gd).
const TABLE: ItemTableRes = preload("res://server-data/db/items.tsv")
const ITEMS: Dictionary[int, ItemRes] = TABLE.items
