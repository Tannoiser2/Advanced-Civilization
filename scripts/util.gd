class_name Util
extends RefCounted
## Piccoli aiuti comuni.

## I numeri letti da JSON arrivano come float: qui tornano interi quando lo sono.
static func interi(v: Variant) -> Variant:
	if v is float:
		var f: float = v
		if f == floorf(f) and absf(f) < 1e15:
			return int(f)
		return f
	if v is Array:
		var a: Array = v
		for i in a.size():
			a[i] = interi(a[i])
		return a
	if v is Dictionary:
		var d: Dictionary = v
		for k in d.keys():
			d[k] = interi(d[k])
		return d
	return v

static func copia(v: Variant) -> Variant:
	if v is Array or v is Dictionary:
		return v.duplicate(true)
	return v

static func valore_serie(tipo: String, n: int) -> int:
	if n <= 0:
		return 0
	var m: Dictionary = Dati.merci[tipo]
	n = mini(n, int(m["quante"]))
	return n * n * int(m["valore"])

static func plurale(n: int, uno: String, molti: String) -> String:
	return "%d %s" % [n, uno if n == 1 else molti]
