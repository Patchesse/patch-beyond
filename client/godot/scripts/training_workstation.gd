extends PanelContainer

const SCHEMATIC = preload("res://scripts/tracking_schematic.gd")

signal closed
signal action_selected(action: String)

var _title: Label
var _text: Label
var _actions: HBoxContainer
var _navigation: VBoxContainer

func _ready() -> void:
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 24)
	column.add_child(_title)
	_navigation = VBoxContainer.new()
	column.add_child(_navigation)
	var plot := SCHEMATIC.new()
	_navigation.add_child(plot)
	var controls := HBoxContainer.new()
	_navigation.add_child(controls)
	_plot_button(controls, "Zoom in", plot.adjust_zoom.bind(1.25))
	_plot_button(controls, "Zoom out", plot.adjust_zoom.bind(0.8))
	_plot_button(controls, "Pan left", plot.pan.bind(-1.0))
	_plot_button(controls, "Pan right", plot.pan.bind(1.0))
	var selection := OptionButton.new()
	selection.add_item("Earth")
	selection.add_item("Training target")
	selection.select(1)
	selection.item_selected.connect(plot.select_target)
	controls.add_child(selection)
	_navigation.hide()
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_text)
	_actions = HBoxContainer.new()
	column.add_child(_actions)
	var close_button := Button.new()
	close_button.text = "Close workstation"
	close_button.custom_minimum_size.y = 40
	close_button.pressed.connect(func() -> void: closed.emit())
	column.add_child(close_button)

func _plot_button(parent: Control, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(callback)
	parent.add_child(button)

func present(title: String, body: String, action := "", caption := "") -> void:
	_title.text = title
	_text.text = body
	_navigation.visible = title.begins_with("NAV-01")
	for child in _actions.get_children():
		_actions.remove_child(child)
		child.queue_free()
	if not action.is_empty():
		var button := Button.new()
		button.text = caption
		button.custom_minimum_size.y = 40
		button.pressed.connect(func() -> void: action_selected.emit(action))
		_actions.add_child(button)
	show()

func update_body(body: String) -> void:
	if _text.text != body:
		_text.text = body
