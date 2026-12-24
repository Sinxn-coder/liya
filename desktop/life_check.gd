extends SceneTree

const Life = preload("res://life.gd")

func _initialize() -> void:
	var sample := Life.new()
	sample.save_path = "user://test-life-%s.json"%OS.get_process_id()
	sample.start(false)
	sample.goal = "Sofa"
	sample.remaining = 17.5
	sample.conversation("A garden would be lovely.")
	sample.appreciate()
	sample.pause()
	var readback := Life.new()
	readback.save_path = sample.save_path
	readback.start(false)
	var passed: bool = readback.unfinished=="Sofa" and readback.credit==17.5 and readback.interest=="Garden" and readback.needs.trust>.25
	print("STATE restore ",passed," ",readback.unfinished," ",readback.credit)
	DirAccess.remove_absolute(sample.save_path)
	quit(0 if passed else 1)
