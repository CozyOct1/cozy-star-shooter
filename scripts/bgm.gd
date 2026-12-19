extends Node
## BGM —— 程序合成背景音乐 autoload。普通探索曲 + Boss 战紧张曲两套。
## 零音频文件：pad 和声层 / rhythm 节奏层两个 AudioStreamPlayer 叠加，均为循环 WAV。

## 普通曲：Am - F - C - G 进行（A 小调），每和弦 2 秒，120 BPM
const CHORDS: Array = [
	[220.0, 261.63, 329.63],   # Am: A3 C4 E4
	[174.61, 220.0, 261.63],   # F:  F3 A3 C4
	[130.81, 164.81, 196.0],   # C:  C3 E3 G3
	[196.0, 246.94, 293.66],   # G:  G3 B3 D4
]
const CHORD_SEC: float = 2.0
const BPM: float = 120.0
const PAD_VOL: float = 0.16
const BASS_VOL: float = 0.30
const HAT_VOL: float = 0.10

## Boss 曲：Dm - Bb - Gm - A 进行（更暗、更急），每和弦 1.25 秒，160 BPM
const BOSS_CHORDS: Array = [
	[146.83, 174.61, 220.0],   # Dm
	[116.54, 146.83, 174.61],  # Bb
	[98.0, 116.54, 146.83],    # Gm
	[110.0, 138.59, 164.81],   # A
]
const BOSS_CHORD_SEC: float = 1.25
const BOSS_BPM: float = 160.0
const BOSS_PAD_VOL: float = 0.20
const BOSS_BASS_VOL: float = 0.36
const BOSS_HAT_VOL: float = 0.14

const SAMPLE_RATE: int = 22050

var _pad_player: AudioStreamPlayer
var _rhythm_player: AudioStreamPlayer
var _boss_mode: bool = false
var _normal_streams: Array = []
var _boss_streams: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_normal_streams = [
		_synthesize_pad(CHORDS, CHORD_SEC, PAD_VOL, false),
		_synthesize_rhythm(CHORDS, CHORD_SEC, BPM, BASS_VOL, HAT_VOL, false),
	]
	_boss_streams = [
		_synthesize_pad(BOSS_CHORDS, BOSS_CHORD_SEC, BOSS_PAD_VOL, true),
		_synthesize_rhythm(BOSS_CHORDS, BOSS_CHORD_SEC, BOSS_BPM, BOSS_BASS_VOL, BOSS_HAT_VOL, true),
	]
	_pad_player = _make_player()
	_rhythm_player = _make_player()
	_apply_streams(_normal_streams)
	play()


func _make_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = linear_to_db(1.0)
	p.bus = &"BGM"
	add_child(p)
	return p


func _apply_streams(streams: Array) -> void:
	_pad_player.stream = streams[0]
	_rhythm_player.stream = streams[1]


## 切换 Boss 战曲目（正在播放则原位置重启新曲）
func set_boss_mode(on: bool) -> void:
	if on == _boss_mode:
		return
	_boss_mode = on
	_apply_streams(_boss_streams if on else _normal_streams)
	if _pad_player.playing or _rhythm_player.playing:
		play()


func is_boss_mode() -> bool:
	return _boss_mode


func play() -> void:
	_pad_player.play()
	_rhythm_player.play()


func stop() -> void:
	_pad_player.stop()
	_rhythm_player.stop()


## 和声层：和弦内音符交替呼吸（琶音感），整段循环
func _synthesize_pad(chords: Array, chord_sec: float, vol: float, bright: bool) -> AudioStreamWAV:
	var total_sec := chord_sec * chords.size()
	var total := int(SAMPLE_RATE * total_sec)
	var data := PackedByteArray()
	data.resize(total * 2)
	var carry := 0.0  # 简单低通平滑
	for i: int in total:
		var t := float(i) / SAMPLE_RATE
		var chord_idx := int(t / chord_sec) % chords.size()
		var chord_time := fmod(t, chord_sec)
		var chord: Array = chords[chord_idx]
		var note_idx := int(chord_time * 2.0) % chord.size()
		var freq: float = chord[note_idx]
		var phase := TAU * freq * t
		var raw := sin(phase) * 0.6 + sin(phase * 2.01) * 0.25 + sin(phase * 2.99) * 0.15
		if bright:
			raw += sin(phase * 4.0) * 0.12  # 更亮的谐波
		var note_time := fmod(chord_time, 0.5)
		var env := clampf(note_time / 0.05, 0.0, 1.0) * clampf((0.5 - note_time) / 0.1, 0.0, 1.0)
		carry = carry * 0.85 + raw * env * 0.15
		var value := int(clampf(carry * vol, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, value)
	return _make_stream(data)


## 节奏层：低音每拍脉冲 + Hi-hat 半拍
func _synthesize_rhythm(chords: Array, chord_sec: float, bpm: float, bass_vol: float, hat_vol: float, double_time: bool) -> AudioStreamWAV:
	var total_sec := chord_sec * chords.size()
	var total := int(SAMPLE_RATE * total_sec)
	var beat := 60.0 / bpm
	var data := PackedByteArray()
	data.resize(total * 2)
	for i: int in total:
		var t := float(i) / SAMPLE_RATE
		var chord: Array = chords[int(t / chord_sec) % chords.size()]
		var bass_freq: float = chord[0] / 2.0
		var sample := 0.0
		# 低音：每拍一次
		var beat_time := fmod(t, beat)
		if beat_time < 0.2:
			var env := exp(-beat_time * 14.0)
			sample += sin(TAU * bass_freq * t) * env * bass_vol
		if double_time:
			# Boss 曲加八分音符推进
			var off_time := fmod(t + beat * 0.5, beat)
			if off_time < 0.12:
				sample += sin(TAU * bass_freq * 2.0 * t) * exp(-off_time * 20.0) * bass_vol * 0.45
		# Hi-hat：半拍一次（Boss 曲更密）
		var hat_period: float = beat * (0.25 if double_time else 0.5)
		var half_time := fmod(t, hat_period)
		if half_time < 0.04:
			var henv := exp(-half_time * 90.0)
			sample += (randf() * 2.0 - 1.0) * henv * hat_vol
		var value := int(clampf(sample, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, value)
	return _make_stream(data)


func _make_stream(data: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = data.size() / 2
	stream.data = data
	return stream
