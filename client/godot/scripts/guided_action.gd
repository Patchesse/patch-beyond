extends RefCounted
class_name GuidedAction

## A small, stable description of the one action currently expected from the player.
## Targets are scene-relative NodePaths so guidance follows the scene when it is laid out.

var id := ""
var objective_id := ""
var interface_id := ""
var target_path := NodePath("")
var control_target_path := NodePath("")
var prompt := ""
var action := ""
var completion_evidence: Array[String] = []
var help := ""


func configure(values: Dictionary) -> void:
	id = str(values.get("id", ""))
	objective_id = str(values.get("objective_id", ""))
	interface_id = str(values.get("interface_id", ""))
	target_path = NodePath(str(values.get("target_path", "")))
	control_target_path = NodePath(str(values.get("control_target_path", "")))
	prompt = str(values.get("prompt", ""))
	action = str(values.get("action", ""))
	completion_evidence.clear()
	for evidence in values.get("completion_evidence", []):
		completion_evidence.append(str(evidence))
	help = str(values.get("help", ""))


func is_valid() -> bool:
	return not id.is_empty() and not objective_id.is_empty() and not prompt.is_empty()


func to_dictionary() -> Dictionary:
	return {
		"id": id,
		"objective_id": objective_id,
		"interface_id": interface_id,
		"target_path": target_path,
		"control_target_path": control_target_path,
		"prompt": prompt,
		"action": action,
		"completion_evidence": completion_evidence.duplicate(),
		"help": help,
	}
