class_name Sfx

## 효과음 한 번 재생 (STEP 7B). Vfx처럼 판정 없음.
##   화면 하나짜리 아레나라 위치 없는 AudioStreamPlayer, 버스 SFX. 레벨 Effects 컨테이너에 붙었다가 다 울리면 사라진다.
##   겹침: 같은 소리는 동시에 MAX_VOICES개까지 (넘치면 가장 오래된 것을 끊음), MIN_GAP_FRAMES 안에 또 오면 무시
##         — 다단히트·동시 타격이 같은 소리를 쌓아 음량이 폭주하지 않게. 마지막 클리핑은 Master 버스 리미터가 막는다.
##   음높이·음량 흔들림(반복 피로 방지)은 소리 리소스(AudioStreamRandomizer *_vary.tres)가 맡는다.
##   히트스톱·슬로모와 무관하게 실제 시간으로 울린다 (멈춘 화면 위로 타격음이 그대로 터짐). 일시정지(툴킷)에선 같이 멈춘다.

const MAX_VOICES := 3
const MIN_GAP_FRAMES := 2

# 키·값은 instance id — 리소스·노드를 정적 변수에 잡아 두면 종료 때 남은 참조로 경고가 난다.
static var _voices := {}  # 소리 id → 재생 중인 AudioStreamPlayer id 배열
static var _last_frame := {}  # 소리 id → 마지막으로 울린 물리 프레임


## stream을 울린다. from = 소리를 낸 노드 (컨테이너를 찾는 기준). 무시됐으면 null.
static func play(stream: AudioStream, from: Node, volume_db := 0.0, pitch := 1.0) -> AudioStreamPlayer:
	if stream == null:
		return null
	var key := stream.get_instance_id()
	var now := Engine.get_physics_frames()
	if _last_frame.has(key) and now - _last_frame[key] < MIN_GAP_FRAMES:
		return null
	_last_frame[key] = now
	var live: Array = _voices.get(key, []).filter(is_instance_id_valid)
	while live.size() >= MAX_VOICES:
		instance_from_id(live.pop_front()).queue_free()
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = &"SFX"
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.finished.connect(player.queue_free)
	var parent := from.get_tree().get_first_node_in_group(&"effect_container")
	if parent == null:  # 컨테이너 없는 테스트 레벨 (Vfx.attach와 같은 shortcut)
		parent = from.get_parent()
	parent.add_child(player)
	player.play()
	live.append(player.get_instance_id())
	_voices[key] = live
	return player
