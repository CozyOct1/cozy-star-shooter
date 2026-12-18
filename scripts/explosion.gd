extends GPUParticles2D
## 爆炸粒子：one-shot，播放完自动回收。

func _ready() -> void:
	emitting = true
	finished.connect(queue_free)
