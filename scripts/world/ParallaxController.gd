extends Node2D
class_name ParallaxController

# Reference to the camera for smooth parallax without shake
@export var camera_path: NodePath
var camera: Camera2D = null

# Store parallax layers with their scroll scales
var parallax_layers: Array[Dictionary] = []

func _ready() -> void:
	# Find camera
	if camera_path:
		camera = get_node_or_null(camera_path)
	
	if not camera:
		camera = get_viewport().get_camera_2d()
	
	# Collect all Parallax2D children recursively
	_collect_parallax_layers(self)

func _collect_parallax_layers(node: Node) -> void:
	for child in node.get_children():
		if child is Parallax2D:
			var layer_data = {
				"node": child,
				"scroll_scale": child.scroll_scale,
				"base_offset": child.scroll_offset
			}
			parallax_layers.append(layer_data)
			# Enable automatic camera following so Parallax2D handles it correctly
			child.ignore_camera_scroll = false
		_collect_parallax_layers(child)

func _process(_delta: float) -> void:
	# Parallax2D nodes handle scrolling automatically with ignore_camera_scroll = false
	# Camera shake only affects offset, not global_position, so no shake in background
	pass
