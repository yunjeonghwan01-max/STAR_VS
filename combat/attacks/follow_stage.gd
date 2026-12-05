class_name FollowStage
extends Attack

## 앞 단계가 맞힌 상대에게 붙는 후속 단계 (Plyin SGSpin·SGNova, 보스 BTChain·ENDBlast·RULEWave).
## 앞 단계(first)가 맞힌 상대(last_target)의 몸 중심으로 판정과 그림을 옮겨 시작하고, track이면 매 틱 따라간다
## (멀리 날아간 상대에게 연쇄 폭발). spin_turns·end_scale로 판정과 그림을 함께 돌리고 줄인다(시간의 제곱 — 점점 빠르게).
## 보이는 그림 = 판정. Visual은 중심이 (0, 0)인 그림이고, 시작할 때 Hitbox 자리로 옮긴다.
## skip_hits_of: 그 단계에 이미 맞은 상대는 이 단계에서 다시 치지 않는다 (RULE 직격을 맞은 상대에게 충격파 중복 없음).

## 앞 단계. 그 단계가 맞힌 상대(last_target)를 중심으로 쓴다. 비어 있거나 맞힌 상대가 없으면 제자리.
@export var first: Attack
## true면 매 틱 상대 몸 중심을 따라간다.
@export var track: bool = false
## 이 단계 동안 도는 바퀴 수.
@export var spin_turns: float = 0.0
## 단계가 끝날 때 크기 비율 (1 = 그대로).
@export var end_scale: float = 1.0
## 이 단계에 이미 맞은 상대는 다시 치지 않는다. 비어 있으면 없음.
@export var skip_hits_of: Attack

@onready var _home: Vector2 = hitbox.position


func start(facing: int) -> void:
	super(facing)
	hitbox.position = Vector2(_home.x * facing, _home.y)
	_follow()
	if skip_hits_of:
		for target in skip_hits_of.hitbox.hit_targets:
			hitbox.hit_targets.append(target)
	_turn(0.0)


func tick() -> bool:
	var alive := super()
	if alive:
		if track:
			_follow()
		_turn(float(frame) / total_frames())
	return alive


func _follow() -> void:
	if first and first.last_target and is_instance_valid(first.last_target):
		hitbox.global_position = first.last_target.get_node(^"CollisionShape2D").global_position
	if visual:
		visual.position = hitbox.position


func _turn(t: float) -> void:
	var size := lerpf(1.0, end_scale, t)
	hitbox.rotation = spin_turns * TAU * t * t
	hitbox.scale = Vector2(size, size)
	if visual:
		visual.rotation = hitbox.rotation
		visual.scale = hitbox.scale
