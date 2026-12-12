extends Node
## Music + shared sound effects. Creates "Music" and "SFX" buses in code.
## In-game music gets muffled (low-pass) as oxygen drops.

const TRACKS := {
	"lobby": preload("res://assets/audio/music_lobby.wav"),
	"ambient": preload("res://assets/audio/music_ambient.wav"),
}
const SFX := {
	"chop": preload("res://assets/audio/sfx_chop.wav"),
	"fell": preload("res://assets/audio/sfx_fell.wav"),
	"coin": preload("res://assets/audio/sfx_coin.wav"),
	"breath": preload("res://assets/audio/sfx_breath.wav"),
	"pop": preload("res://assets/audio/sfx_pop.wav"),
	"quest": preload("res://assets/audio/sfx_quest.wav"),
}

var _player: AudioStreamPlayer
var _current := ""
var _lowpass: AudioEffectLowPassFilter
var _music_bus := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_bus = _make_bus("Music")
	var sfx_bus := _make_bus("SFX")
	AudioServer.set_bus_volume_db(sfx_bus, -6.0)
	_lowpass = AudioEffectLowPassFilter.new()
	_lowpass.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(_music_bus, _lowpass)
	_player = AudioStreamPlayer.new()
	_player.bus = "Music"
	add_child(_player)
	_player.finished.connect(func() -> void: _player.play())
	Settings.changed.connect(_apply_volume)
	_apply_volume()


func _make_bus(bus_name: String) -> int:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")
	return idx


func _apply_volume() -> void:
	AudioServer.set_bus_volume_db(_music_bus, linear_to_db(maxf(Settings.music_volume, 0.0001)) - 4.0)


func play(track: String) -> void:
	if track == _current:
		return
	_current = track
	_player.stream = TRACKS[track]
	_player.play()


## 1.0 = clean air, 0.0 = toxic. Lowers the music's cutoff so it sounds muffled.
func set_air_quality(q: float) -> void:
	_lowpass.cutoff_hz = lerpf(500.0, 20000.0, clampf(q, 0.0, 1.0) ** 2)


func sfx(sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = SFX[sound]
	p.bus = "SFX"
	p.volume_db = volume_db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func sfx_at(sound: String, pos: Vector3, parent: Node, volume_db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = SFX[sound]
	p.bus = "SFX"
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.unit_size = 6.0
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
