class_name Num
## Number formatting for the HUD: 1,2 B / 45 M style (Turkish) or 1.2K / 45M (English).

const TR_SUFFIX := ["", " B", " M", " Mr", " T", " Ka", " Kn"]
const EN_SUFFIX := ["", "K", "M", "B", "T", "Qa", "Qi"]


static func fmt(value: float) -> String:
	var turkish := TranslationServer.get_locale().begins_with("tr")
	var neg := value < 0.0
	var v := absf(value)
	var out := ""
	if not Settings.short_numbers or v < 1000.0:
		if v < 10.0 and v != floorf(v):
			out = _dec(v, 1, turkish)
		else:
			out = _group(int(floor(v)), turkish)
	else:
		var idx := 0
		while v >= 1000.0 and idx < 6:
			v /= 1000.0
			idx += 1
		var digits := 2 if v < 10.0 else (1 if v < 100.0 else 0)
		out = _dec(v, digits, turkish) + (TR_SUFFIX[idx] if turkish else EN_SUFFIX[idx])
	return ("-" if neg else "") + out


static func rate(value: float) -> String:
	var turkish := TranslationServer.get_locale().begins_with("tr")
	var sign := "+" if value >= 0.0 else "−"
	return sign + _dec(absf(value), 2, turkish)


static func _dec(v: float, digits: int, turkish: bool) -> String:
	var s := String.num(v, digits)
	if digits > 0 and not "." in s:
		s += "." + "0".repeat(digits)
	return s.replace(".", ",") if turkish else s


static func _group(n: int, turkish: bool) -> String:
	var s := str(n)
	var sep := "." if turkish else ","
	var out := ""
	while s.length() > 3:
		out = sep + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


static func time(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d" % [s / 60, s % 60]
