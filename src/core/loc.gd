extends Node
## Loads the single translation table (data/translations.txt, tab separated:
## key<TAB>tr<TAB>en). Adding a language = adding a column.

const PATH := "res://data/translations.txt"

var locales: PackedStringArray = []


func _ready() -> void:
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("translations missing")
		return
	var header := f.get_line().split("\t")
	var translations: Array[Translation] = []
	for i in range(1, header.size()):
		var t := Translation.new()
		t.locale = header[i].strip_edges()
		translations.append(t)
		locales.append(t.locale)
	while not f.eof_reached():
		var line := f.get_line()
		if line.strip_edges() == "":
			continue
		var cols := line.split("\t")
		for i in range(1, mini(cols.size(), header.size())):
			translations[i - 1].add_message(cols[0].strip_edges(), cols[i].strip_edges())
	for t in translations:
		TranslationServer.add_translation(t)
	TranslationServer.set_locale("tr")


func set_language(locale: String) -> void:
	TranslationServer.set_locale(locale)


func language_name(locale: String) -> String:
	match locale:
		"tr": return "Türkçe"
		"en": return "English"
	return locale
