extends Node

# Dictionary to store preloaded audio streams
var sounds = {
	"dash_left": preload("res://assets/sfx/dash_left.wav"),
	"dash_right": preload("res://assets/sfx/dash_right.wav"),
	"death": preload("res://assets/sfx/death.wav"),
	"jump": preload("res://assets/sfx/jump.wav"),
	"jump_wall_left": preload("res://assets/sfx/jump_wall_left.wav"),
	"jump_wall_right": preload("res://assets/sfx/jump_wall_right.wav"),
	"land_01": preload("res://assets/sfx/land_01.wav"),
	"land_02": preload("res://assets/sfx/land_02.wav"),
	"land_03": preload("res://assets/sfx/land_03.wav"),
	"land_04": preload("res://assets/sfx/land_04.wav"),
	"land_05": preload("res://assets/sfx/land_05.wav"),
	"land_platform_01": preload("res://assets/sfx/land_platform_01.wav"),
	"land_platform_02": preload("res://assets/sfx/land_platform_02.wav"),
	"land_platform_03": preload("res://assets/sfx/land_platform_03.wav"),
	"land_platform_04": preload("res://assets/sfx/land_platform_04.wav"),
	"land_platform_05": preload("res://assets/sfx/land_platform_05.wav"),
	"land_00_asphalt_01": preload("res://assets/sfx/land_00_asphalt_01.wav"),
	"land_00_asphalt_02": preload("res://assets/sfx/land_00_asphalt_02.wav"),
	"land_00_asphalt_03": preload("res://assets/sfx/land_00_asphalt_03.wav"),
	"land_00_asphalt_04": preload("res://assets/sfx/land_00_asphalt_04.wav"),
	"land_00_asphalt_05": preload("res://assets/sfx/land_00_asphalt_05.wav"),
	"predeath": preload("res://assets/sfx/predeath.wav"),
	"revive": preload("res://assets/sfx/revive.wav"),
	"refill_01": preload("res://assets/sfx/refill_01.ogg"),
	"refill_02": preload("res://assets/sfx/refill_02.ogg"),
	"refill_03": preload("res://assets/sfx/refill_03.ogg"),
	"refill_04": preload("res://assets/sfx/refill_04.ogg"),
	"refill_05": preload("res://assets/sfx/refill_05.ogg"),
	"refill_06": preload("res://assets/sfx/refill_06.ogg"),
	"refill_07": preload("res://assets/sfx/refill_07.ogg")
}
var music_tracks = {
	"mainmenu": preload("res://assets/music/mainmenu.ogg"),
	"one": preload("res://assets/music/one.ogg"),
	"two": preload("res://assets/music/two.ogg"),
	"three": preload("res://assets/music/three.ogg"),
	"difficult": preload("res://assets/music/difficult.ogg")
}

# Pools for audio players to handle multiple sounds at once
var pool_size = 12
var pool = []
var next_player = 0

var music_player_a: AudioStreamPlayer
var music_player_b: AudioStreamPlayer
var use_player_a = true
var music_fade_tween: Tween

@export var base_volume_db: float = 2
@export var music_volume_db: float = 2
@export var music_fade_out_time: float = 2.5
@export var music_fade_in_time: float = 5

func _ready():
	# Setup AudioStreamPlayer pool
	for i in range(pool_size):
		var p = AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)

	# Setup dedicated BGM players (for crossfades)
	music_player_a = AudioStreamPlayer.new()
	music_player_a.volume_db = music_volume_db
	add_child(music_player_a)
	music_player_b = AudioStreamPlayer.new()
	music_player_b.volume_db = music_volume_db
	add_child(music_player_b)

func play_sfx(sound_name: String, pitch_scale: float = 1.0, volume_offset: float = 0.0):
	if !sounds.has(sound_name):
		push_warning("Sound not found: " + sound_name)
		return
	
	var player = pool[next_player]
	player.stream = sounds[sound_name]
	player.pitch_scale = pitch_scale
	player.volume_db = base_volume_db + volume_offset
	player.play()
	
	next_player = (next_player + 1) % pool_size

func play_random_sfx(sound_names: Array, volume_offset: float = 0.0):
	if sound_names.is_empty(): return
	var sound_name = sound_names[randi() % sound_names.size()]
	play_sfx(sound_name, 1.0, volume_offset)

func play_sfx_with_pitch(sound_name: String, pitch_min: float = 0.9, pitch_max: float = 1.1, volume_offset: float = 0.0):
	var pitch = randf_range(pitch_min, pitch_max)
	play_sfx(sound_name, pitch, volume_offset)

func play_bgm(track_name: String, restart: bool = false) -> void:
	if !music_tracks.has(track_name):
		push_warning("Music not found: " + track_name)
		return
	var current_player = music_player_a if use_player_a else music_player_b
	var next_player = music_player_b if use_player_a else music_player_a
	if current_player.playing and current_player.stream == music_tracks[track_name] and !restart:
		return

	next_player.stream = music_tracks[track_name]
	if next_player.stream is AudioStreamWAV:
		var wav_stream := next_player.stream as AudioStreamWAV
		wav_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav_stream.loop_begin = 0
		wav_stream.loop_end = wav_stream.get_length()
	elif next_player.stream is AudioStreamOggVorbis:
		var ogg_stream := next_player.stream as AudioStreamOggVorbis
		ogg_stream.loop = true

	if music_fade_tween:
		music_fade_tween.kill()
	
	# Fade out current and fade in next
	if current_player.playing:
		music_fade_tween = create_tween()
		music_fade_tween.tween_property(current_player, "volume_db", -80.0, music_fade_out_time)
		music_fade_tween.parallel().tween_property(next_player, "volume_db", music_volume_db, music_fade_in_time)
		next_player.volume_db = -80.0
		next_player.play()
		music_fade_tween.finished.connect(func():
			current_player.stop()
		)
	else:
		next_player.volume_db = music_volume_db
		next_player.play()

	use_player_a = !use_player_a

func stop_bgm() -> void:
	if music_fade_tween:
		music_fade_tween.kill()
	if music_player_a:
		music_player_a.stop()
	if music_player_b:
		music_player_b.stop()
