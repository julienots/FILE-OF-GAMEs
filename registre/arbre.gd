extends RefCounted
## Le Registre (Claude) : B+tree sur les pages du gestionnaire.
## Clé = tableau de valeurs (table : [rowid] ; index : [valeurs..., rowid]). Valeur = tableau (ligne).
## Feuille : clés triées + valeurs, chaînée à la feuille suivante.
## Nœud interne : n clés séparatrices, n+1 enfants ; l'enfant i contient les clés < clé i.
## La racine ne change jamais de page (à la division, son contenu part dans une nouvelle page).
##
## Format d'une page : u8 type (1 feuille, 2 interne), u16 nombre de cellules, u32 suivant
## (feuille : feuille suivante, 0 = aucune ; interne : enfant le plus à droite), puis les cellules
## (feuille : clé, valeur ; interne : u32 enfant, clé), clés et valeurs au format de valeur.gd.

const V = preload("res://registre/valeur.gd")
const HEADER := 7
## Taille maximale d'une cellule : garantit au moins trois cellules par page.
const MAX_CELL := 1200

var pager

func _init(p) -> void:
	pager = p

func create() -> int:
	var p: int = pager.allocate()
	save(p, {"leaf": true, "keys": [], "vals": [], "next": 0})
	return p

func node_at(p: int) -> Dictionary:
	if pager.nodes.has(p):
		pager.touched += 1
		return pager.nodes[p]
	var sp := StreamPeerBuffer.new()
	sp.data_array = pager.get_page(p)
	var t := sp.get_u8()
	var n := sp.get_u16()
	var nxt := sp.get_u32()
	var node := {"leaf": t == 1, "keys": [], "next": 0}
	if t == 1:
		var vals := []
		for i in n:
			node.keys.append(V.get_record(sp))
			vals.append(V.get_record(sp))
		node["vals"] = vals
		node.next = nxt
	elif t == 2:
		var kids := []
		for i in n:
			kids.append(sp.get_u32())
			node.keys.append(V.get_record(sp))
		kids.append(nxt)
		node["kids"] = kids
	else:
		push_error("registre: page %d n'est pas un nœud (type %d)" % [p, t])
		node["vals"] = []
		node.leaf = true
	pager.nodes[p] = node
	return node

func _encode(node: Dictionary) -> PackedByteArray:
	var sp := StreamPeerBuffer.new()
	var n: int = node.keys.size()
	sp.put_u8(1 if node.leaf else 2)
	sp.put_u16(n)
	if node.leaf:
		sp.put_u32(node.next)
		for i in n:
			V.put_record(sp, node.keys[i])
			V.put_record(sp, node.vals[i])
	else:
		sp.put_u32(node.kids[n])
		for i in n:
			sp.put_u32(node.kids[i])
			V.put_record(sp, node.keys[i])
	return sp.data_array

func _fits(node: Dictionary) -> bool:
	return _size(node) <= pager.PAGE

func _size(node: Dictionary) -> int:
	var s := HEADER
	for i in node.keys.size():
		s += V.record_size(node.keys[i])
		s += V.record_size(node.vals[i]) if node.leaf else 4
	return s

func save(p: int, node: Dictionary) -> void:
	var b := _encode(node)
	assert(b.size() <= pager.PAGE)
	b.resize(pager.PAGE)
	pager.put_page(p, b)
	pager.nodes[p] = node

## Premier indice i tel que key <= keys[i].
static func _lower(keys: Array, key: Array) -> int:
	var lo := 0
	var hi := keys.size()
	while lo < hi:
		var m := (lo + hi) >> 1
		if V.cmp_keys(keys[m], key) < 0:
			lo = m + 1
		else:
			hi = m
	return lo

## Premier indice i tel que key < keys[i] (enfant à suivre dans un nœud interne).
static func _upper(keys: Array, key: Array) -> int:
	var lo := 0
	var hi := keys.size()
	while lo < hi:
		var m := (lo + hi) >> 1
		if V.cmp_keys(key, keys[m]) < 0:
			hi = m
		else:
			lo = m + 1
	return lo

func cell_too_big(key: Array, val: Array) -> bool:
	return V.record_size(key) + V.record_size(val) > MAX_CELL

## Insère ; renvoie false si la clé existe déjà et que replace est faux.
func insert(root: int, key: Array, val: Array, replace := false) -> bool:
	var r = _ins(root, key, val, replace)
	if r is bool:
		return r
	# division de la racine : son contenu (moitié gauche) part dans une nouvelle page
	var left := node_at(root)
	var lp: int = pager.allocate()
	save(lp, left)
	save(root, {"leaf": false, "keys": [r[0]], "kids": [lp, r[1]], "next": 0})
	return true

## Renvoie true/false (fait / existe déjà) ou [séparateur, nouvelle page droite] après une division.
func _ins(p: int, key: Array, val: Array, replace: bool):
	var node := node_at(p).duplicate(true)
	if node.leaf:
		var i := _lower(node.keys, key)
		if i < node.keys.size() and V.cmp_keys(node.keys[i], key) == 0:
			if not replace:
				return false
			node.vals[i] = val
		else:
			node.keys.insert(i, key)
			node.vals.insert(i, val)
	else:
		var ci := _upper(node.keys, key)
		var r = _ins(node.kids[ci], key, val, replace)
		if r is bool:
			return r
		node.keys.insert(ci, r[0])
		node.kids.insert(ci + 1, r[1])
	if _fits(node):
		save(p, node)
		return true
	return _split(p, node)

func _split(p: int, node: Dictionary) -> Array:
	var n: int = node.keys.size()
	var np: int = pager.allocate()
	if node.leaf:
		# coupe au milieu en octets
		var total := _size(node)
		var acc := HEADER
		var mid := 1
		for i in n:
			acc += V.record_size(node.keys[i]) + V.record_size(node.vals[i])
			if acc > total / 2:
				mid = clampi(i, 1, n - 1)
				break
		var right := {"leaf": true, "keys": node.keys.slice(mid), "vals": node.vals.slice(mid), "next": node.next}
		var left := {"leaf": true, "keys": node.keys.slice(0, mid), "vals": node.vals.slice(0, mid), "next": np}
		save(np, right)
		save(p, left)
		return [right.keys[0], np]
	var m := n / 2
	var sep: Array = node.keys[m]
	var r2 := {"leaf": false, "keys": node.keys.slice(m + 1), "kids": node.kids.slice(m + 1), "next": 0}
	var l2 := {"leaf": false, "keys": node.keys.slice(0, m), "kids": node.kids.slice(0, m + 1), "next": 0}
	save(np, r2)
	save(p, l2)
	return [sep, np]

## Supprime la clé ; renvoie true si elle existait. Pas de rééquilibrage (v1) : une feuille peut
## rester vide, les recherches restent correctes.
func remove(root: int, key: Array) -> bool:
	var p := root
	while true:
		var node := node_at(p)
		if node.leaf:
			var i := _lower(node.keys, key)
			if i < node.keys.size() and V.cmp_keys(node.keys[i], key) == 0:
				var c := node.duplicate(true)
				c.keys.remove_at(i)
				c.vals.remove_at(i)
				save(p, c)
				return true
			return false
		p = node.kids[_upper(node.keys, key)]
	return false

func find(root: int, key: Array):
	var p := root
	while true:
		var node := node_at(p)
		if node.leaf:
			var i := _lower(node.keys, key)
			if i < node.keys.size() and V.cmp_keys(node.keys[i], key) == 0:
				return node.vals[i]
			return null
		p = node.kids[_upper(node.keys, key)]
	return null

## Parcours ordonné des entrées [clé, valeur] entre deux bornes (par préfixe) :
## lo / hi = null pour illimité ; *_incl pour inclure les clés dont le préfixe est égal à la borne.
func scan(root: int, lo = null, lo_incl := true, hi = null, hi_incl := true) -> Array:
	var out := []
	var p := root
	while true:
		var node := node_at(p)
		if node.leaf:
			break
		if lo == null:
			p = node.kids[0]
		else:
			p = node.kids[_lower_child(node.keys, lo)]
	while p != 0:
		var node := node_at(p)
		for i in node.keys.size():
			var k: Array = node.keys[i]
			if lo != null:
				var c := V.cmp_prefix(k, lo)
				if c < 0 or (c == 0 and not lo_incl):
					continue
			if hi != null:
				var c2 := V.cmp_prefix(k, hi)
				if c2 > 0 or (c2 == 0 and not hi_incl):
					return out
			out.append([k, node.vals[i]])
		p = node.next
	return out

## Enfant qui peut contenir la première clé de préfixe >= lo.
static func _lower_child(keys: Array, lo: Array) -> int:
	var i := 0
	while i < keys.size() and V.cmp_prefix(keys[i], lo) < 0:
		i += 1
	return i

## Dernière clé de l'arbre (pour le prochain rowid), ou null.
func last_key(root: int):
	var p := root
	while true:
		var node := node_at(p)
		if node.leaf:
			break
		p = node.kids[node.kids.size() - 1]
	# la feuille la plus à droite peut être vide après des suppressions : parcours complet en repli
	var node := node_at(p)
	if node.keys.size() > 0:
		return node.keys[node.keys.size() - 1]
	var all := scan(root)
	return null if all.is_empty() else all[all.size() - 1][0]

## Vérification de structure : ordre des clés, bornes des enfants, chaîne des feuilles.
## Renvoie la liste des problèmes (vide si tout va bien) et compte les entrées dans stats.n.
func check(root: int, stats: Dictionary) -> Array:
	var errs := []
	stats["n"] = 0
	_check(root, null, null, errs, stats, 0)
	var chain := scan(root)
	if chain.size() != stats.n:
		errs.append("arbre %d : %d entrées par la chaîne des feuilles, %d par la descente" % [root, chain.size(), stats.n])
	for i in range(1, chain.size()):
		if V.cmp_keys(chain[i - 1][0], chain[i][0]) >= 0:
			errs.append("arbre %d : clés non croissantes dans la chaîne" % root)
			break
	return errs

func _check(p: int, lo, hi, errs: Array, stats: Dictionary, depth: int) -> void:
	if depth > 40 or p <= 0 or p > pager.page_count:
		errs.append("page %d hors limites ou profondeur excessive" % p)
		return
	var node := node_at(p)
	for i in node.keys.size():
		var k: Array = node.keys[i]
		if i > 0 and V.cmp_keys(node.keys[i - 1], k) >= 0:
			errs.append("page %d : clés non triées" % p)
		if lo != null and V.cmp_keys(k, lo) < 0:
			errs.append("page %d : clé sous la borne" % p)
		if hi != null and V.cmp_keys(k, hi) >= 0:
			errs.append("page %d : clé au-dessus de la borne" % p)
	if node.leaf:
		stats.n += node.keys.size()
		return
	for i in node.kids.size():
		var clo = lo if i == 0 else node.keys[i - 1]
		var chi = hi if i == node.keys.size() else node.keys[i]
		_check(node.kids[i], clo, chi, errs, stats, depth + 1)
