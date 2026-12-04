extends StaticBody2D
class_name MissionStation

@export var station_id := "terminal"
@export var title_key := "UI_STATION_COMPUTER"

func _ready() -> void:
	add_to_group("interactable")
	$NameLabel.text = tr(title_key)
