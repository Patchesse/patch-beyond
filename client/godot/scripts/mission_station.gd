extends StaticBody2D
class_name MissionStation

@export var station_id := "terminal"
@export var title_key := "UI_STATION_COMPUTER"
@export var show_name_label := true

func _ready() -> void:
	add_to_group("interactable")
	var name_label := $NameLabel as Label
	name_label.text = tr(title_key)
	name_label.visible = show_name_label
