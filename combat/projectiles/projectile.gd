class_name Projectile
extends Node2D

## 독립 공격 (투사체·설치물). 쏜 기술(Attack)의 Hitbox 성질을 쏘는 순간 복사해 가지고, 그 뒤로는 시전자와 따로 산다:
## 시전자가 맞거나 스타일을 바꾸거나 다른 기술을 써도 자기 수명대로 움직이고, 맞히면 원래 기술(skill_id)·
## 쏜 Actor(Hitbox.source)·쏜 순간의 성질로 판정된다. 판정은 다른 공격과 같은 CombatArbiter를 지난다.
## 수치는 쏜 쪽 능력 스크립트(Attack 하위)가 spawn 때 넘긴다 — 투사체엔 tuning 파일이 없다 (AGENTS.md 6).
## 씬 구성: Visual, Hitbox(+CollisionShape2D). 진영(collision_mask)·방향(facing)도 쏜 기술의 Hitbox에서 온다.

const HIT_PROPERTIES: Array[StringName] = [&"damage", &"attack_priority", &"hitstun", &"knockback", &"hitstop",
		&"posture_damage", &"guard_damage", &"guard_posture_damage", &"guardstun", &"pin", &"burn_frames", &"burn_damage", &"collision_mask"]

## 쏜 기술 이름 (AO, FL, SR …). 노드 이름은 형제끼리 겹치면 바뀌므로 판정 기록은 이 값을 본다.
var skill_id: StringName
## px/s.
var velocity := Vector2.ZERO
## 남은 수명 (프레임). 0이 되면 _expire().
var lifetime := 0
## true면 맞혀도 사라지지 않는다 (같은 대상은 hitbox.reset_hits() 전까지 한 번). ARC에 받아내지면 항상 사라진다.
var pierce := false

@onready var hitbox: HitboxComponent = $Hitbox


## from(쏜 기술)의 Hitbox 위치에서 initial_velocity로 쏜다. 레벨의 Projectiles 컨테이너(그룹 projectile_container)에 붙는다.
static func spawn(scene: PackedScene, from: Attack, initial_velocity: Vector2, frames: int) -> Projectile:
	var shot := scene.instantiate() as Projectile
	shot.name = from.name
	var container := from.get_tree().get_first_node_in_group(&"projectile_container")
	# shortcut: 컨테이너가 없는 테스트 레벨에선 쏜 Actor 옆에 붙인다. 레벨은 항상 Projectiles를 둔다 (structure.md)
	(container if container else from.owner.get_parent()).add_child(shot)
	shot.global_position = from.hitbox.global_position
	shot.skill_id = from.name
	for key in HIT_PROPERTIES:
		shot.hitbox.set(key, from.hitbox.get(key))
	shot.hitbox.source = from.owner
	shot.hitbox.facing = from.hitbox.facing
	shot.hitbox.hit_landed.connect(shot._on_hit_landed)
	shot.velocity = initial_velocity
	shot.lifetime = frames
	shot._launched()
	return shot


## 성질을 다 받은 직후. 기본: 바로 판정을 켠다.
func _launched() -> void:
	hitbox.active = true


func _physics_process(delta: float) -> void:
	_move(delta)
	lifetime -= 1
	if lifetime <= 0:
		_expire()


func _move(delta: float) -> void:
	global_position += velocity * delta


## 수명이 다했다. 기본: 사라진다.
func _expire() -> void:
	vanish()


func _on_hit_landed(_hurtbox: HurtboxComponent, result: HurtboxComponent.Result) -> void:
	if not pierce or result == HurtboxComponent.Result.COUNTERED:
		vanish()


func vanish() -> void:
	hitbox.active = false
	queue_free()
