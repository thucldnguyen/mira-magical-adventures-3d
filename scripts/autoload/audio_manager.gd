extends Node

signal caption_changed(text: String, speaker: String)
signal speaking_changed(is_speaking: bool, line_id: String)

var boot_muted := false
var _music_player: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _flight_hum_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_index: int = 0

var current_line := ""
var last_requested_line := ""
var last_cue_had_audio: bool = false
var missing_audio_cues: Array[String] = []
var total_dialogue_requests: int = 0
var _dialogue_queue: Array[Dictionary] = []
var _is_speaking: bool = false
var _caption_timer: float = 0.0
var _hint_cooldowns: Dictionary = {}
var _music_duck_target: float = 1.0
var _music_duck_current: float = 1.0

const VOICE_MANIFEST := {
	# --- Auditioned, verified Labrador & character clips ---
	"picnic_count": {"file": "res://assets/audio/vi/great.mp3", "speaker": "Chú Labrador", "text": "Con đếm giỏi quá!"},
	"picnic_thanks": {"file": "res://assets/audio/vi/rabbit.thanks.mp3", "speaker": "Thỏ Con", "text": "Cảm ơn Mira!"},
	"count.carrot.1": {"file": "res://assets/audio/vi/carrot1.mp3", "speaker": "Chú Labrador", "text": "Một củ cà rốt!"},
	"count.carrot.2": {"file": "res://assets/audio/vi/carrot2.mp3", "speaker": "Chú Labrador", "text": "Hai củ cà rốt!"},
	"guide_white": {"file": "", "speaker": "Mira", "text": "Mình theo bạn bướm đến rừng nấm nhé!"},
	"guide_gray": {"file": "", "speaker": "Mira", "text": "Mình theo bạn bướm đến đồi hoa hướng dương nhé!"},
	"guide_golden": {"file": "", "speaker": "Mira", "text": "Mình theo bạn bướm qua cầu tìm Thỏ Vàng nhé!"},
	"intro_mother": {"file": "res://assets/audio/vi/mission.mp3", "speaker": "Chú Labrador", "text": "Mira ơi! Mẹ Thỏ đang tìm ba bạn thỏ con bị lạc trong rừng. Mira giúp chú tìm các bạn thỏ nhé!"},
	"intro_mira": {"file": "res://assets/audio/vi/mira.yes.mp3", "speaker": "Mira", "text": "Dạ! Để con đi tìm các bạn!"},
	"discovery_white": {"file": "res://assets/audio/vi/rabbit.call0.mp3", "speaker": "Thỏ Trắng", "text": "Chào Mira! Mình là Thỏ Trắng! Bạn tới giúp mình với!"},
	"discovery_golden": {"file": "res://assets/audio/vi/rabbit.call1.mp3", "speaker": "Thỏ Vàng", "text": "Chào Mira! Mình là Thỏ Vàng! Bạn tới giúp mình với!"},
	"discovery_gray": {"file": "res://assets/audio/vi/rabbit.call2.mp3", "speaker": "Thỏ Xám", "text": "Chào Mira! Mình là Thỏ Xám! Bạn tới giúp mình với!"},
	"takeoff": {"file": "", "speaker": "Mira", "text": "Bay lên nào!"},
	"hammer": {"file": "res://assets/audio/vi/hammer.mp3", "speaker": "Chú Labrador", "text": "Mira ơi, con dùng chiếc búa phép thuật giúp chú nhé!"},
	"tree_detour": {"file": "", "speaker": "Chú Labrador", "text": "Mira ơi, mình đi vòng qua cái cây nhé!"},
	"rabbit_thanks": {"file": "res://assets/audio/vi/rabbit.lead.mp3", "speaker": "Thỏ Con", "text": "Cảm ơn Mira nhé! Mình cùng về nhà thôi!"},
	"mira_home": {"file": "res://assets/audio/vi/mira.home.mp3", "speaker": "Mira", "text": "Mình đưa bạn về với mẹ nhé!"},
	"home_1": {"file": "res://assets/audio/vi/home1.mp3", "speaker": "Chú Labrador", "text": "Mira đã tìm được một bạn thỏ rồi!"},
	"home_2": {"file": "res://assets/audio/vi/home2.mp3", "speaker": "Chú Labrador", "text": "Mira đã tìm được hai bạn thỏ rồi!"},
	"home_3": {"file": "res://assets/audio/vi/home3.mp3", "speaker": "Chú Labrador", "text": "Mira đã tìm được cả ba bạn thỏ rồi! Giỏi quá!"},
	"mother_one": {"file": "res://assets/audio/vi/mother_rabbit.one.mp3", "speaker": "Mẹ Thỏ", "text": "Con yêu! Con về rồi! Cảm ơn Mira nhé!"},
	"mother_two": {"file": "res://assets/audio/vi/mother_rabbit.two.mp3", "speaker": "Mẹ Thỏ", "text": "Hai con yêu của mẹ! Cảm ơn Mira đã đưa các con về nhà!"},
	"mother_all": {"file": "res://assets/audio/vi/mother_rabbit.all.mp3", "speaker": "Mẹ Thỏ", "text": "Đủ cả ba con rồi! Cảm ơn Mira! Con giỏi quá!"},
	"kind": {"file": "res://assets/audio/vi/kind.mp3", "speaker": "Chú Labrador", "text": "Con thật tốt bụng!"},

	# --- Planned Playground Labrador cues (auto-load MP3 once Astra generates after Thuc approval) ---
	"home.hello": {"file": "res://assets/audio/vi/home.hello.mp3", "speaker": "Chú Labrador", "text": "Mira ơi, con thích chơi trò nào?"},
	"home.help": {"file": "res://assets/audio/vi/home.help.mp3", "speaker": "Chú Labrador", "text": "Khi nào cần giúp, con chạm vào hình chú nhé!"},
	"home.exit": {"file": "res://assets/audio/vi/home.exit.mp3", "speaker": "Chú Labrador", "text": "Con chạm vào hình ngôi nhà để chọn trò khác nhé!"},
	"picnic.open": {"file": "res://assets/audio/vi/rabbit.food.mp3", "speaker": "Thỏ Con", "text": "Mira ơi, mình đói bụng quá!"},
	"picnic.pick": {"file": "res://assets/audio/vi/picnic.pick.mp3", "speaker": "Chú Labrador", "text": "Con đi đến gần một món ăn để nhặt lên nhé!"},
	"picnic.carry": {"file": "res://assets/audio/vi/picnic.carry.mp3", "speaker": "Chú Labrador", "text": "Bạn nào thích món này nhỉ? Con mang đến cho bạn ấy nhé!"},
	"picnic.return": {"file": "res://assets/audio/vi/picnic.return.mp3", "speaker": "Chú Labrador", "text": "Con đến gần giỏ để đặt món ăn xuống nhé!"},
	"picnic.rabbit": {"file": "res://assets/audio/vi/picnic.rabbit.mp3", "speaker": "Chú Labrador", "text": "Mình mang cho bạn Thỏ hai củ cà rốt nhé!"},
	"picnic.monkey": {"file": "res://assets/audio/vi/picnic.monkey.mp3", "speaker": "Chú Labrador", "text": "Mình mang cho bạn Khỉ ba quả chuối nhé!"},
	"count.banana.1": {"file": "res://assets/audio/vi/count.banana.1.mp3", "speaker": "Chú Labrador", "text": "Một quả chuối!"},
	"count.banana.2": {"file": "res://assets/audio/vi/count.banana.2.mp3", "speaker": "Chú Labrador", "text": "Hai quả chuối!"},
	"count.banana.3": {"file": "res://assets/audio/vi/count.banana.3.mp3", "speaker": "Chú Labrador", "text": "Ba quả chuối!"},
	"garden.seed": {"file": "res://assets/audio/vi/garden.seed.mp3", "speaker": "Chú Labrador", "text": "Mira mang hạt giống đến luống đất nhé!"},
	"garden.water": {"file": "res://assets/audio/vi/garden.water.mp3", "speaker": "Chú Labrador", "text": "Mira mang bình tưới đến gần cây nhé!"},
	"garden.harvest": {"file": "res://assets/audio/vi/garden.harvest.mp3", "speaker": "Chú Labrador", "text": "Cây lớn rồi! Mira đến gần để thu hoạch nhé!"},
	"garden.picked": {"file": "res://assets/audio/vi/garden.picked.mp3", "speaker": "Chú Labrador", "text": "Ô, mình thu hoạch được rồi!"},
	"toys.find": {"file": "res://assets/audio/vi/toys.find.mp3", "speaker": "Chú Labrador", "text": "Mira đến gần một chiếc giỏ để mở nắp nhé!"},
	"toys.found": {"file": "res://assets/audio/vi/toys.found.mp3", "speaker": "Chú Labrador", "text": "Mira tìm thấy rồi!"},
	"train.color": {"file": "res://assets/audio/vi/train.color.mp3", "speaker": "Chú Labrador", "text": "Mira đưa bạn đến toa tàu cùng màu với mũ của bạn nhé!"},
	"train.shape": {"file": "res://assets/audio/vi/train.shape.mp3", "speaker": "Chú Labrador", "text": "Mira tìm cửa có hình giống chiếc va li nhé!"},
	"train.size": {"file": "res://assets/audio/vi/train.size.mp3", "speaker": "Chú Labrador", "text": "Bạn nhỏ vào cửa nhỏ. Bạn lớn vào cửa lớn."},
	"train.bell": {"file": "res://assets/audio/vi/train.bell.mp3", "speaker": "Chú Labrador", "text": "Đủ bạn rồi! Mira đến gần chiếc chuông nhé!"},
	"treehouse.fit": {"file": "res://assets/audio/vi/treehouse.fit.mp3", "speaker": "Chú Labrador", "text": "Mira mang miếng gỗ đến chỗ có hình giống nó nhé!"},
	"treehouse.placed": {"file": "res://assets/audio/vi/treehouse.placed.mp3", "speaker": "Chú Labrador", "text": "Vừa khít rồi!"},
	"treehouse.decorate": {"file": "res://assets/audio/vi/treehouse.decorate.mp3", "speaker": "Chú Labrador", "text": "Nhà xong rồi! Mira mang đồ trang trí đến hiên nhà nhé!"},
	"toys.observe": {"file": "res://assets/audio/vi/toys.observe.mp3", "speaker": "Chú Labrador", "text": "Mira nhìn xem đồ chơi trốn ở đâu nhé!"},
	"dir.mac.up": {"file": "res://assets/audio/vi/dir.mac.up.mp3", "speaker": "Chú Labrador", "text": "Con nhấn phím mũi tên lên nhé!"},
	"dir.mac.down": {"file": "res://assets/audio/vi/dir.mac.down.mp3", "speaker": "Chú Labrador", "text": "Con nhấn phím mũi tên xuống nhé!"},
	"dir.mac.left": {"file": "res://assets/audio/vi/dir.mac.left.mp3", "speaker": "Chú Labrador", "text": "Con nhấn phím mũi tên sang trái nhé!"},
	"dir.mac.right": {"file": "res://assets/audio/vi/dir.mac.right.mp3", "speaker": "Chú Labrador", "text": "Con nhấn phím mũi tên sang phải nhé!"},
	"dir.touch.up": {"file": "res://assets/audio/vi/dir.touch.up.mp3", "speaker": "Chú Labrador", "text": "Con chạm vào mũi tên lên nhé!"},
	"dir.touch.down": {"file": "res://assets/audio/vi/dir.touch.down.mp3", "speaker": "Chú Labrador", "text": "Con chạm vào mũi tên xuống nhé!"},
	"dir.touch.left": {"file": "res://assets/audio/vi/dir.touch.left.mp3", "speaker": "Chú Labrador", "text": "Con chạm vào mũi tên sang trái nhé!"},
	"dir.touch.right": {"file": "res://assets/audio/vi/dir.touch.right.mp3", "speaker": "Chú Labrador", "text": "Con chạm vào mũi tên sang phải nhé!"},
}

var _stream_cache: Dictionary = {}

func _ready() -> void:
	_setup_buses()
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	# The single-thread Web export cannot feed a stream during expensive 3D frames.
	# Decode once and let the browser loop the buffer on its audio thread.
	if OS.has_feature("web"):
		_music_player.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE
	_music_player.finished.connect(_ensure_music)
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

func prepare_home_audio() -> void:
	_preload_common_sfx()
	_prepare_background_audio()

func start_home_audio() -> void:
	boot_muted = false
	for player in [_music_player, _ambience_player]:
		if player.stream and not player.playing:
			player.play()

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

func _prepare_background_audio() -> void:
	# Play upbeat Rainbow Valley adventure soundtrack (falls back to picnic.mp3 if needed)
	var music := _load_stream("res://assets/audio/music/valley_adventure.mp3")
	if music == null:
		music = _load_stream("res://assets/audio/music/picnic.mp3")
	if music:
		if music is AudioStreamMP3:
			music.loop = true
		_music_player.stream = music
	var amb := _load_stream("res://assets/audio/sfx/ambience_valley.wav")
	if amb:
		if amb is AudioStreamWAV:
			amb.loop_end = roundi(amb.get_length() * amb.mix_rate)
			amb.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_ambience_player.stream = amb

var _music_check := 0.0

func _ensure_music() -> void:
	if boot_muted or not GameState.has_booted_once or get_tree().paused:
		return
	if _music_player.stream and not _music_player.playing and not _music_player.stream_paused:
		_music_player.play()

func _process(delta: float) -> void:
	_music_check -= delta
	if _music_check <= 0.0:
		_music_check = 1.0
		_ensure_music()
	# Smooth music ducking ONLY when real voice audio is actually playing!
	_music_duck_target = 0.48 if is_voice_actually_playing() else 1.0
	if absf(_music_duck_current - _music_duck_target) > 0.005:
		_music_duck_current = lerpf(_music_duck_current, _music_duck_target, clampf(delta * 6.0, 0.0, 1.0))
		_set_bus_vol("Music", GameState.music_volume * _music_duck_current)
		# Preserve the spoken cue when a celebration starts at the same instant.
		_set_bus_vol("SFX", GameState.sfx_volume * lerpf(0.32,1.0,_music_duck_current))

	# Clear optional caption timer for unvoiced cues without pretending voice is playing
	if _caption_timer > 0.0 and not is_voice_actually_playing():
		_caption_timer -= delta
		if _caption_timer <= 0.0:
			_caption_timer = 0.0
			current_line = ""
			caption_changed.emit("", "")
			if not _dialogue_queue.is_empty():
				_play_next_dialogue()

	# Tick hint cooldowns
	var to_erase: Array[String] = []
	for k in _hint_cooldowns.keys():
		_hint_cooldowns[k] = float(_hint_cooldowns[k]) - delta
		if _hint_cooldowns[k] <= 0.0:
			to_erase.append(k)
	for k in to_erase:
		_hint_cooldowns.erase(k)

func is_speaking() -> bool:
	# Honest check: true ONLY when actual voice audio is playing!
	return is_voice_actually_playing()

func is_voice_actually_playing() -> bool:
	return _voice_player != null and _voice_player.playing

func has_voice_clip(line_id: String) -> bool:
	if not VOICE_MANIFEST.has(line_id):
		return false
	var f := str(VOICE_MANIFEST[line_id].get("file", ""))
	return not f.is_empty() and ResourceLoader.exists(f)

func play_labrador_cue(line_id: String, interrupt_current: bool = false) -> bool:
	if not VOICE_MANIFEST.has(line_id):
		return false
	if is_voice_actually_playing() and not interrupt_current:
		return false # Ignore accidental double-taps while Labrador is speaking!
	if interrupt_current:
		clear_dialogue_queue()
	queue_dialogue(line_id, 5, 0.0)
	return last_cue_had_audio

func queue_dialogue(line_id: String, priority: int = 1, cooldown_sec: float = 0.0) -> void:
	if boot_muted:
		return
	if (is_voice_actually_playing() and current_line == line_id) or not VOICE_MANIFEST.has(line_id):
		return
	if cooldown_sec > 0.0 and _hint_cooldowns.has(line_id):
		return
	if cooldown_sec > 0.0:
		_hint_cooldowns[line_id] = cooldown_sec
	# Avoid duplicating same line already queued
	for item in _dialogue_queue:
		if item["id"] == line_id:
			return
	last_requested_line = line_id
	total_dialogue_requests += 1
	var entry: Dictionary = VOICE_MANIFEST[line_id].duplicate()
	entry["id"] = line_id
	entry["priority"] = priority
	_dialogue_queue.append(entry)
	_dialogue_queue.sort_custom(func(a, b): return int(a["priority"]) > int(b["priority"]))
	if not is_voice_actually_playing():
		_play_next_dialogue()

func _play_next_dialogue() -> void:
	current_line = ""
	if _dialogue_queue.is_empty():
		_is_speaking = false
		caption_changed.emit("", "")
		speaking_changed.emit(false, "")
		return
	var next_item: Dictionary = _dialogue_queue.pop_front()
	var line_id := str(next_item["id"])
	var stream := _load_stream(str(next_item["file"]))
	if stream:
		current_line = line_id
		_is_speaking = true
		last_cue_had_audio = true
		_caption_timer = 0.0
		caption_changed.emit(str(next_item["text"]), str(next_item["speaker"]))
		speaking_changed.emit(true, current_line)
		_voice_player.stream = stream
		_voice_player.play()
	else:
		# Missing MP3: report honestly! Do NOT set _is_speaking = true, do NOT duck music,
		# and NEVER substitute a different voice.
		last_cue_had_audio = false
		_is_speaking = false
		if not missing_audio_cues.has(line_id):
			missing_audio_cues.append(line_id)
		speaking_changed.emit(false, "")
		if GameState.captions_enabled:
			current_line = line_id
			caption_changed.emit(str(next_item["text"]), str(next_item["speaker"]))
			_caption_timer = 1.6
		else:
			caption_changed.emit("", "")
			_caption_timer = 0.0
		play_sfx("flower_bloom", 0.22, 1.12)
		if not _dialogue_queue.is_empty():
			_play_next_dialogue()

func _on_voice_finished() -> void:
	_is_speaking = false
	_play_next_dialogue()

func cancel_line(id: String) -> void:
	for item in _dialogue_queue.duplicate():
		if item.id == id:
			_dialogue_queue.erase(item)
	if current_line == id:
		_voice_player.stop()
		_caption_timer = 0.0
		_play_next_dialogue()

func clear_dialogue_queue() -> void:
	current_line = ""
	_caption_timer = 0.0
	_dialogue_queue.clear()
	_voice_player.stop()
	_is_speaking = false
	caption_changed.emit("", "")
	speaking_changed.emit(false, "")

func play_sfx(sfx_name: String, volume_scale: float = 1.0, pitch: float = 1.0) -> void:
	if boot_muted:
		return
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
	if boot_muted:
		return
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
