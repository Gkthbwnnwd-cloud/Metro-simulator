extends Logger
## Relève les erreurs du moteur et des scripts (SCRIPT ERROR, push_error) pendant un test :
##   var j := JournalErreurs.installer() ; ... ; verifier(j.erreurs.is_empty(), str(j.erreurs)) ; j.retirer()

var erreurs: Array[String] = []
var _mutex := Mutex.new()


static func installer() -> Object:
	var j: Object = (load("res://tests/journal_erreurs.gd") as GDScript).new()
	OS.add_logger(j)
	return j


func retirer() -> void:
	OS.remove_logger(self)


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	_mutex.lock()
	erreurs.append("%s:%d (%s) %s %s" % [file, line, function, code, rationale])
	_mutex.unlock()
