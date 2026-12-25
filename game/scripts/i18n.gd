extends Node
## Autoload "I18n" (first autoload): languages, translations, CJK font and settings.
## Texts: res://data/i18n.json = {"English text": {"pt": .., "es": .., "ja": .., "ko": .., "zh_TW": ..}}.
## The English text is the key: UI code writes tr() with the English text. New text needs a line in
## i18n.json for every language (tests check it; tools/i18n_check.py lists missing texts).
## Language = device language by default, or the player's choice (menu, top right).

signal language_changed

const LANGS := ["en", "pt", "es", "ja", "ko", "zh_TW"]  # i18n-ignore
const NAMES := {"en": "English", "pt": "Português", "es": "Español", "ja": "日本語", "ko": "한국어", "zh_TW": "繁體中文"}  # i18n-ignore
const DATA_PATH := "res://data/i18n.json"
const SETTINGS_PATH := "user://settings.json"
## Subsetted Noto Sans CJK (only the glyphs in i18n.json, see tools/subset_cjk_fonts.sh).
const CJK_FONTS := {"ja": "res://fonts/cjk_ja.otf", "ko": "res://fonts/cjk_ko.otf", "zh_TW": "res://fonts/cjk_zh_TW.otf"}  # i18n-ignore
const TEXT_FONT := preload("res://fonts/BarlowSemiCondensed_600SemiBold.ttf")
const TITLE_FONT := preload("res://fonts/Grenze_700Bold.ttf")

var choice := "auto"   # "auto" or one of LANGS
var lang := "en"       # language in use
var volume := 0.8      # master volume 0..1
var texts: Dictionary = {}


func _ready() -> void:
	texts = _load_texts()
	for l in LANGS:
		if l == "en":
			continue
		var t := Translation.new()
		t.locale = l
		for key in texts:
			var v = texts[key].get(l, "")
			if str(v) != "":
				t.add_message(key, str(v))
		TranslationServer.add_translation(t)
	var s := _read_settings()
	choice = str(s.get("language", "auto"))
	if choice != "auto" and not choice in LANGS:
		choice = "auto"
	volume = clampf(float(s.get("volume", 0.8)), 0.0, 1.0)
	_apply_volume()
	_apply()


## Device language mapped to one we have (Chinese uses Traditional for now; English otherwise).
static func device_lang() -> String:
	var l := OS.get_locale_language()
	if l == "zh":
		return "zh_TW"  # i18n-ignore
	return l if l in LANGS else "en"


## tr() for a text about "Crests": in the Hunt and the Horde the same text names their own currency.
## The three versions of each text are in i18n.json (tools/i18n_check.py asks for them).
const COINS := {"hunt": ["Souls", "Soul"], "horde": ["Ears", "Ear"]}  # i18n-ignore

func coin_tr(text: String) -> String:
	var w: Array = COINS.get(Art.coin_type, [])
	return tr(text) if w.is_empty() else tr(text.replace("Crests", w[0]).replace("Crest", w[1]))


func set_choice(c: String) -> void:
	if c != "auto" and not c in LANGS:
		return
	choice = c
	_write_setting("language", c)
	_apply()
	language_changed.emit()


func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	_apply_volume()
	_write_setting("volume", volume)


func _apply_volume() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(max(volume, 0.0001)))
	AudioServer.set_bus_mute(bus, volume <= 0.001)


## UI fonts: Barlow Semi Condensed for text and Grenze for titles, then Godot's default font (symbols)
## and the CJK subsets (current language first, so shared kanji/hanzi use that language's glyph style).
## icon_signs: ◆, ★ and ● stay blank, for labels where main.gd paints the icons.
func ui_font(title := false, icon_signs := false) -> Font:
	var order: Array = [lang] if CJK_FONTS.has(lang) else []
	for l in CJK_FONTS:
		if l != lang:
			order.append(l)
	var fb: Array[Font] = [ThemeDB.fallback_font]
	if icon_signs:
		# Godot tries fonts that know the text's script first, so the blank font must claim them all.
		var signs: FontFile = load("res://fonts/signs_blank.ttf")
		for script in ["Latn", "Hani", "Hira", "Kana", "Hang"]:
			signs.set_script_support_override(script, true)
		fb.push_front(signs)
	for l in order:
		if ResourceLoader.exists(CJK_FONTS[l]):
			fb.append(load(CJK_FONTS[l]))
	var f := FontVariation.new()
	f.base_font = TITLE_FONT if title else TEXT_FONT
	f.fallbacks = fb
	return f


func _apply() -> void:
	lang = device_lang() if choice == "auto" else choice
	TranslationServer.set_locale(lang)


func _load_texts() -> Dictionary:
	if not FileAccess.file_exists(DATA_PATH):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		push_error("i18n.json is not valid JSON")
		return {}
	d.erase("_comment")
	return d


func _read_settings() -> Dictionary:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	return d if typeof(d) == TYPE_DICTIONARY else {}


func _write_setting(key: String, value: Variant) -> void:
	var s := _read_settings()
	s[key] = value
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(s))
