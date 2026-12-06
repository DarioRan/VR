extends RefCounted
## Study data on disk. Owner: B (Narmeen).
##
## Folder user://study/ (on the Quest: /sdcard/Android/data/<package>/files/study/):
##   participants.csv          participant_id, name, created, order
##   results_PORTAL.csv        one row per finished trial, per technique
##   results_CORRIDOR.csv
##   results_HUB.csv
##   results_all.csv           all trials in one file (same columns)
## Names are only in participants.csv; results and event logs use the
## participant id, so the data for the paper is pseudonymous.
## Pull everything with:
##   adb pull /sdcard/Android/data/fr.ubx.impossiblespaces/files/study/

## Where the CSV files go (tests point it elsewhere).
static var dir := "user://study/"
const TECHNIQUES := ["PORTAL", "CORRIDOR", "HUB"]
const TECHNIQUE_NAMES := ["Portals", "Corridors", "Central hub"]
## Counterbalanced orders (all 6 permutations of the 3 techniques):
## participant 1 gets the first, 2 the second... 7 starts again.
const ORDERS := [[0, 1, 2], [1, 2, 0], [2, 0, 1], [0, 2, 1], [1, 0, 2], [2, 1, 0]]


static func _ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(dir)


## Adds a participant and returns {id, name, order}.
static func add_participant(participant_name: String) -> Dictionary:
	_ensure_dir()
	var clean := participant_name.strip_edges().replace(",", " ").replace("\"", "'")
	var rows := read_csv(dir + "participants.csv")
	var n := rows.size() + 1
	var id := "P%02d" % n
	var order: Array = ORDERS[(n - 1) % ORDERS.size()]
	var order_text := "-".join(order.map(func(i: int) -> String: return TECHNIQUES[i]))
	append_row(dir + "participants.csv", {
		"participant_id": id,
		"name": clean,
		"created": Time.get_datetime_string_from_system(),
		"order": order_text,
	})
	return {"id": id, "name": clean, "order": order}


## Techniques (indices) this participant already finished.
static func done_techniques(participant_id: String) -> Array[int]:
	var done: Array[int] = []
	for row in read_csv(dir + "results_all.csv"):
		if row.get("participant_id", "") == participant_id:
			var t := TECHNIQUES.find(row.get("technique", ""))
			if t >= 0 and not done.has(t):
				done.append(t)
	return done


## Saves one trial: to its technique's file and to results_all.csv.
static func save_result(row: Dictionary) -> void:
	_ensure_dir()
	append_row(dir + "results_%s.csv" % row.technique, row)
	append_row(dir + "results_all.csv", row)


## Appends a row; writes the header first when the file is new. Columns follow
## the file's header if it exists, else the row's key order.
static func append_row(path: String, row: Dictionary) -> void:
	var exists := FileAccess.file_exists(path)
	var columns: PackedStringArray = PackedStringArray(row.keys())
	if exists:
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null and not f.eof_reached():
			var header := f.get_csv_line()
			if header.size() > 1:
				columns = header
		f = null
	var out := FileAccess.open(path, FileAccess.READ_WRITE if exists else FileAccess.WRITE)
	if out == null:
		push_error("StudyData: cannot write %s" % path)
		return
	out.seek_end()
	if not exists:
		out.store_csv_line(columns)
	var values := PackedStringArray()
	for c in columns:
		values.append(str(row.get(c, "")))
	out.store_csv_line(values)
	out.close()


## Rows of a CSV file as dictionaries (header -> value). Empty if missing.
static func read_csv(path: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if not FileAccess.file_exists(path):
		return rows
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return rows
	var header := f.get_csv_line()
	while not f.eof_reached():
		var line := f.get_csv_line()
		if line.size() < header.size():
			continue
		var row := {}
		for i in header.size():
			row[header[i]] = line[i]
		rows.append(row)
	return rows
