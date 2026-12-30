extends RefCounted
## Looks at every way to play a roll on a worker thread while you think or the dice tumble,
## so the table never stops for it. One roll at a time.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")

var _job: Dictionary = {}


func start(base: Dictionary, threaded: bool) -> void:
	drop()
	var box := {"key": R.key(base), "list": [], "id": -1}
	_job = box
	if threaded:
		var copy := R.copy(base)
		box["id"] = WorkerThreadPool.add_task(func() -> void: box["list"] = AI.ranked(copy))


func busy() -> bool:
	return int(_job.get("id", -1)) >= 0 and not WorkerThreadPool.is_task_completed(int(_job["id"]))


func drop() -> void:
	if int(_job.get("id", -1)) >= 0:
		WorkerThreadPool.wait_for_task_completion(int(_job["id"]))
	_job = {}


## AI.ranked(base): from the worker when it has looked at this roll, otherwise worked out now.
func ranked(base: Dictionary) -> Array:
	if _job.get("key") != R.key(base):
		start(base, false)
	if int(_job["id"]) >= 0:
		WorkerThreadPool.wait_for_task_completion(int(_job["id"]))
		_job["id"] = -1
	if (_job["list"] as Array).is_empty():
		_job["list"] = AI.ranked(base)
	return _job["list"]
