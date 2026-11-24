@abstract class_name ItemTable extends RefCounted

# Tabela de itens: vem de db/items.tsv, importada pelo addons/itemImporter
# (que também gera o enum Item em npcs/itemIds.gd).
const TABLE: ItemTableRes = preload("res://db/items.tsv")
const ITEMS: Dictionary[int, ItemRes] = TABLE.items
