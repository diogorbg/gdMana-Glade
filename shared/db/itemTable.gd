@abstract class_name ItemTable extends RefCounted

# Tabela de itens: vem de shared/db/items.tsv, importada pelo addons/itemImporter
# (que também gera o enum Item em shared/db/itemIds.gd).
const TABLE: ItemTableRes = preload("res://shared/db/items.tsv")
const ITEMS: Dictionary[int, ItemRes] = TABLE.items
