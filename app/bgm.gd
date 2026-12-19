extends AudioStreamPlayer

## 전투 BGM (roadmap M6). 곡 앞 loop_start초(도입)는 한 번만, 그 뒤 곡 끝까지를 이음매 없이 반복한다
## (곡 파일 자체가 끝 → loop_start로 이어지게 만들어져 있음 — claude_comu/bgm/loop.py, docs/design/sound.md).
## 후보 곡 비교: 툴킷 M → 다음 곡. 고른 곡은 재시작·재도전해도 유지 (정적 변수).

## 곡 목록. 지금은 디렉터가 고른 C 합창·오르간 하나(2026-12-09). 새 후보를 비교할 때 여기에 더하고 M으로 순환.
@export var tracks: Array[AudioStream] = []
## 처음 트는 곡 번호.
@export var default_track: int = 0
## 반복 시작 지점(초) — 도입이 끝나는 자리.
@export var loop_start: float = 4.0

static var _chosen := -1


func _enter_tree() -> void:
	Tuning.apply(self)


func _ready() -> void:
	add_to_group(&"bgm")
	process_mode = Node.PROCESS_MODE_ALWAYS  # 결과 화면에서 게임이 멈춰도 음악은 계속
	if _chosen < 0:
		_chosen = default_track
	_play_track()


func next_track() -> void:
	_chosen = (_chosen + 1) % tracks.size()
	_play_track()


func _play_track() -> void:
	if tracks.is_empty():
		return
	var track := tracks[_chosen % tracks.size()]
	if track is AudioStreamOggVorbis:
		track.loop = true
		track.loop_offset = loop_start
	stream = track
	play()
	print("[Bgm] %d번 곡: %s" % [_chosen % tracks.size() + 1, track.resource_path.get_file()])
