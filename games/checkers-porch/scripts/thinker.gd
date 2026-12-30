extends Node
## Runs one search at a time off the main thread, so the board keeps moving on slow phones.
## Without `threaded` (headless tests) the answer comes at once. A newer job drops the answer
## of an older one, and leaving the scene waits for the thread.

var threaded := true
var _thread: Thread = null
var _job := 0
var _done: Callable
var _next: Array = []


func busy() -> bool:
	return _thread != null


## Calls `work` and then `done` with its result.
func run(work: Callable, done: Callable) -> void:
	_job += 1
	if not threaded:
		done.call(work.call())
		return
	if _thread != null:
		_next = [work, done]
		return
	_begin(work, done)


## Forgets the running job; its answer is not delivered.
func drop() -> void:
	_job += 1
	_next = []


func _begin(work: Callable, done: Callable) -> void:
	_done = done
	_thread = Thread.new()
	var job := _job
	_thread.start(func() -> void: _finished.call_deferred(job, work.call()))


func _finished(job: int, result: Variant) -> void:
	_collect()
	if job == _job:
		_done.call(result)
	if not _next.is_empty() and _thread == null:
		var n := _next
		_next = []
		_begin(n[0], n[1])


func _collect() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null


func _exit_tree() -> void:
	drop()
	_collect()
