extends CanvasLayer
class_name UIManager

@onready var start_screen: StartScreen = $StartScreen
@onready var hud: HUDController = $HUD
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var results_screen: ResultsScreen = $ResultsScreen


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	show_menu()


func show_menu() -> void:
	start_screen.visible = true
	hud.visible = false
	pause_menu.visible = false
	results_screen.visible = false


func show_playing(track: int) -> void:
	start_screen.visible = false
	hud.visible = true
	pause_menu.visible = false
	results_screen.visible = false
	hud.reset_hud(track)


func show_paused(paused: bool) -> void:
	pause_menu.visible = paused


func show_results(outcome: Dictionary, rankings: Array) -> void:
	start_screen.visible = false
	hud.visible = false
	pause_menu.visible = false
	results_screen.visible = true
	results_screen.display_results(outcome, rankings)
