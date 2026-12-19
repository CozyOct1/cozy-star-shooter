extends Node
## BGM —— 程序合成背景音乐 autoload。小调和弦进行循环 + 低音脉冲 + Hi-hat，
## 零音频文件；用两个 AudioStreamPlayer 叠加（pad 和声层 / rhythm 节奏层）。

## Am - F - C - G 进行（A 小调），每和弦 2 秒
const CHORDS: Array = [
	[220.0, 261.63, 329.63],   # Am: A3 C4 E4
	[174.61, 220.0, 261.63],   # F:  F3 A3 C4
	[130.81, 164.81, 196.0],   # C:  C3 E3 G3
	[196.0, 246.94, 293.66],   # G:  G3 B3 D4
]
const CHORD_SEC: float = 2.0
const SAMPLE_RATE: int = 22050
const PAD_VOL: float = 0.16
const BASS_VOL: float = 0.30
const HAT_VOL: float = 0.10

var _pad_player: AudioStreamPlayer
var _rhythm_player: AudioStreamPlayer


func _ready() -> void:
	_pad_player = AudioStreamPlayer.new()
	_pad_player.stream = _synthesize_pad()
	_pad_player.volume_db = linear_to_db(1.0)
	_pad_player.bus = &"BGM"
	add_child(_pad_player)

	_rhythm_player = AudioStreamPlayer.new()
	_rhythm_player.stream = _synthesize_rhythm()
	_rhythm_player.volume_db = linear_to_db(1.0)
	_rhythm_player.bus = &"BGM"
	add_child(_rhythm_player)

	play()


func play() -> void:
	_pad_player.play()
	_rhythm_player.play()


func stop() -> void:
	_pad_player.stop()
	_rhythm_player.stop()


## 和声层：四个和弦的锯齿波叠加，音量包络柔和，整段 8 秒无缝循环
func _synthesize_pad() -> AudioStreamWAV:
	var total_sec := CHORD_SEC * CHORDS.size()
	var total := int(SAMPLE_RATE * total_sec)
	var data := PackedByteArray()
	data.resize(total * 2)
	var carry := 0.0  # 简单低通平滑
	for i: int in total:
		var t := float(i) / SAMPLE_RATE
		var chord_idx := int(t / CHORD_SEC) % CHORDS.size()
		var chord_time := fmod(t, CHORD_SEC)
		var chord: Array = CHORDS[chord_idx]
		# 和弦内音符交替呼吸（琶音感）
		var note_idx := int(chord_time * 2.0) % chord.size()
		var freq: float = chord[note_idx]
		var phase := TAU * freq * t
		var raw := sin(phase) * 0.6 + sin(phase * 2.01) * 0.25 + sin(phase * 2.99) * 0.15
		# 每个音 0.5 秒包络：快起缓落，避免换音爆音
		var note_time := fmod(chord_time, 0.5)
		var env := clampf(note_time / 0.05, 0.0, 1.0) * clampf((0.5 - note_time) / 0.1, 0.0, 1.0)
		carry = carry * 0.85 + raw * env * 0.15  # 低通去毛刺
		var value := int(clampf(carry * PAD_VOL, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, value)
	return _make_stream(data)


## 节奏层：低音每拍脉冲 + Hi-hat 半拍，8 秒循环
func _synthesize_rhythm() -> AudioStreamWAV:
	var total_sec := CHORD_SEC * CHORDS.size()
	var total := int(SAMPLE_RATE * total_sec)
	var bpm := 120.0
	var beat := 60.0 / bpm
	var data := PackedByteArray()
	data.resize(total * 2)
	for i: int in total:
		var t := float(i) / SAMPLE_RATE
		var chord: Array = CHORDS[int(t / CHORD_SEC) % CHORDS.size()]
		var bass_freq: float = chord[0] / 2.0  # 低八度根音
		var sample := 0.0
		# 低音：每拍一次，0.25 秒衰减正弦
		var beat_time := fmod(t, beat)
		if beat_time < 0.25:
			var env := exp(-beat_time * 14.0)
			sample += sin(TAU * bass_freq * t) * env * BASS_VOL
		# Hi-hat：半拍一次，短噪声
		var half_time := fmod(t, beat * 0.5)
		if half_time < 0.04:
			var henv := exp(-half_time * 90.0)
			sample += (randf() * 2.0 - 1.0) * henv * HAT_VOL
		var value := int(clampf(sample, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, value)
	return _make_stream(data)


func _make_stream(data: PackedByteArray) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = data.size() / 2  # 帧数
	stream.data = data
	return stream
