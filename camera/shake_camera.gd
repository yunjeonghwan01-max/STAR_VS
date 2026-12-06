class_name ShakeCamera
extends Camera2D

## 화면 흔들림 (STEP 7A). 한 화면 아레나라 움직이지 않고 offset만 흔든다 (anchor 왼쪽 위 = 카메라 없을 때와 같은 화면).
## 무거운 타격(히트스톱이 긴 타격)과 큰 사건(SBS 격파, ARC 받아냄, RIT, 페이즈 전환)에 흔들린다. 히트스톱 중에도 흔들린다.
## 부르는 쪽: ShakeCamera.hit(tree, 히트스톱 프레임) / ShakeCamera.big(tree, 배율). 카메라가 없으면 아무 일도 없다.
## 수치는 shake_camera_tuning.cfg.

## 타격 흔들림: 히트스톱 1프레임당 px. 이 히트스톱(프레임)보다 짧은 타격은 안 흔들림.
@export var px_per_hitstop: float = 0.6
@export var min_hitstop: float = 9.0
## 큰 사건 흔들림 (px).
@export var big_shake: float = 12.0
## 최대 흔들림 (px) / 줄어드는 속도 (px/초).
@export var max_offset: float = 18.0
@export var decay: float = 70.0

var _amount := 0.0


static func hit(tree: SceneTree, hitstop_frames: float) -> void:
	tree.call_group(&"shake_camera", &"add_hit", hitstop_frames)


static func big(tree: SceneTree, scale := 1.0) -> void:
	tree.call_group(&"shake_camera", &"add_shake", 0.0, scale)


func _enter_tree() -> void:
	Tuning.apply(self)
	add_to_group(&"shake_camera")


func add_hit(hitstop_frames: float) -> void:
	if hitstop_frames >= min_hitstop:
		add_shake(hitstop_frames * px_per_hitstop)


func add_shake(px: float, big_scale := 0.0) -> void:
	_amount = minf(maxf(_amount, px + big_shake * big_scale), max_offset)


func _process(delta: float) -> void:
	_amount = move_toward(_amount, 0.0, decay * delta)
	offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _amount
