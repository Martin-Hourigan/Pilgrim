extends Node
## Looking for a newer release, fetching it and handing it to the installer.

const Update = preload("res://scripts/update.gd")

var state := ""
var tag := ""
var url := ""
var page := ""
var then_get := false  # (tapped: check for the newest, then get it)
var asked := false
var note := 0.0
var http: HTTPRequest
var down: HTTPRequest


func _ready() -> void:
	http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_release)
	if OS.has_feature("mobile"):
		if FileAccess.file_exists(Update.APK):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Update.APK))
		check()


func _process(dt: float) -> void:
	note -= dt


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and http != null and not state in ["checking", "downloading"]:
		check()  # (back in the game: anything newer since?)


func check() -> void:
	state = "checking"
	if http.request(Update.API, ["User-Agent: Game", "Accept: application/vnd.github+json"]) != OK:
		state = "failed"


func _on_release(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var rel := {}
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		rel = Update.read_release(body.get_string_from_utf8())
	var get_it := then_get
	then_get = false
	if rel.is_empty():
		state = "failed"
		return
	tag = rel.tag
	url = rel.url
	page = rel.page
	state = "new" if Update.newer(tag, Update.current()) else "latest"
	if state == "new" and get_it:
		if OS.get_name() == "Android":
			_fetch()
		else:
			OS.shell_open(page)
	if state == "latest" and asked:
		note = 2.0
	asked = false


func _fetch() -> void:
	if down == null:
		down = HTTPRequest.new()
		down.use_threads = true
		down.download_file = Update.APK
		add_child(down)
		down.request_completed.connect(_on_fetched)
	state = "downloading"
	if down.request(url, ["User-Agent: Game"]) != OK:
		state = "download_failed"


func _on_fetched(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not FileAccess.file_exists(Update.APK):
		state = "download_failed"
		return
	state = "ready"
	Update.install()


func label() -> String:
	match state:
		"checking": return "CHECKING..."
		"latest": return "UP TO DATE" if note > 0.0 else "UPDATE"
		"new": return "UPDATE TO " + tag.to_upper()
		"downloading":
			var size := down.get_body_size()
			return "DOWNLOADING %d%%" % (100 * down.get_downloaded_bytes() / size) if size > 0 else "DOWNLOADING..."
		"ready": return "INSTALL " + tag.to_upper()
		"download_failed": return "FAILED. RETRY"
	return "UPDATE"


func tap() -> void:
	match state:
		"new", "download_failed":
			then_get = true
			check()
		"ready":
			Update.install()
		"checking", "downloading":
			pass
		_:
			asked = true
			check()
