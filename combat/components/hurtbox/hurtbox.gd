class_name HurtboxComponent
extends Area2D

## 피격 판정 영역 (layer만 가지고 mask는 0 — 스스로 감지하지 않고 Hitbox에게 감지당한다).
## Hitbox에게 맞으면 결과(피격 / 가드)를 정하고, hit_received(hitbox, guarded)로 Actor에게 알린 뒤
## Health에 피해, Posture에 자세 피해를 한 번씩만 전달한다. 타격 성질(경직·넉백·히트스톱·자세 피해)은 hitbox에서 읽는다.
## 가드 여부는 guard_check(Fighter가 연결)에 피격 순간 묻는다 — 판정 감지(Hitbox)와 결과 적용(여기)이 나뉘어 있다.
## invincibility_duration > 0이면 맞은 직후 그 시간(초) 동안 추가 피격을 받지 않는다 (콤보를 막으므로 보통 0).

signal hit_received(hitbox: HitboxComponent, guarded: bool)

enum Result { REJECTED, HIT, GUARDED }

const DEBUG_COLOR := Color(0.2, 0.9, 0.4, 0.3)

@export var health: HealthComponent
## 비어 있으면 자세 피해 없음.
@export var posture: PostureComponent
@export var invincibility_duration: float = 0.0

var invincible: bool = false
## (hitbox) -> bool. 피격 순간 이 공격을 가드하는지. 비어 있으면 가드 없음.
var guard_check: Callable


func _ready() -> void:
	for child in get_children():
		if child is CollisionShape2D:
			child.debug_color = DEBUG_COLOR


## 피격이 성립하면 HIT 또는 GUARDED (피해가 0이어도 성립). 무적이거나 이미 죽었으면 REJECTED.
func receive_hit(hitbox: HitboxComponent) -> Result:
	if health == null:
		# owner가 없으면(씬에 저장되지 않고 코드로만 생성) 컴포넌트 자신의 이름으로 기록한다.
		var label := owner.name if owner else name
		push_warning("[Hurtbox] %s: health reference is missing" % label)
		return Result.REJECTED
	if invincible or health.is_dead():
		return Result.REJECTED

	var guarded: bool = guard_check.is_valid() and guard_check.call(hitbox)
	hit_received.emit(hitbox, guarded)
	health.take_damage(hitbox.guard_damage if guarded else hitbox.damage)
	if posture:
		posture.add(hitbox.guard_posture_damage if guarded else hitbox.posture_damage)

	if invincibility_duration > 0.0 and not health.is_dead():
		_start_invincibility()
	return Result.GUARDED if guarded else Result.HIT


func _start_invincibility() -> void:
	invincible = true
	await get_tree().create_timer(invincibility_duration).timeout
	invincible = false
