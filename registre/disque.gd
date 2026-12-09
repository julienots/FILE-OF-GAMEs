extends RefCounted
## Le Registre (Claude) : supports de stockage.
## Memoire : fichiers en mémoire, avec coupure de courant simulée (tests de reprise après plantage).
## Fichiers : vrais fichiers dans user:// (jeux, Android).
## Interface commune : exists, size, read, write, truncate, remove, sync, close.

class Memoire extends RefCounted:
	var files := {}            # nom -> PackedByteArray
	## Opérations d'écriture (write, truncate, remove, sync) autorisées avant la coupure ; -1 = sans limite.
	var budget := -1
	var crashed := false
	## À la coupure, l'écriture en cours peut n'arriver qu'en partie (écriture déchirée).
	var torn := true
	var rng := RandomNumberGenerator.new()
	var writes := 0

	func exists(n: String) -> bool:
		return files.has(n)

	func size(n: String) -> int:
		return (files[n] as PackedByteArray).size() if files.has(n) else 0

	func read(n: String, off: int, length: int) -> PackedByteArray:
		if not files.has(n):
			return PackedByteArray()
		return (files[n] as PackedByteArray).slice(off, off + length)

	## Faux tant que le courant est coupé ; consomme une opération du budget.
	func _power() -> bool:
		if crashed:
			return false
		if budget == 0:
			crashed = true
			return false
		if budget > 0:
			budget -= 1
		writes += 1
		return true

	func _put(n: String, off: int, data: PackedByteArray) -> void:
		var f: PackedByteArray = files.get(n, PackedByteArray())
		if f.size() < off:
			f.resize(off)
		var out := f.slice(0, off)
		out.append_array(data)
		if off + data.size() < f.size():
			out.append_array(f.slice(off + data.size()))
		files[n] = out

	func write(n: String, off: int, data: PackedByteArray) -> void:
		if crashed:
			return
		if budget == 0:
			crashed = true
			if torn and data.size() > 1:
				_put(n, off, data.slice(0, rng.randi_range(0, data.size() - 1)))
			return
		if _power():
			_put(n, off, data)

	func truncate(n: String, s: int) -> void:
		if _power() and files.has(n):
			files[n] = (files[n] as PackedByteArray).slice(0, s)

	func remove(n: String) -> void:
		if _power():
			files.erase(n)

	func sync(_n: String) -> void:
		_power()

	func close() -> void:
		pass

	## Copie de l'état « sur disque » (ce qui survit à la coupure).
	func snapshot() -> Memoire:
		var m := Memoire.new()
		for k in files:
			m.files[k] = (files[k] as PackedByteArray).duplicate()
		return m


class Fichiers extends RefCounted:
	var dir: String
	var handles := {}

	func _init(d := "user://registre") -> void:
		dir = d
		DirAccess.make_dir_recursive_absolute(d)

	func _path(n: String) -> String:
		return dir.path_join(n)

	func exists(n: String) -> bool:
		return FileAccess.file_exists(_path(n))

	func _h(n: String, create := false) -> FileAccess:
		if handles.has(n):
			return handles[n]
		if not exists(n):
			if not create:
				return null
			var w := FileAccess.open(_path(n), FileAccess.WRITE)
			if w == null:
				return null
			w.close()
		var f := FileAccess.open(_path(n), FileAccess.READ_WRITE)
		if f:
			handles[n] = f
		return f

	func size(n: String) -> int:
		var f := _h(n)
		return f.get_length() if f else 0

	func read(n: String, off: int, length: int) -> PackedByteArray:
		var f := _h(n)
		if f == null or off >= f.get_length():
			return PackedByteArray()
		f.seek(off)
		return f.get_buffer(length)

	func write(n: String, off: int, data: PackedByteArray) -> void:
		var f := _h(n, true)
		if f == null:
			push_error("registre: écriture impossible " + _path(n))
			return
		if off > f.get_length():
			f.seek_end()
			var pad := PackedByteArray()
			pad.resize(off - f.get_length())
			f.store_buffer(pad)
		f.seek(off)
		f.store_buffer(data)

	func truncate(n: String, s: int) -> void:
		var f := _h(n)
		if f:
			f.flush()
			f.resize(s)
			# Réouverture : la longueur est relue depuis le système de fichiers.
			f.close()
			handles.erase(n)

	func remove(n: String) -> void:
		if handles.has(n):
			(handles[n] as FileAccess).close()
			handles.erase(n)
		if exists(n):
			DirAccess.remove_absolute(_path(n))

	func sync(n: String) -> void:
		var f := _h(n)
		if f:
			f.flush()

	func close() -> void:
		for k in handles:
			(handles[k] as FileAccess).close()
		handles.clear()
