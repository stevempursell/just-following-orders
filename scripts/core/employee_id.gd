class_name EmployeeId
extends RefCounted
## The player's permanent employee ID, e.g. 0417-7K3QM-X9D2T.
## "0417" is the associate number the story uses for everyone; the ten
## characters after it are random and belong to this player. There is no
## server to hand out numbers, so uniqueness comes from the range: 28^10,
## about 296 trillion.

const PREFIX := "0417"
const GROUP := 5
## No vowels (so no accidental words), and no 0, 1 or L to misread.
const ALPHABET := "23456789BCDFGHJKMNPQRSTVWXYZ"

static func generate() -> String:
	var crypto := Crypto.new()
	var limit := 256 - 256 % ALPHABET.length() # above this, some characters would come up more often
	var code := ""
	while code.length() < GROUP * 2:
		var bytes := crypto.generate_random_bytes(16)
		if bytes.is_empty(): # no system randomness; never hang the launch over it
			for i in 16:
				bytes.append(randi() % 256)
		for b in bytes:
			if b < limit and code.length() < GROUP * 2:
				code += ALPHABET[b % ALPHABET.length()]
	return "%s-%s-%s" % [PREFIX, code.left(GROUP), code.right(GROUP)]

static func is_valid(id: String) -> bool:
	var parts := id.split("-")
	if parts.size() != 3 or parts[0] != PREFIX or parts[1].length() != GROUP or parts[2].length() != GROUP:
		return false
	for ch in parts[1] + parts[2]:
		if not ALPHABET.contains(ch):
			return false
	return true

## The ID stored at `path`, else the copy in the save at `save_path`, else a
## new one. Whatever it returns is stored at `path`.
static func load_or_create(path: String, save_path: String) -> String:
	for p in [path, path + ".tmp"]: # .tmp survives a crash halfway through _store
		var id := _read(p).strip_edges()
		if is_valid(id):
			if p != path:
				_store(path, id)
			return id
	var save = JSON.parse_string(_read(save_path)) if FileAccess.file_exists(save_path) else null
	var found := String(save.get("employee_id", "")) if save is Dictionary else ""
	var id := found if is_valid(found) else generate()
	_store(path, id)
	return id

static func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""

static func _store(path: String, id: String) -> void:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Couldn't store the employee ID")
		return
	f.store_string(id)
	f.close()
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		return
	if dir.file_exists(path.get_file()):
		dir.remove(path.get_file())
	dir.rename(tmp.get_file(), path.get_file())
