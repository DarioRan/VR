extends SceneTree
## Summarises the study: one table per technique, the best technique per
## measure, and a Friedman test per measure. Owner: B (Narmeen).
##
## Pull the data from the headset first:
##   adb pull /sdcard/Android/data/fr.ubx.impossiblespaces/files/study/ study_data
## then, from the project folder:
##   godot --headless --path . -s study/analyze_study.gd -- path/to/study_data
## (no folder: user://study/ of this PC). Writes summary.md and summary.csv
## into that folder and prints the markdown.
##
## Per technique: n, mean, SD, median of every measure.
## Best: lowest mean for measures where less is better (time, boundary, walls,
## sickness, effort), highest otherwise.
## Within participants (each person tried all three): every participant ranks
## the three techniques on each measure (1 = best). Mean rank per technique, and
## the Friedman test (df = 2, p = exp(-chi2 / 2), exact for 3 techniques).
## Only participants with all three trials count there. With 5-6 people, p < 0.05
## needs a very consistent ranking: report effects as trends, not proof.

const StudyData = preload("res://study/study_data.gd")

var _out_dir := ""

## [column, label, lower_is_better]; null = descriptive only (no best)
const MEASURES := [
	["duration_s", "Time to finish (s)", true],
	["completed", "Finished the task (0/1)", false],
	["boundary_hits", "Steps out of the boundary", true],
	["boundary_time_s", "Time outside the boundary (s)", true],
	["wall_entries", "Walks into virtual walls", true],
	["wall_time_s", "Time inside walls (s)", true],
	["wrong_codes", "Wrong safe codes", true],
	["real_distance_m", "Real distance walked (m)", true],
	["virtual_distance_m", "Virtual distance covered (m)", null],
	["fps_mean", "Mean FPS", false],
	["q_presence", "Q: felt inside the apartment", false],
	["q_natural", "Q: room changes felt natural", false],
	["q_oriented", "Q: always knew where I was", false],
	["q_floorplan", "Q: could draw the floor plan", false],
	["q_spacious", "Q: rooms felt spacious", false],
	["q_sick", "Q: dizzy / sick", true],
	["q_effort", "Q: finding the way took effort", true],
	["q_enjoy", "Q: enjoyed it", false],
]


func _initialize() -> void:
	var dir := StudyData.dir
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		dir = args[0].replace("\\", "/")
		if not dir.ends_with("/"):
			dir += "/"
	_out_dir = dir
	var rows := StudyData.read_csv(dir + "results_all.csv")
	if rows.is_empty():
		printerr("No trials in %sresults_all.csv" % dir)
		quit(1)
		return
	var md := _summary(rows)
	var f := FileAccess.open(dir + "summary.md", FileAccess.WRITE)
	f.store_string(md)
	f.close()
	print(md)
	print("Written: %ssummary.md and summary.csv" % dir)
	quit(0)


func _summary(rows: Array[Dictionary]) -> String:
	var techs: Array = StudyData.TECHNIQUES
	var people := {}
	for r in rows:
		people[r.participant_id] = true
	var lines := PackedStringArray()
	lines.append("# Study results: portals vs corridors vs central hub")
	lines.append("")
	lines.append("%d trials, %d participants. Mean (SD) per technique; best in bold." % [rows.size(), people.size()])
	lines.append("")
	lines.append("| Measure | %s | Best |" % " | ".join(StudyData.TECHNIQUE_NAMES))
	lines.append("|---|---|---|---|---|")
	var csv := FileAccess.open(_out_dir + "summary.csv", FileAccess.WRITE)
	csv.store_csv_line(PackedStringArray(["measure", "technique", "n", "mean", "sd", "median", "mean_rank", "best", "friedman_chi2", "friedman_p"]))
	var wins := {}
	for t in techs:
		wins[t] = 0
	var friedman_lines := PackedStringArray()
	for m in MEASURES:
		var col: String = m[0]
		var descriptive: bool = m[2] == null
		var lower: bool = m[2] == true
		var stats := {}
		for t in techs:
			stats[t] = _stats(_values(rows, t, col))
		var best := ""
		for t in techs:
			if stats[t].n == 0:
				continue
			if best == "" or (stats[t].mean < stats[best].mean if lower else stats[t].mean > stats[best].mean):
				best = t
		# A tie (or a descriptive measure) has no best.
		for t in techs:
			if best != "" and t != best and stats[t].n > 0 and is_equal_approx(stats[t].mean, stats[best].mean):
				best = ""
		if descriptive:
			best = ""
		if best != "":
			wins[best] += 1
		var ranks := _within_ranks(rows, col, lower)
		var cells := PackedStringArray()
		for t in techs:
			var s: Dictionary = stats[t]
			var text := "-" if s.n == 0 else "%s (%s)" % [_num(s.mean), _num(s.sd)]
			cells.append("**%s**" % text if t == best else text)
			csv.store_csv_line(PackedStringArray([col, t, str(s.n), _num(s.mean), _num(s.sd), _num(s.median),
					_num(ranks.mean_rank.get(t, NAN)), "1" if t == best else "0", _num(ranks.chi2), "%.4f" % ranks.p if not is_nan(ranks.p) else "-"]))
		var best_name: String = StudyData.TECHNIQUE_NAMES[techs.find(best)] if best != "" else ("(descriptive)" if descriptive else "tie")
		lines.append("| %s %s | %s | %s |" % [m[1], "(lower better)" if lower else ("" if descriptive else "(higher better)"), " | ".join(cells), best_name])
		if ranks.n > 0 and not descriptive:
			var mr := PackedStringArray()
			for t in techs:
				mr.append("%s %s" % [StudyData.TECHNIQUE_NAMES[techs.find(t)], _num(ranks.mean_rank[t])])
			friedman_lines.append("| %s | %s | %.2f | %s%s |" % [m[1], ", ".join(mr), ranks.chi2,
					_p(ranks.p), " *" if ranks.p < 0.05 else ""])
	csv.close()
	lines.append("")
	lines.append("## Best per measure (count)")
	lines.append("")
	for t in techs:
		lines.append("- %s: best on %d of %d measures" % [StudyData.TECHNIQUE_NAMES[techs.find(t)], wins[t], MEASURES.filter(func(m): return m[2] != null).size()])
	lines.append("")
	lines.append("## Within participants (people who tried all three)")
	lines.append("")
	if friedman_lines.is_empty():
		lines.append("No participant has finished all three techniques yet.")
	else:
		lines.append("Mean rank per technique (1 = best, 3 = worst) and the Friedman test (df = 2). * p < 0.05.")
		lines.append("")
		lines.append("| Measure | Mean rank | chi2 | p |")
		lines.append("|---|---|---|---|")
		lines.append_array(friedman_lines)
	lines.append("")
	return "\n".join(lines)


func _values(rows: Array[Dictionary], technique: String, col: String) -> Array[float]:
	var out: Array[float] = []
	for r in rows:
		if r.get("technique", "") == technique and str(r.get(col, "")).is_valid_float():
			out.append(float(r[col]))
	return out


func _stats(v: Array[float]) -> Dictionary:
	var n := v.size()
	if n == 0:
		return {"n": 0, "mean": NAN, "sd": NAN, "median": NAN}
	var mean := 0.0
	for x in v:
		mean += x
	mean /= n
	var ss := 0.0
	for x in v:
		ss += (x - mean) * (x - mean)
	var sorted := v.duplicate()
	sorted.sort()
	var median: float = sorted[n / 2] if n % 2 == 1 else (sorted[n / 2 - 1] + sorted[n / 2]) * 0.5
	return {"n": n, "mean": mean, "sd": sqrt(ss / (n - 1)) if n > 1 else 0.0, "median": median}


## Per participant with all three techniques: rank them on `col` (ties share
## the mean rank). Returns {n, mean_rank: {tech: r}, chi2, p}.
func _within_ranks(rows: Array[Dictionary], col: String, lower: bool) -> Dictionary:
	var techs: Array = StudyData.TECHNIQUES
	var by_person := {}  # id -> {tech: value} (last trial of a technique counts)
	for r in rows:
		if not str(r.get(col, "")).is_valid_float():
			continue
		if not by_person.has(r.participant_id):
			by_person[r.participant_id] = {}
		by_person[r.participant_id][r.technique] = float(r[col])
	var sums := {}
	for t in techs:
		sums[t] = 0.0
	var n := 0
	for id in by_person:
		var vals: Dictionary = by_person[id]
		if vals.size() < techs.size():
			continue
		n += 1
		for t in techs:
			var better := 0
			var equal := 0
			for u in techs:
				if u == t:
					continue
				if vals[u] == vals[t]:
					equal += 1
				elif (vals[u] < vals[t]) == lower:
					better += 1
			sums[t] += 1.0 + better + equal * 0.5
	var result := {"n": n, "mean_rank": {}, "chi2": NAN, "p": NAN}
	if n == 0:
		return result
	var k := float(techs.size())
	var sq := 0.0
	for t in techs:
		result.mean_rank[t] = sums[t] / n
		sq += sums[t] * sums[t]
	var chi2 := 12.0 / (n * k * (k + 1.0)) * sq - 3.0 * n * (k + 1.0)
	result.chi2 = maxf(chi2, 0.0)
	result.p = exp(-result.chi2 / 2.0)  # chi-square survival, df = 2
	return result


static func _p(p: float) -> String:
	if is_nan(p):
		return "-"
	return "< 0.001" if p < 0.001 else "%.3f" % p


static func _num(x: float) -> String:
	if is_nan(x):
		return "-"
	return str(snappedf(x, 0.01))
