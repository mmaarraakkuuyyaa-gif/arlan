extends Node
## ---------------------------------------------------------------------------
## Sfx — процедурный звук (Autoload "Sfx").
##
## Звуки синтезируются в коде в AudioStreamWAV, поэтому внешние .wav/.ogg
## не нужны. Плюс фоновый гул (дрон).
##
## Вызов из любого места: Sfx.play("click") / Sfx.play("open", -8.0).
## ---------------------------------------------------------------------------

const SAMPLE_RATE := 22050
const POOL_SIZE := 8

var _players: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _ambient: AudioStreamPlayer


## Базовая громкость фонового гула.
const AMBIENT_DB := -26.0


func _ready() -> void:
	for i: int in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)

	# Тихий тревожный гул на фоне.
	_ambient = AudioStreamPlayer.new()
	_ambient.stream = _build_drone()
	add_child(_ambient)
	_ambient.play()

	Settings.changed.connect(refresh_volumes)
	refresh_volumes()


## Пересчитать громкость по ползункам настроек (меню и экран паузы).
func refresh_volumes() -> void:
	if _ambient != null:
		_ambient.volume_db = AMBIENT_DB + Settings.music_db()


## Проиграть короткий звук по имени.
func play(sound: String, volume_db: float = -6.0) -> void:
	var stream: AudioStream = _get_stream(sound)
	if stream == null:
		return
	var player: AudioStreamPlayer = _free_player()
	player.stream = stream
	player.volume_db = volume_db + Settings.sfx_db()
	player.play()


func _free_player() -> AudioStreamPlayer:
	for player: AudioStreamPlayer in _players:
		if not player.playing:
			return player
	return _players[0]


func _get_stream(sound: String) -> AudioStream:
	if _cache.has(sound):
		return _cache[sound]

	var stream: AudioStream = null
	match sound:
		"click":
			stream = _tone(720.0, 0.06, 12.0, 0.5)
		"pickup":
			stream = _chord([784.0, 1175.0], 0.16, 7.0, 0.4)
		"correct":
			stream = _chord([659.0, 988.0], 0.35, 4.0, 0.4)
		"error":
			stream = _tone(180.0, 0.28, 5.0, 0.5)
		"scream":
			stream = _scream()
		"warn":
			stream = _warn()
		"howl":
			stream = _howl()
		"open":
			stream = _noise(0.45, 6.0, 0.4)
		"door":
			stream = _noise(0.7, 3.0, 0.45)
		"step":
			stream = _noise(0.08, 20.0, 0.3)
		"giggle":
			stream = _giggle()
		"music":
			stream = _music_box()
		"heartbeat":
			stream = _heartbeat()
		"radio_whisper":
			stream = _radio_whisper()
		"breath":
			stream = _breath()
		"achievement":
			stream = _achievement_bell()
		"piano":
			stream = _piano_chord()
		"thunder":
			stream = _thunder()
		"lift":
			stream = _noise(1.1, 2.2, 0.5)

	if stream != null:
		_cache[sound] = stream
	return stream


## Очень громкий резкий крик для скримера.
func _scream() -> AudioStreamWAV:
	var duration := 1.6
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 999
	var phase := 0.0

	for i: int in frames:
		var t := float(i) / SAMPLE_RATE
		# «Голос»: тон скользит вверх-вниз, плюс дребезг.
		var freq := 420.0 + 260.0 * sin(TAU * 1.7 * t) + 120.0 * sin(TAU * 6.0 * t)
		phase += TAU * freq / SAMPLE_RATE
		var square := 1.0 if sin(phase) >= 0.0 else -1.0
		var noise := rng.randf_range(-1.0, 1.0)
		var raw := 0.55 * square + 0.45 * noise
		# Резкая атака и долгий спад, с клиппингом для резкости.
		var env := minf(1.0, t * 40.0) * exp(-t * 1.2)
		var s := clampf(raw * env * 1.9, -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 32767.0))

	return _wav(data)


## Низкий нарастающий гул — «свет сейчас погаснет».
func _warn() -> AudioStreamWAV:
	var duration := 1.6
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var phase := 0.0

	for i: int in frames:
		var t := float(i) / SAMPLE_RATE
		var k := t / duration                    # 0..1
		var freq := 48.0 + 92.0 * k              # тон ползёт вверх — тревога
		phase += TAU * freq / SAMPLE_RATE
		var saw := fmod(phase, TAU) / PI - 1.0   # пила: злой дребезжащий тон
		var noise := rng.randf_range(-1.0, 1.0)
		var tremolo := 0.7 + 0.3 * sin(TAU * 11.0 * t)
		var env := minf(1.0, t * 3.0)
		var s := (0.6 * saw + 0.4 * noise) * tremolo * env * 0.55
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))

	return _wav(data)


## Длинный жуткий вопль монстра: голос тянет вниз, с вибрато и хрипом.
func _howl() -> AudioStreamWAV:
	var duration := 2.8
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 1313
	var phase := 0.0
	var growl := 0.0

	for i: int in frames:
		var t := float(i) / SAMPLE_RATE
		var k := t / duration
		# Сначала взлёт, потом длинный спуск — так звучит чужой голос.
		var freq := 640.0 * exp(-2.4 * k) + 74.0
		freq *= 1.0 + 0.06 * sin(TAU * 7.5 * t)          # вибрато
		phase += TAU * freq / SAMPLE_RATE
		var tone := sin(phase) + 0.5 * sin(phase * 2.02)  # два обертона
		growl = maxf(absf(tone) * 0.9, growl * 0.86)      # хрипящая огибающая
		var noise := rng.randf_range(-1.0, 1.0)
		var raw := 0.7 * tone + 0.3 * noise * growl
		var env := minf(1.0, t * 14.0) * maxf(0.0, 1.0 - k * k)
		var s := clampf(raw * env * 1.6, -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 32767.0))

	return _wav(data)


# --- Синтез ---------------------------------------------------------------
## Затухающий тон одной частоты.
func _tone(freq: float, duration: float, decay: float, volume: float) -> AudioStreamWAV:
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i: int in frames:
		var t := float(i) / SAMPLE_RATE
		var s := sin(TAU * freq * t) * exp(-t * decay) * volume
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wav(data)


## Сумма нескольких частот (аккорд).
func _chord(freqs: Array, duration: float, decay: float, volume: float) -> AudioStreamWAV:
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i: int in frames:
		var t := float(i) / SAMPLE_RATE
		var s := 0.0
		for f: float in freqs:
			s += sin(TAU * f * t)
		s = (s / freqs.size()) * exp(-t * decay) * volume
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wav(data)


## Затухающий шум (скрип, скрежет).
func _noise(duration: float, decay: float, volume: float) -> AudioStreamWAV:
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for i: int in frames:
		var t := float(i) / SAMPLE_RATE
		var s := rng.randf_range(-1.0, 1.0) * exp(-t * decay) * volume
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wav(data)


## Зацикленный низкий гул для фона.
func _build_drone() -> AudioStreamWAV:
	var duration := 2.0
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i: int in frames:
		var t := float(i) / SAMPLE_RATE
		var lfo := 0.6 + 0.4 * sin(TAU * 0.15 * t)
		var s := (sin(TAU * 55.0 * t) + 0.5 * sin(TAU * 82.5 * t)) * 0.08 * lfo
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	var stream := _wav(data)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = frames
	return stream


func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	return stream


## Жуткий смех девочки: три «вздоха», в каждом несколько коротких слогов.
## Тон детский и высокий, чуть сползает вниз, между слогами слышно дыхание.
func _giggle() -> AudioStreamWAV:
	var duration := 2.0
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var phase := 0.0

	# Три «вздоха» смеха; каждый — пачка слогов по ~66 мс.
	const BURSTS := [0.05, 0.62, 1.18]
	const SYLLABLE := 0.066
	const SYLLABLES := 7

	for i: int in frames:
		var t := float(i) / SAMPLE_RATE

		# Огибающая: складываем вклад всех слогов всех вздохов.
		var env := 0.0
		for b: float in BURSTS:
			var local := t - b
			if local < 0.0 or local >= SYLLABLE * float(SYLLABLES):
				continue
			var index := int(local / SYLLABLE)
			var frac := local / SYLLABLE - float(index)
			# Каждый следующий слог короче — смех словно захлёбывается.
			env += exp(-frac * 4.2) * (1.0 - float(index) / float(SYLLABLES) * 0.45)
		env = clampf(env, 0.0, 1.0)

		# Детский голос: высокий тон, слегка сползает вниз, с дрожью.
		var drift := 1.0 - 0.14 * (t / duration)
		var freq := 384.0 * drift * (1.0 + 0.045 * sin(TAU * 5.5 * t))
		phase += TAU * freq / SAMPLE_RATE
		var voice := sin(phase) + 0.45 * sin(phase * 2.0) + 0.22 * sin(phase * 3.01)
		# Дыхание — иначе смех звучит как чистая синусоида.
		var breath := rng.randf_range(-1.0, 1.0) * 0.22
		var s := (voice * 0.40 + breath) * env * 0.72
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))

	return _wav(data)


## Мелодия шкатулки: высокие колокольчики, короткая фраза из одного такта.
func _music_box() -> AudioStreamWAV:
	var duration := 2.6
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)

	# Ноты и моменты, когда они звучат (простая грустная фраза).
	const NOTES := [1318.51, 1567.98, 1174.66, 987.77, 1318.51]
	const TIMES := [0.0, 0.34, 0.68, 1.02, 1.46]

	for i: int in frames:
		var t := float(i) / SAMPLE_RATE
		var s := 0.0
		for n: int in NOTES.size():
			var note: float = NOTES[n]
			var local: float = t - TIMES[n]
			if local < 0.0:
				continue
			# Колокольчик: мгновенная атака, долгий звон, некратный обертон.
			var env: float = exp(-local * 2.6) * minf(1.0, local * 160.0)
			s += (sin(TAU * note * local) + 0.4 * sin(TAU * note * 2.76 * local)) * env
		data.encode_s16(i * 2, int(clampf(s * 0.16, -1.0, 1.0) * 32767.0))

	return _wav(data)


## Двойной глухой удар сердца («тук-тук») при приближении опасности.
func _heartbeat() -> AudioStreamWAV:
	var duration := 0.52
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)

	for i: int in frames:
		var t := float(i) / SAMPLE_RATE
		var s := 0.0
		# Первый удар на 0.02 с, второй чуть тише на 0.20 с.
		for idx: int in 2:
			var start: float = 0.02 if idx == 0 else 0.20
			var amp: float = 0.9 if idx == 0 else 0.65
			var local: float = t - start
			if local >= 0.0 and local < 0.18:
				var freq: float = 64.0 * exp(-local * 7.5) + 32.0
				var env: float = minf(1.0, local * 120.0) * exp(-local * 18.0)
				s += sin(TAU * freq * local) * env * amp
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))

	return _wav(data)


## Радиопомехи и шёпот сквозь треск эфира.
func _radio_whisper() -> AudioStreamWAV:
	var duration := 1.4
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 31415
	var phase := 0.0
	for i: int in frames:
		var t := float(i) / SAMPLE_RATE
		# Четыре «слога» шёпота сквозь белый шум и свист настройки.
		var syllable: float = maxf(0.0, sin(TAU * 2.8 * t))
		var whistle: float = sin(TAU * (880.0 + 180.0 * sin(TAU * 1.9 * t)) * t) * 0.18
		phase += TAU * 290.0 / SAMPLE_RATE
		var whisper: float = (rng.randf_range(-1.0, 1.0) * 0.65 + sin(phase) * 0.25) * syllable
		var env: float = minf(1.0, t * 8.0) * minf(1.0, (duration - t) * 5.0)
		var s: float = (whisper * 0.45 + whistle) * env
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))

	return _wav(data)


## Чужое хриплое дыхание у самого уха в темноте.
func _breath() -> AudioStreamWAV:
	var duration := 1.1
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 8080
	var prev := 0.0
	for i: int in frames:
		var t := float(i) / SAMPLE_RATE
		var white: float = rng.randf_range(-1.0, 1.0)
		# Простейший сглаживающий фильтр — мягкий выдох вместо резкого шипения.
		prev = prev * 0.84 + white * 0.16
		var env: float = sin(PI * (t / duration))
		var s: float = prev * env * 0.85
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))

	return _wav(data)


## Низкий торжественный колокольный удар при открытии достижения (#80).
func _achievement_bell() -> AudioStreamWAV:
	var duration := 1.45
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)

	for i: int in frames:
		var t := float(i) / SAMPLE_RATE
		var env: float = minf(1.0, t * 140.0) * exp(-t * 2.4)
		var bell: float = (
			0.55 * sin(TAU * 440.0 * t)
			+ 0.30 * sin(TAU * 659.25 * t)
			+ 0.22 * sin(TAU * 880.0 * t)
			+ 0.14 * sin(TAU * 1218.0 * t)
		) * env
		data.encode_s16(i * 2, int(clampf(bell * 0.65, -1.0, 1.0) * 32767.0))

	return _wav(data)


## Аккорд старого расстроенного пианино в музыкальной гостиной.
func _piano_chord() -> AudioStreamWAV:
	var duration := 1.6
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)

	const KEYS := [261.63, 311.13, 392.00, 523.25]
	const ONSETS := [0.0, 0.22, 0.44, 0.68]
	for i: int in frames:
		var t := float(i) / SAMPLE_RATE
		var s := 0.0
		for k: int in KEYS.size():
			var local: float = t - ONSETS[k]
			if local < 0.0:
				continue
			var freq: float = KEYS[k]
			var env: float = minf(1.0, local * 120.0) * exp(-local * 3.1)
			# Лёгкая расстроенность второй струны придаёт звучание старого пианино.
			s += (sin(TAU * freq * local) + 0.5 * sin(TAU * (freq * 1.004) * local) + 0.25 * sin(TAU * freq * 2.0 * local)) * env * 0.22
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))

	return _wav(data)


## Глухой раскат грома за окном при вспышке молнии (#41).
func _thunder() -> AudioStreamWAV:
	var duration := 1.5
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(frames * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 6060
	var low := 0.0
	for i: int in frames:
		var t := float(i) / SAMPLE_RATE
		var raw: float = rng.randf_range(-1.0, 1.0)
		low = low * 0.92 + raw * 0.08
		var rumble: float = sin(TAU * 46.0 * t) * 0.35 + low * 0.85
		var env: float = minf(1.0, t * 25.0) * exp(-t * 2.1)
		data.encode_s16(i * 2, int(clampf(rumble * env * 0.9, -1.0, 1.0) * 32767.0))

	return _wav(data)