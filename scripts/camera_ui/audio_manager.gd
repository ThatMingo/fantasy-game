class_name AudioManager
extends Node
## Procedural cozy retro-fantasy synthesizer for zone music, soft ambient layers,
## and restrained combat/interaction SFX bursts. Safe in headless/dummy runs.

const SAMPLE_RATE: float = 22050.0
const BUFFER_LENGTH_SEC: float = 0.25

# Main Zone: warm C-major / Lydian lute arpeggio + gentle singing flute melody
const MAIN_ARPEGGIO_HZ: Array[float] = [
	261.63, 329.63, 392.00, 493.88, 392.00, 329.63,
	220.00, 261.63, 329.63, 392.00, 329.63, 261.63,
	174.61, 220.00, 261.63, 329.63, 261.63, 220.00,
	196.00, 246.94, 293.66, 392.00, 293.66, 246.94,
]
const MAIN_MELODY_HZ: Array[float] = [
	523.25, 0.0, 587.33, 659.25, 783.99, 0.0, 659.25, 587.33,
	523.25, 0.0, 440.00, 523.25, 659.25, 587.33, 493.88, 0.0,
	523.25, 659.25, 783.99, 0.0, 880.00, 783.99, 659.25, 0.0,
	587.33, 659.25, 523.25, 0.0, 493.88, 440.00, 392.00, 0.0,
]

# Sunlit Meadow: adventurous/mysterious D-Dorian motif
const MEADOW_ARPEGGIO_HZ: Array[float] = [
	293.66, 349.23, 440.00, 523.25, 440.00, 349.23,
	233.08, 293.66, 349.23, 440.00, 349.23, 293.66,
	261.63, 329.63, 392.00, 523.25, 392.00, 329.63,
	220.00, 261.63, 329.63, 440.00, 329.63, 261.63,
]
const MEADOW_MELODY_HZ: Array[float] = [
	587.33, 0.0, 698.46, 659.25, 523.25, 0.0, 440.00, 523.25,
	587.33, 0.0, 523.25, 440.00, 392.00, 0.0, 440.00, 0.0,
	659.25, 0.0, 698.46, 783.99, 659.25, 587.33, 523.25, 0.0,
	440.00, 523.25, 587.33, 0.0, 523.25, 440.00, 293.66, 0.0,
]

const SFX_POOL_SIZE: int = 4

var _is_headless: bool = false
var _current_zone: Terms.ZoneId = Terms.ZoneId.MAIN_ZONE

var _music_player: AudioStreamPlayer
var _music_playback: AudioStreamGeneratorPlayback
var _ambience_player: AudioStreamPlayer
var _ambience_playback: AudioStreamGeneratorPlayback
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_waves: Dictionary = {}
var _sfx_cursor: int = 0

var _arp_phase: float = 0.0
var _melody_phase: float = 0.0
var _bass_phase: float = 0.0
var _music_time: float = 0.0
var _ambience_lp: float = 0.0
var _ambience_phase: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 42077


func _ready() -> void:
	_is_headless = (DisplayServer.get_name() == "headless") or (AudioServer.get_driver_name() == "Dummy")
	if not _is_headless:
		_setup_audio_players()
		_build_sfx_bank()
	_connect_signals()
	_sync_volumes()


func _exit_tree() -> void:
	_disconnect_signals()


func _process(delta: float) -> void:
	if _is_headless:
		return
	_fill_music_buffer(delta)
	_fill_ambience_buffer(delta)


func is_headless_audio_disabled() -> bool:
	return _is_headless


func get_current_zone() -> Terms.ZoneId:
	return _current_zone


func set_zone(zone_id: Terms.ZoneId) -> void:
	_current_zone = zone_id


func _connect_signals() -> void:
	if not EventBus.player_zone_changed.is_connected(_on_player_zone_changed):
		EventBus.player_zone_changed.connect(_on_player_zone_changed)
	if not EventBus.sfx_requested.is_connected(_on_sfx_requested):
		EventBus.sfx_requested.connect(_on_sfx_requested)
	if not EventBus.character_leveled_up.is_connected(_on_character_leveled_up):
		EventBus.character_leveled_up.connect(_on_character_leveled_up)
	if not EventBus.quest_updated.is_connected(_on_quest_updated):
		EventBus.quest_updated.connect(_on_quest_updated)
	if not EventBus.crafting_completed.is_connected(_on_crafting_completed):
		EventBus.crafting_completed.connect(_on_crafting_completed)
	if not SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.connect(_on_settings_changed)


func _disconnect_signals() -> void:
	if EventBus.player_zone_changed.is_connected(_on_player_zone_changed):
		EventBus.player_zone_changed.disconnect(_on_player_zone_changed)
	if EventBus.sfx_requested.is_connected(_on_sfx_requested):
		EventBus.sfx_requested.disconnect(_on_sfx_requested)
	if EventBus.character_leveled_up.is_connected(_on_character_leveled_up):
		EventBus.character_leveled_up.disconnect(_on_character_leveled_up)
	if EventBus.quest_updated.is_connected(_on_quest_updated):
		EventBus.quest_updated.disconnect(_on_quest_updated)
	if EventBus.crafting_completed.is_connected(_on_crafting_completed):
		EventBus.crafting_completed.disconnect(_on_crafting_completed)
	if SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.disconnect(_on_settings_changed)


func _setup_audio_players() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	var music_gen: AudioStreamGenerator = AudioStreamGenerator.new()
	music_gen.mix_rate = SAMPLE_RATE
	music_gen.buffer_length = BUFFER_LENGTH_SEC
	_music_player.stream = music_gen
	add_child(_music_player)
	_music_player.play()
	_music_playback = _music_player.get_stream_playback() as AudioStreamGeneratorPlayback

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.name = "AmbiencePlayer"
	var amb_gen: AudioStreamGenerator = AudioStreamGenerator.new()
	amb_gen.mix_rate = SAMPLE_RATE
	amb_gen.buffer_length = BUFFER_LENGTH_SEC
	_ambience_player.stream = amb_gen
	add_child(_ambience_player)
	_ambience_player.play()
	_ambience_playback = _ambience_player.get_stream_playback() as AudioStreamGeneratorPlayback

	_sfx_players.clear()
	for i: int in range(SFX_POOL_SIZE):
		var sp: AudioStreamPlayer = AudioStreamPlayer.new()
		sp.name = "SFXPlayer_%d" % i
		add_child(sp)
		_sfx_players.append(sp)


func _sync_volumes() -> void:
	if _is_headless:
		return
	var music_vol: float = SettingsManager.get_effective_music_volume()
	var amb_vol: float = SettingsManager.get_effective_ambience_volume() * 0.18
	var sfx_vol: float = SettingsManager.get_effective_sfx_volume() * 0.85

	if _music_player != null:
		_music_player.volume_db = _linear_to_safe_db(music_vol)
	if _ambience_player != null:
		_ambience_player.volume_db = _linear_to_safe_db(amb_vol)
	for sp: AudioStreamPlayer in _sfx_players:
		sp.volume_db = _linear_to_safe_db(sfx_vol)


func _linear_to_safe_db(linear: float) -> float:
	if linear <= 0.001:
		return -80.0
	return linear_to_db(clampf(linear, 0.001, 1.0))


func _fill_music_buffer(_delta: float) -> void:
	if _music_playback == null:
		return
	var frames_avail: int = _music_playback.get_frames_available()
	if frames_avail <= 0:
		return

	var arp_table: Array[float] = MAIN_ARPEGGIO_HZ if _current_zone == Terms.ZoneId.MAIN_ZONE else MEADOW_ARPEGGIO_HZ
	var mel_table: Array[float] = MAIN_MELODY_HZ if _current_zone == Terms.ZoneId.MAIN_ZONE else MEADOW_MELODY_HZ
	var arp_step_sec: float = 0.30 if _current_zone == Terms.ZoneId.MAIN_ZONE else 0.26
	var mel_step_sec: float = arp_step_sec * 1.5
	var dt: float = 1.0 / SAMPLE_RATE

	var buffer: PackedVector2Array = PackedVector2Array()
	buffer.resize(frames_avail)

	for i: int in range(frames_avail):
		var arp_idx: int = int(floor(_music_time / arp_step_sec)) % arp_table.size()
		var arp_local_t: float = fmod(_music_time, arp_step_sec) / arp_step_sec
		var arp_freq: float = arp_table[arp_idx]
		var arp_env: float = sin(minf(1.0, arp_local_t * 8.0) * PI * 0.5) * exp(-3.4 * arp_local_t)

		_arp_phase = fmod(_arp_phase + arp_freq * dt, 1.0)
		var tri: float = 1.0 - 4.0 * absf(_arp_phase - 0.5)
		var arp_sample: float = (tri * 0.65 + sin(_arp_phase * TAU * 2.0) * 0.12) * arp_env * 0.24

		var mel_idx: int = int(floor(_music_time / mel_step_sec)) % mel_table.size()
		var mel_local_t: float = fmod(_music_time, mel_step_sec) / mel_step_sec
		var mel_freq: float = mel_table[mel_idx]
		var mel_sample: float = 0.0
		if mel_freq > 0.0:
			var vib: float = sin(_music_time * 5.2 * TAU) * 0.004
			_melody_phase = fmod(_melody_phase + mel_freq * (1.0 + vib) * dt, 1.0)
			var mel_env: float = sin(minf(1.0, mel_local_t * 5.0) * PI * 0.5) * (1.0 - mel_local_t * 0.55)
			mel_sample = (sin(_melody_phase * TAU) * 0.8 + sin(_melody_phase * TAU * 2.0) * 0.14) * mel_env * 0.16

		# Warm soft root bass
		var bass_freq: float = arp_table[int(floor(float(arp_idx) / 6.0)) * 6] * 0.5
		_bass_phase = fmod(_bass_phase + bass_freq * dt, 1.0)
		var bass_sample: float = sin(_bass_phase * TAU) * 0.11

		var mix: float = clampf(arp_sample + mel_sample + bass_sample, -0.85, 0.85)
		buffer[i] = Vector2(mix, mix)
		_music_time += dt

	_music_playback.push_buffer(buffer)


func _fill_ambience_buffer(_delta: float) -> void:
	if _ambience_playback == null:
		return
	var frames_avail: int = _ambience_playback.get_frames_available()
	if frames_avail <= 0:
		return

	var dt: float = 1.0 / SAMPLE_RATE
	var is_meadow: bool = (_current_zone == Terms.ZoneId.SUNLIT_MEADOW)
	var buffer: PackedVector2Array = PackedVector2Array()
	buffer.resize(frames_avail)

	for i: int in range(frames_avail):
		var noise: float = _rng.randf_range(-1.0, 1.0)
		_ambience_lp = lerpf(_ambience_lp, noise, 0.035 if is_meadow else 0.05)
		_ambience_phase = fmod(_ambience_phase + 0.18 * dt, 1.0)
		var breeze_swell: float = 0.55 + 0.45 * sin(_ambience_phase * TAU)
		var s: float = _ambience_lp * breeze_swell * 0.25
		buffer[i] = Vector2(s, s)

	_ambience_playback.push_buffer(buffer)


func _build_sfx_bank() -> void:
	_sfx_waves["sword_swing"] = _synth_sweep(0.14, 340.0, 150.0, 0.36, 0.22)
	_sfx_waves["heavy_swing"] = _synth_sweep(0.24, 240.0, 82.0, 0.48, 0.32)
	_sfx_waves["bow_shoot"] = _synth_sweep(0.12, 540.0, 290.0, 0.32, 0.14)
	_sfx_waves["magic_cast"] = _synth_sweep(0.18, 420.0, 760.0, 0.32, 0.08)
	_sfx_waves["ability_cast"] = _synth_arpeggio(0.24, [440.0, 587.33, 783.99], 0.38)
	_sfx_waves["hit"] = _synth_sweep(0.11, 210.0, 82.0, 0.45, 0.30)
	_sfx_waves["enemy_hit"] = _synth_sweep(0.12, 185.0, 74.0, 0.42, 0.28)
	_sfx_waves["enemy_defeat"] = _synth_arpeggio(0.26, [392.0, 523.25, 659.25], 0.40)
	_sfx_waves["enemy_windup"] = _synth_sweep(0.22, 220.0, 360.0, 0.22, 0.05)
	_sfx_waves["crit"] = _synth_chord(0.24, [523.25, 783.99, 1046.50], 0.48)
	_sfx_waves["block"] = _synth_sweep(0.09, 320.0, 180.0, 0.38, 0.38)
	_sfx_waves["parry"] = _synth_chord(0.22, [880.0, 1318.5, 1760.0], 0.44)
	_sfx_waves["dodge"] = _synth_sweep(0.13, 240.0, 420.0, 0.28, 0.18)
	_sfx_waves["potion"] = _synth_arpeggio(0.32, [440.0, 554.37, 659.25, 880.0], 0.36)
	_sfx_waves["synergy"] = _synth_arpeggio(0.45, [392.0, 523.25, 659.25, 783.99, 1046.5], 0.46)
	_sfx_waves["revive"] = _synth_arpeggio(0.40, [329.63, 440.0, 554.37, 659.25], 0.42)
	_sfx_waves["chest"] = _synth_arpeggio(0.38, [523.25, 659.25, 783.99, 1046.5], 0.42)
	_sfx_waves["level_up"] = _synth_arpeggio(0.55, [523.25, 659.25, 783.99, 987.77, 1046.5], 0.46)
	_sfx_waves["quest_complete"] = _synth_arpeggio(0.58, [392.00, 493.88, 587.33, 783.99, 987.77], 0.46)
	_sfx_waves["craft"] = _synth_arpeggio(0.30, [587.33, 880.0, 1174.66], 0.36)
	_sfx_waves["ui_nav"] = _synth_sweep(0.045, 520.0, 620.0, 0.18, 0.04)
	_sfx_waves["ui_confirm"] = _synth_arpeggio(0.11, [523.25, 783.99], 0.26)
	_sfx_waves["ui_cancel"] = _synth_arpeggio(0.10, [440.0, 329.63], 0.22)


func _synth_sweep(duration: float, start_hz: float, end_hz: float, amp: float, noise_mix: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(maxi(1, count))
		var freq: float = lerpf(start_hz, end_hz, t)
		phase = fmod(phase + freq / SAMPLE_RATE, 1.0)
		var env: float = sin(minf(1.0, t * 10.0) * PI * 0.5) * exp(-4.8 * t)
		var tone: float = sin(phase * TAU) * (1.0 - noise_mix) + _rng.randf_range(-1.0, 1.0) * noise_mix
		var sample_i16: int = clampi(int(tone * env * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, sample_i16)
	return _wrap_wav(data)


func _synth_chord(duration: float, freqs: Array[float], amp: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	for i: int in range(count):
		var t: float = float(i) / float(maxi(1, count))
		var env: float = sin(minf(1.0, t * 12.0) * PI * 0.5) * exp(-5.0 * t)
		var sum_val: float = 0.0
		var sec: float = float(i) / SAMPLE_RATE
		for f: float in freqs:
			sum_val += sin(sec * f * TAU)
		sum_val /= float(maxi(1, freqs.size()))
		var sample_i16: int = clampi(int(sum_val * env * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, sample_i16)
	return _wrap_wav(data)


func _synth_arpeggio(duration: float, freqs: Array[float], amp: float) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	var note_count: int = maxi(1, freqs.size())
	for i: int in range(count):
		var t: float = float(i) / float(maxi(1, count))
		var idx: int = mini(note_count - 1, int(t * float(note_count)))
		var local_t: float = fmod(t * float(note_count), 1.0)
		var freq: float = freqs[idx]
		var env: float = sin(minf(1.0, local_t * 8.0) * PI * 0.5) * (1.0 - local_t * 0.6) * (1.0 - t * 0.35)
		var sec: float = float(i) / SAMPLE_RATE
		var val: float = sin(sec * freq * TAU) * 0.8 + sin(sec * freq * 2.0 * TAU) * 0.2
		var sample_i16: int = clampi(int(val * env * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, sample_i16)
	return _wrap_wav(data)


func _wrap_wav(pcm_data: PackedByteArray) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(SAMPLE_RATE)
	wav.stereo = false
	wav.data = pcm_data
	return wav


func play_sfx(sfx_id: String, _world_pos: Vector3 = Vector3.ZERO) -> void:
	if _is_headless or _sfx_players.is_empty():
		return
	var key: String = sfx_id
	if not _sfx_waves.has(key):
		key = "hit"
	var wav: AudioStreamWAV = _sfx_waves[key] as AudioStreamWAV
	if wav == null:
		return
	var player: AudioStreamPlayer = _sfx_players[_sfx_cursor % _sfx_players.size()]
	_sfx_cursor += 1
	player.stream = wav
	if key in ["sword_swing", "heavy_swing", "bow_shoot", "magic_cast", "hit", "enemy_hit", "block"]:
		player.pitch_scale = _rng.randf_range(0.94, 1.06)
	else:
		player.pitch_scale = 1.0
	player.play()


func _on_player_zone_changed(_player_id: int, zone_id: Terms.ZoneId, _subzone_id: Terms.SubzoneId) -> void:
	set_zone(zone_id)


func _on_sfx_requested(sfx_id: String, world_position: Vector3) -> void:
	play_sfx(sfx_id, world_position)


func _on_character_leveled_up(_player_id: int, _new_level: int, _unspent_stat_points: int) -> void:
	play_sfx("level_up")


func _on_quest_updated(_quest_id: String, status: String, _progress: int, _target: int) -> void:
	if status == "completed":
		play_sfx("quest_complete")


func _on_crafting_completed(_player_id: int, _recipe_id: String, _item_data: Dictionary) -> void:
	play_sfx("craft")


func _on_settings_changed() -> void:
	_sync_volumes()
