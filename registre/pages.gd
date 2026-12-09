extends RefCounted
## Le Registre (Claude) : gestionnaire de pages et journal d'annulation (rollback journal).
##
## Fichier de base : pages de 4096 octets numérotées à partir de 1. Page 1 = en-tête.
## Écritures différées : rien n'est écrit dans la base avant COMMIT. Au COMMIT :
##   1. le journal « <nom>-journal » reçoit l'image d'origine de chaque page modifiée, puis une
##      empreinte SHA-256 de tout le journal ; synchronisation ;
##   2. les pages modifiées sont écrites dans la base ; synchronisation ;
##   3. le journal est supprimé : c'est l'instant de validation.
## À l'ouverture, un journal complet (empreinte valide) est rejoué : la base revient à l'état
## d'avant la transaction interrompue. Un journal incomplet est ignoré : la base n'a pas été touchée.

const PAGE := 4096
const MAGIC := "REGISTRE v1     "   # 16 octets
const FORMAT := 1
const JMAGIC := "RJ01"

var disk
var name := ""
var jname := ""
var cache := {}          # page -> PackedByteArray
var dirty := {}          # page -> true
var nodes := {}          # page -> nœud B-tree décodé (cache, invalidé à chaque écriture)
var page_count := 0
var orig_count := 0
var in_txn := false
var stmt = null          # {pages: {p: [octets|null, était_sale]}, count}
var touched := 0         # pages consultées (statistique pour la console)
var change_counter := 0
var user_version := 0
var recovered := false   # vrai si un journal a été rejoué à l'ouverture

func open(d, n: String) -> String:
	disk = d
	name = n
	jname = n + "-journal"
	recovered = _recover()
	var sz: int = disk.size(name)
	if sz == 0:
		page_count = 0
		return ""
	if sz < PAGE:
		return "fichier trop court (%d octets)" % sz
	var h: PackedByteArray = disk.read(name, 0, PAGE)
	if h.slice(0, 16).get_string_from_ascii() != MAGIC:
		return "ce fichier n'est pas un registre"
	var sp := StreamPeerBuffer.new()
	sp.data_array = h
	sp.seek(16)
	var psz := sp.get_u32()
	if psz != PAGE:
		return "taille de page inattendue %d" % psz
	page_count = sp.get_u32()
	var fmt := sp.get_u32()
	if fmt > FORMAT:
		return "format %d plus récent que ce moteur (%d)" % [fmt, FORMAT]
	change_counter = sp.get_u32()
	user_version = sp.get_32()
	if page_count * PAGE > sz:
		return "base tronquée : %d pages annoncées, %d présentes" % [page_count, sz / PAGE]
	return ""

func is_new() -> bool:
	return page_count == 0

func get_page(p: int) -> PackedByteArray:
	touched += 1
	if cache.has(p):
		return cache[p]
	var b: PackedByteArray = disk.read(name, (p - 1) * PAGE, PAGE)
	if b.size() < PAGE:
		b.resize(PAGE)
	cache[p] = b
	return b

func put_page(p: int, data: PackedByteArray) -> void:
	assert(data.size() == PAGE)
	if stmt != null and not stmt.pages.has(p):
		if p <= stmt.count:
			stmt.pages[p] = [get_page(p), dirty.has(p)]
		else:
			stmt.pages[p] = [null, false]
	cache[p] = data
	dirty[p] = true
	nodes.erase(p)

func allocate() -> int:
	page_count += 1
	var z := PackedByteArray()
	z.resize(PAGE)
	put_page(page_count, z)
	return page_count

func begin() -> void:
	if in_txn:
		return
	in_txn = true
	orig_count = page_count

func stmt_begin() -> void:
	stmt = {"pages": {}, "count": page_count}

func stmt_end() -> void:
	stmt = null

func stmt_rollback() -> void:
	if stmt == null:
		return
	for p in stmt.pages:
		var saved: Array = stmt.pages[p]
		if saved[0] == null:
			cache.erase(p)
			dirty.erase(p)
		else:
			cache[p] = saved[0]
			if saved[1]:
				dirty[p] = true
			else:
				dirty.erase(p)
	page_count = stmt.count
	stmt = null
	nodes.clear()

func rollback() -> void:
	for p in dirty:
		cache.erase(p)
	dirty.clear()
	nodes.clear()
	page_count = orig_count
	in_txn = false
	stmt = null
	_read_header_counters()

func _read_header_counters() -> void:
	if page_count == 0:
		user_version = 0
		return
	var sp := StreamPeerBuffer.new()
	sp.data_array = get_page(1)
	sp.seek(28)
	change_counter = sp.get_u32()
	user_version = sp.get_32()

func _write_header() -> void:
	var sp := StreamPeerBuffer.new()
	sp.data_array = get_page(1)
	sp.seek(0)
	sp.put_data(MAGIC.to_ascii_buffer())
	sp.put_u32(PAGE)
	sp.put_u32(page_count)
	sp.put_u32(FORMAT)
	sp.put_u32(change_counter)
	sp.put_32(user_version)
	put_page(1, sp.data_array)

func set_user_version(v: int) -> void:
	user_version = v
	_write_header()

func commit() -> void:
	stmt = null
	if dirty.is_empty():
		in_txn = false
		return
	change_counter = (change_counter + 1) & 0xFFFFFFFF
	_write_header()
	# 1. journal : images d'origine des pages qui existaient avant la transaction
	var orig := []
	for p in dirty:
		if p <= orig_count:
			orig.append(p)
	orig.sort()
	var sp := StreamPeerBuffer.new()
	sp.put_data(JMAGIC.to_ascii_buffer())
	sp.put_u32(orig_count)
	sp.put_u32(orig.size())
	for p in orig:
		sp.put_u32(p)
		var b: PackedByteArray = disk.read(name, (p - 1) * PAGE, PAGE)
		if b.size() < PAGE:
			b.resize(PAGE)
		sp.put_data(b)
	var body := sp.data_array
	var j := body.duplicate()
	j.append_array(_sha(body))
	disk.remove(jname)
	disk.write(jname, 0, j)
	disk.sync(jname)
	# 2. pages modifiées dans la base
	var pages := dirty.keys()
	pages.sort()
	for p in pages:
		disk.write(name, (p - 1) * PAGE, cache[p])
	disk.sync(name)
	# 3. validation
	disk.remove(jname)
	dirty.clear()
	in_txn = false

static func _sha(b: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	return h.finish()

## Rejoue un journal chaud. Vrai si la base a été restaurée.
func _recover() -> bool:
	if not disk.exists(jname):
		return false
	var j: PackedByteArray = disk.read(jname, 0, disk.size(jname))
	var ok := j.size() >= 12 + 32
	if ok:
		var body := j.slice(0, j.size() - 32)
		ok = _sha(body) == j.slice(j.size() - 32) and body.slice(0, 4).get_string_from_ascii() == JMAGIC
	if not ok:
		# Journal déchiré : la base n'a jamais été touchée par cette transaction.
		disk.remove(jname)
		return false
	var sp := StreamPeerBuffer.new()
	sp.data_array = j
	sp.seek(4)
	var count := sp.get_u32()
	var n := sp.get_u32()
	for i in n:
		var p := sp.get_u32()
		var img: PackedByteArray = sp.get_data(PAGE)[1]
		disk.write(name, (p - 1) * PAGE, img)
	disk.truncate(name, count * PAGE)
	disk.sync(name)
	disk.remove(jname)
	return true
