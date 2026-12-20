extends SceneTree
## Minimal headless test runner (no addon needed).
## Run: godot --headless --path game -s res://tests/run_tests.gd
## Every res://tests/test_*.gd is a RefCounted whose test_* methods get a TestContext.

class TestContext:
	var failures: Array[String] = []
	var current := ""

	func check(cond: bool, msg: String) -> void:
		if not cond:
			failures.append("%s: %s" % [current, msg])

	func equal(actual, expected, msg := "") -> void:
		if actual != expected:
			failures.append("%s: expected %s, got %s %s" % [current, str(expected), str(actual), msg])


func _initialize() -> void:
	var ctx := TestContext.new()
	var ran := 0
	var dir := DirAccess.open("res://tests")
	var files := Array(dir.get_files()).filter(func(f): return f.begins_with("test_") and f.ends_with(".gd"))
	files.sort()
	for f in files:
		var script: GDScript = load("res://tests/" + f)
		var inst = script.new()
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			ctx.current = "%s::%s" % [f, name]
			var before := ctx.failures.size()
			var t0 := Time.get_ticks_msec()
			inst.call(name, ctx)
			ran += 1
			var status := "ok" if ctx.failures.size() == before else "FAIL"
			print("[%s] %s (%d ms)" % [status, ctx.current, Time.get_ticks_msec() - t0])
	for msg in ctx.failures:
		printerr("  - " + msg)
	print("%d tests, %d failures" % [ran, ctx.failures.size()])
	quit(1 if ctx.failures.size() > 0 or ran == 0 else 0)
