extends Node
## SFX —— 程序合成音效 autoload。零音频文件，全部用 AudioStreamGenerator 即时合成。
## 用法：Sfx.play(&"shoot") / Sfx.play(&"explosion")

const STREAM_LENGTH_SEC: float = 1.0

## 每种音效的合成参数：频率扫描 + 包络 + 波形
const PRESETS: Dictionary = {
	&"shoot": {"f0": 880.0, "f1": 220.0, "dur": 0.12, "vol": 0.25, "curve": "square"},
	&"explosion": {"f0": 220.0, "f1": 40.0, "dur": 0.4, "vol": 0.5, "curve": "noise"},
	&"hit": {"f0": 440.0, "f1": 110.0, "dur": 0.2, "vol": 0.4, "curve": "square"},
	&"player_hit": {"f0": 160.0, "f1": 60.0, "dur": 0.3, "vol": 0.5, "curve": "saw"},
	&"game_over": {"f0": 440.0, "f1": 55.0, "dur": 0.9, "vol": 0.45, "curve": "saw"},
	&"start": {"f0": 220.0, "f1": 660.0, "dur": 0.3, "vol": 0.3, "curve": "square"},
	&"boss_warn": {"f0": 110.0, "f1": 220.0, "dur": 0.6, "vol": 0.5, "curve": "saw"},
	&"boss_down": {"f0": 330.0, "f1": 30.0, "dur": 1.2, "vol": 0.55, "curve": "noise"},
}

var _streams: Dictionary = {}


func _ready() -> void:
	for key: StringName in PRESETS:
		_streams[key] = _synthesize(PRESETS[key])


func play(sfx_name: StringName, pitch_variation: float = 0.0) -> void:
	if not _streams.has(sfx_name):
		return
	var player := AudioStreamPlayer.new()
	player.stream = _streams[sfx_name]
	player.volume_db = linear_to_db(1.0)
	player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	player.bus = &"Master"
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()


## 把 float 数组合成一个固定长度的 AudioStreamWAV（16-bit PCM）。
func _synthesize(p: Dictionary) -> AudioStreamWAV:
	var rate := 22050
	var dur: float = p["dur"]
	var total := int(rate * dur) + 1
	var f0: float = p["f0"]
	var f1: float = p["f1"]
	var vol: float = p["vol"]
	var curve: String = p["curve"]

	var data := PackedByteArray()
	data.resize(total * 2)
	var phase := 0.0
	for i: int in total:
		var t := float(i) / rate
		var progress := float(i) / total
		# 频率线性扫描 f0 -> f1
		var freq := lerpf(f0, f1, progress)
		phase += TAU * freq / rate
		# 包络：快攻 + 指数衰减
		var attack := clampf(t / 0.005, 0.0, 1.0)
		var decay := exp(-progress * 5.0)
		var env := attack * decay
		var sample := 0.0
		match curve:
			"square":
				sample = 1.0 if sin(phase) >= 0.0 else -1.0
			"saw":
				sample = 2.0 * fmod(phase / TAU, 1.0) - 1.0
			"noise":
				sample = randf() * 2.0 - 1.0
			_:
				sample = sin(phase)
		var value := int(clampf(sample * env * vol, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, value)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	return stream
