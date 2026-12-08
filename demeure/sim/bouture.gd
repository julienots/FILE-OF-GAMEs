extends RefCounted
## Boutures : un fragment de monde qui voyage d'un téléphone à l'autre, hors ligne,
## sous forme de texte (copier-coller, message, papier). Une bouture accueillie devient
## un peuple venu de l'autre monde, avec sa langue, ses valeurs, ses savoirs et une légende.

const PREFIX := "CQD1-"

static func make(w) -> String:
	var ac: Array = w.alive_cultures()
	if ac.is_empty():
		return ""
	# le peuple le plus nombreux part en bouture
	var best: Dictionary = ac[0]
	var bp := -1.0
	for c in ac:
		var p := 0.0
		for t in w.towns_of(int(c["id"])):
			p += float(t["p"])
		if p > bp:
			bp = p
			best = c
	var legend := ""
	if w.legends.size() > 0:
		legend = String(w.legends[w.legends.size() - 1]["t"])
	var d := {
		"w": w.world_name, "n": best["n"], "lang": best["lang"], "val": best["val"],
		"techs": best["techs"].size(), "legend": legend.substr(0, 280), "y": w.month / 12,
		"s": w.seed_value,
	}
	var raw := JSON.stringify(d).to_utf8_buffer()
	var packed := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	var body := Marshalls.raw_to_base64(packed)
	var check := raw.size()
	return "%s%d-%s-%s" % [PREFIX, check, body, JSON.stringify(d).sha256_text().substr(0, 6)]

## Lit une bouture. Renvoie {} si le texte n'en est pas une (ou s'il a été abîmé en route).
static func read(code: String) -> Dictionary:
	code = code.strip_edges().replace(" ", "").replace("\n", "")
	if not code.begins_with(PREFIX):
		return {}
	var parts := code.substr(PREFIX.length()).split("-")
	if parts.size() != 3 or not parts[0].is_valid_int():
		return {}
	var packed := Marshalls.base64_to_raw(parts[1])
	if packed.is_empty():
		return {}
	var raw := packed.decompress(int(parts[0]), FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != int(parts[0]):
		return {}
	var text := raw.get_string_from_utf8()
	if text.sha256_text().substr(0, 6) != parts[2]:
		return {}
	var j := JSON.new()
	if j.parse(text) != OK or typeof(j.data) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = j.data
	if not (d.get("lang") is Dictionary) or not (d.get("val") is Dictionary):
		return {}
	d["h"] = text.sha256_text().substr(0, 16)
	return d
