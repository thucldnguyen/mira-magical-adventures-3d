extends Node

signal caption_changed(text: String, speaker: String)

var _music_player: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _flight_hum_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_index: int = 0

var current_line := ""
var _dialogue_queue: Array[Dictionary] = []
var _is_speaking: bool = false
var _caption_timer: float = 0.0
var _hint_cooldowns: Dictionary = {}
var _music_duck_target: float = 1.0
var _music_duck_current: float = 1.0

const VOICE_MANIFEST := {
	"picnic_count": {"file":"res://assets/audio/vi/great.mp3", "speaker":"Cún", "text":"Con đếm giỏi quá!"},
	"picnic_thanks": {"file":"res://assets/audio/vi/rabbit.thanks.mp3", "speaker":"Thỏ Con", "text":"Cảm ơn Mira!"},
	"guide_white": {"file":"", "speaker":"Mira", "text":"Mình theo bạn bướm đến rừng nấm nhé!"},
	"guide_gray": {"file":"", "speaker":"Mira", "text":"Mình theo bạn bướm đến đồi hoa hướng dương nhé!"},
	"guide_golden": {"file":"", "speaker":"Mira", "text":"Mình theo bạn bướm qua cầu tìm Thỏ Vàng nhé!"},
	"intro_mother": {"file": "res://assets/audio/vi/mission.mp3", "speaker": "Mẹ Thỏ", "text": "Mira ơi, ba bạn thỏ con đi lạc mất rồi! Con giúp cô tìm các bạn nhé!"},
	"intro_mira": {"file": "res://assets/audio/vi/mira.yes.mp3", "speaker": "Mira", "text": "Dạ! Để con đi tìm các bạn!"},
	"discovery_white": {"file": "res://assets/audio/vi/rabbit.call0.mp3", "speaker": "Thỏ Trắng", "text": "Chào Mira! Mình là Thỏ Trắng! Bạn tới giúp mình với!"},
	"discovery_golden": {"file": "res://assets/audio/vi/rabbit.call1.mp3", "speaker": "Thỏ Vàng", "text": "Chào Mira! Mình là Thỏ Vàng! Bạn tới giúp mình với!"},
	"discovery_gray": {"file": "res://assets/audio/vi/rabbit.call2.mp3", "speaker": "Thỏ Xám", "text": "Chào Mira! Mình là Thỏ Xám! Bạn tới giúp mình với!"},
	"takeoff": {"file": "", "speaker": "Mira", "text": "Bay lên nào!"},
	"hammer": {"file": "res://assets/audio/vi/hammer.mp3", "speaker": "Mira", "text": "Búa sấm sét!"},
	"tree_detour": {"file": "", "speaker": "Bố", "text": "Mira ơi, mình đi vòng qua cái cây nhé!"},
	"rabbit_thanks": {"file": "res://assets/audio/vi/rabbit.lead.mp3", "speaker": "Thỏ Con", "text": "Cảm ơn Mira nhé! Mình cùng về nhà thôi!"},
	"mira_home": {"file": "res://assets/audio/vi/mira.home.mp3", "speaker": "Mira", "text": "Mình đưa bạn về với mẹ nhé!"},
	"home_1": {"file": "res://assets/audio/vi/home1.mp3", "speaker": "Bố", "text": "Một bạn thỏ đã về nhà rồi!"},
	"home_2": {"file": "res://assets/audio/vi/home2.mp3", "speaker": "Bố", "text": "Hai bạn thỏ đã về nhà rồi!"},
	"home_3": {"file": "res://assets/audio/vi/home3.mp3", "speaker": "Bố", "text": "Đủ ba bạn thỏ rồi! Hoan hô Mira!"},
	"mother_one": {"file": "res://assets/audio/vi/mother_rabbit.one.mp3", "speaker": "Mẹ Thỏ", "text": "Con yêu! Con về rồi! Cảm ơn Mira nhé!"},
	"mother_two": {"file": "res://assets/audio/vi/mother_rabbit.two.mp3", "speaker": "Mẹ Thỏ", "text": "Hai con yêu của mẹ! Cảm ơn Mira đã đưa các con về nhà!"},
	"mother_all": {"file": "res://assets/audio/vi/mother_rabbit.all.mp3", "speaker": "Mẹ Thỏ", "text": "Đủ cả ba con rồi! Mira thật dũng cảm và tốt bụng!"},
	"kind": {"file": "res://assets/audio/vi/kind.mp3", "speaker": "Bố", "text": "Mira thật dũng cảm và tốt bụng!"},
}

var _stream_cache: Dictionary = {}

func _ready() -> void:
	_setup_buses()
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	add_child(_music_player)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = "Ambience"
	add_child(_ambience_player)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.bus = "Voice"
	_voice_player.finished.connect(_on_voice_finished)
	add_child(_voice_player)

	_flight_hum_player = AudioStreamPlayer.new()
	_flight_hum_player.bus = "SFX"
	add_child(_flight_hum_player)

	for i in range(12):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_pool.append(p)

	apply_volumes()
	_preload_common_sfx()
	_start_background_audio()

func _preload_common_sfx() -> void:
	for nm in [
		"takeoff_whoosh", "flight_hum", "land_soft", "hammer_charge",
		"lightning_strike", "transform_sparkle", "rabbit_hop", "flower_bloom",
		"mushroom_chime", "stone_chime", "water_splash", "bird_chirp",
		"reunion_fanfare", "cheer", "footstep_snow_000",
		"impact_wood_light_000", "impact_wood_light_001", "impact_wood_medium_000",
		"impact_soft_medium_000", "impact_soft_heavy_000", "impact_soft_heavy_001"
	]:
		for ext in ["wav", "ogg", "mp3"]:
			var p := "res://assets/audio/sfx/%s.%s" % [nm, ext]
			if ResourceLoader.exists(p):
				_load_stream(p)
				break
	for entry in VOICE_MANIFEST.values():
		var f: String = entry.get("file", "")
		if not f.is_empty() and ResourceLoader.exists(f):
			_load_stream(f)

func _setup_buses() -> void:
	for bus_name in ["Music", "Voice", "SFX", "Ambience"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)

func apply_volumes() -> void:
	_set_bus_vol("Music", GameState.music_volume * _music_duck_current)
	_set_bus_vol("Voice", GameState.voice_volume)
	_set_bus_vol("SFX", GameState.sfx_volume)
	_set_bus_vol("Ambience", GameState.ambience_volume)

func _set_bus_vol(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	if linear <= 0.001:
		AudioServer.set_bus_mute(idx, true)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear))

func _load_stream(path: String) -> AudioStream:
	if path.is_empty():
		return null
	if _stream_cache.has(path):
		return _stream_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var st := load(path) as AudioStream
	if st:
		_stream_cache[path] = st
	return st

func _start_background_audio() -> void:
	# Play upbeat Rainbow Valley adventure soundtrack (falls back to picnic.mp3 if needed)
	var music := _load_stream("res://assets/audio/music/valley_adventure.mp3")
	if music == null:
		music = _load_stream("res://assets/audio/music/picnic.mp3")
	if music:
		if music is AudioStreamMP3:
			music.loop = true
		_music_player.stream = music
		_music_player.play()
	var amb := _load_stream("res://assets/audio/sfx/ambience_valley.wav")
	if amb:
		if amb is AudioStreamWAV:
			amb.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_ambience_player.stream = amb
		_ambience_player.play()

func _process(delta: float) -> void:
	# Smooth music ducking (stays warm & audible under dialogue!)
	_music_duck_target = 0.48 if _is_speaking else 1.0
	if absf(_music_duck_current - _music_duck_target) > 0.005:
		_music_duck_current = lerpf(_music_duck_current, _music_duck_target, clampf(delta * 6.0, 0.0, 1.0))
		_set_bus_vol("Music", GameState.music_volume * _music_duck_current)

	# Caption-only timer for lines without MP3 yet
	if _is_speaking and not _voice_player.playing:
		_caption_timer -= delta
		if _caption_timer <= 0.0:
			_on_voice_finished()

	# Tick hint cooldowns
	var to_erase: Array[String] = []
	for k in _hint_cooldowns.keys():
		_hint_cooldowns[k] = float(_hint_cooldowns[k]) - delta
		if _hint_cooldowns[k] <= 0.0:
			to_erase.append(k)
	for k in to_erase:
		_hint_cooldowns.erase(k)

func queue_dialogue(line_id: String, priority: int = 1, cooldown_sec: float = 0.0) -> void:
	if current_line == line_id or not VOICE_MANIFEST.has(line_id):
		return
	if cooldown_sec > 0.0 and _hint_cooldowns.has(line_id):
		return
	if cooldown_sec > 0.0:
		_hint_cooldowns[line_id] = cooldown_sec
	# Avoid duplicating same line already queued
	for item in _dialogue_queue:
		if item["id"] == line_id:
			return
	var entry: Dictionary = VOICE_MANIFEST[line_id].duplicate()
	entry["id"] = line_id
	entry["priority"] = priority
	_dialogue_queue.append(entry)
	_dialogue_queue.sort_custom(func(a, b): return int(a["priority"]) > int(b["priority"]))
	if not _is_speaking:
		_play_next_dialogue()

func _play_next_dialogue() -> void:
	current_line = ""
	if _dialogue_queue.is_empty():
		_is_speaking = false
		caption_changed.emit("", "")
		return
	var next_item: Dictionary = _dialogue_queue.pop_front()
	current_line = next_item["id"]
	_is_speaking = true
	caption_changed.emit(str(next_item["text"]), str(next_item["speaker"]))
	var stream := _load_stream(str(next_item["file"]))
	if stream:
		_voice_player.stream = stream
		_voice_player.play()
	else:
		# Graceful caption-only fallback with warm chime
		play_sfx("flower_bloom", 0.35, 1.1)
		_caption_timer = clampf(1.4 + float(str(next_item["text"]).length()) * 0.04, 1.8, 3.6)

func _on_voice_finished() -> void:
	_is_speaking = false
	_play_next_dialogue()

func cancel_line(id: String) -> void:
	for item in _dialogue_queue.duplicate():
		if item.id == id:
			_dialogue_queue.erase(item)
	if current_line == id:
		_voice_player.stop()
		_play_next_dialogue()

func clear_dialogue_queue() -> void:
	current_line = ""
	_caption_timer = 0.0
	_dialogue_queue.clear()
	_voice_player.stop()
	_is_speaking = false
	caption_changed.emit("", "")

func play_sfx(sfx_name: String, volume_scale: float = 1.0, pitch: float = 1.0) -> void:
	var candidates := [
		"res://assets/audio/sfx/%s.wav" % sfx_name,
		"res://assets/audio/sfx/%s.ogg" % sfx_name,
		"res://assets/audio/sfx/%s.mp3" % sfx_name,
	]
	var stream: AudioStream = null
	for c in candidates:
		stream = _load_stream(c)
		if stream:
			break
	if not stream:
		return
	var p := _sfx_pool[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_pool.size()
	p.stream = stream
	p.volume_db = linear_to_db(clampf(volume_scale, 0.05, 1.5))
	p.pitch_scale = clampf(pitch, 0.5, 2.0)
	p.play()

func set_flight_hum(active: bool) -> void:
	if active:
		if not _flight_hum_player.playing:
			var st := _load_stream("res://assets/audio/sfx/flight_hum.wav")
			if st:
				if st is AudioStreamWAV:
					st.loop_mode = AudioStreamWAV.LOOP_FORWARD
				_flight_hum_player.stream = st
				_flight_hum_player.volume_db = -10.0
				_flight_hum_player.play()
	else:
		if _flight_hum_player.playing:
			_flight_hum_player.stop()
