extends Node

const POOL_SIZE := 8
const AUDIO_DIR := "res://assets/audio/"

const CLIP_FILES := {
	"pickup_book": "pickup_book.wav",
	"carry_full": "carry_full.wav",
	"deposit_books": "deposit_books.wav",
	"page_flip": "page_flip.wav",
	"knowledge_gain": "knowledge_gain.wav",
	"match_start": "match_start.wav",
	"countdown_tick": "countdown_tick.wav",
	"exam_pass": "exam_pass.wav",
	"exam_fail": "exam_fail.wav",
	"ui_click": "ui_click.wav",
	"bonk_swing": "bonk_swing.wav",
	"bonk_hit": "bonk_hit.wav",
	"steal_book": "steal_book.wav",
	"stun_daze": "stun_daze.wav",
	"book_spill": "book_spill.wav",
	"prop_clatter": "prop_clatter.wav",
}

var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _streams: Dictionary = {}
var muted: bool = false
var master_volume_linear: float = 0.85


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_players.append(player)
	reload_clips()


func reload_clips() -> void:
	_streams.clear()
	for key in CLIP_FILES:
		var path := AUDIO_DIR + String(CLIP_FILES[key])
		if ResourceLoader.exists(path):
			_streams[key] = load(path)


func play_sfx(clip_name: String, pitch_jitter: float = 0.04, volume_db_offset: float = 0.0) -> void:
	if muted:
		return
	var stream: AudioStream = _streams.get(clip_name, null)
	if stream == null:
		return
	var player := _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % _players.size()
	player.stream = stream
	player.volume_db = linear_to_db(maxf(master_volume_linear, 0.001)) + volume_db_offset
	if pitch_jitter > 0.0:
		player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	else:
		player.pitch_scale = 1.0
	player.play()


func set_muted(value: bool) -> void:
	muted = value


func stop_all() -> void:
	for player in _players:
		player.stop()
		player.stream = null


func _exit_tree() -> void:
	stop_all()
	_streams.clear()
