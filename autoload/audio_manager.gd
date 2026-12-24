extends Node

## Centralized audio engine managing Music, Engine, Tire Screech, Nitro, and SFX buses.

var _music_player: AudioStreamPlayer
var _engine_player: AudioStreamPlayer
var _screech_player: AudioStreamPlayer
var _nitro_player: AudioStreamPlayer
var _sfx_players: Dictionary[String, AudioStreamPlayer] = {}

var _engine_active := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_players()
	apply_volumes()
	if not GameState.settings_changed.is_connected(apply_volumes):
		GameState.settings_changed.connect(apply_volumes)


func _setup_players() -> void:
	_music_player = _create_player("MusicPlayer", "Music", "res://assets/audio/music_loop.wav", true)
	_engine_player = _create_player("EnginePlayer", "Engine", "res://assets/audio/engine_loop.wav", true)
	_screech_player = _create_player("ScreechPlayer", "SFX", "res://assets/audio/tire_screech.wav", true)
	_nitro_player = _create_player("NitroPlayer", "SFX", "res://assets/audio/nitro_loop.wav", true)

	_sfx_players["crash"] = _create_player("CrashSFX", "SFX", "res://assets/audio/crash.wav", false, 3)
	_sfx_players["near_miss"] = _create_player("NearMissSFX", "SFX", "res://assets/audio/near_miss.wav", false, 4)
	_sfx_players["countdown_beep"] = _create_player("BeepSFX", "UI", "res://assets/audio/countdown_beep.wav", false, 2)
	_sfx_players["countdown_go"] = _create_player("GoSFX", "UI", "res://assets/audio/countdown_go.wav", false, 2)
	_sfx_players["lap_chime"] = _create_player("LapSFX", "UI", "res://assets/audio/lap_chime.wav", false, 2)
	_sfx_players["ui_click"] = _create_player("ClickSFX", "UI", "res://assets/audio/ui_click.wav", false, 4)

	_engine_player.volume_db = -30.0
	_screech_player.volume_db = -60.0
	_nitro_player.volume_db = -60.0


func _create_player(
	node_name: String,
	bus_name: String,
	stream_path: String,
	loop: bool,
	polyphony: int = 1
) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = bus_name
	p.max_polyphony = polyphony
	var res := load(stream_path)
	if res is AudioStreamWAV:
		var wav := (res as AudioStreamWAV).duplicate() as AudioStreamWAV
		if loop:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			var bytes_per_sample := 2
			if wav.stereo:
				bytes_per_sample *= 2
			wav.loop_end = int(wav.data.size() / bytes_per_sample)
		else:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
		p.stream = wav
	add_child(p)
	return p


func apply_volumes() -> void:
	set_bus_volume(&"Master", float(SaveManager.get_setting("master_volume", 0.9)))
	set_bus_volume(&"Music", float(SaveManager.get_setting("music_volume", 0.65)))
	set_bus_volume(&"SFX", float(SaveManager.get_setting("sfx_volume", 0.85)))


func set_bus_volume(bus_name: StringName, slider01: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var gain := clampf(slider01, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, gain <= 0.001)
	if gain > 0.001:
		AudioServer.set_bus_volume_linear(idx, gain * gain)


func start_music() -> void:
	if _music_player and not _music_player.playing and _music_player.stream != null:
		_music_player.volume_db = -6.0
		_music_player.play()


func set_music_intensity(racing: bool) -> void:
	if _music_player == null:
		return
	start_music()
	var target_db := -2.0 if racing else -7.5
	var tw := create_tween()
	tw.tween_property(_music_player, "volume_db", target_db, 0.5)


func start_engine() -> void:
	_engine_active = true
	if _engine_player and not _engine_player.playing:
		_engine_player.play()
	if _screech_player and not _screech_player.playing:
		_screech_player.play()
	if _nitro_player and not _nitro_player.playing:
		_nitro_player.play()


func stop_engine() -> void:
	_engine_active = false
	if _engine_player:
		_engine_player.stop()
	if _screech_player:
		_screech_player.stop()
	if _nitro_player:
		_nitro_player.stop()


func update_car_audio(rpm_ratio: float, throttle: float, slip: float, nitro_active: bool) -> void:
	if not _engine_active:
		return
	var r := clampf(rpm_ratio, 0.0, 1.25)
	_engine_player.pitch_scale = lerpf(0.68, 2.35, r)
	var eng_lin := clampf(0.28 + throttle * 0.45 + r * 0.25, 0.22, 0.95)
	_engine_player.volume_db = linear_to_db(eng_lin)

	var scr_lin := clampf((slip - 0.18) * 0.95, 0.0, 0.62)
	_screech_player.volume_db = linear_to_db(scr_lin) if scr_lin > 0.02 else -60.0
	_screech_player.pitch_scale = lerpf(0.92, 1.28, clampf(slip, 0.0, 1.0))

	var nit_lin := 0.58 if nitro_active else 0.0
	var cur_nit := db_to_linear(_nitro_player.volume_db) if _nitro_player.volume_db > -50.0 else 0.0
	var smoothed_nit := lerpf(cur_nit, nit_lin, 0.22)
	_nitro_player.volume_db = linear_to_db(smoothed_nit) if smoothed_nit > 0.02 else -60.0
	_nitro_player.pitch_scale = lerpf(0.95, 1.35, r)


func play_sfx(sfx_name: String, pitch_jitter: float = 0.04) -> void:
	if not _sfx_players.has(sfx_name):
		return
	var p: AudioStreamPlayer = _sfx_players[sfx_name]
	if p.stream == null:
		return
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p.play()
