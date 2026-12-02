class_name HurtboxComponent
extends Area2D

## 피격 판정 영역 (layer만 가지고 mask는 0 — 스스로 감지하지 않고 Hitbox에게 감지당한다).
## Hitbox에게 맞으면 hit_received(hitbox)로 Actor에게 알리고, 연결된 Health에 피해를 전달한다.
## 타격 성질(경직·넉백·히트스톱)은 hitbox에서 읽는다.
## invincibility_duration > 0이면 맞은 직후 그 시간(초) 동안 추가 피격을 받지 않는다 (콤보를 막으므로 보통 0).

signal hit_received(hitbox: HitboxComponent)

const DEBUG_COLOR := Color(0.2, 0.9, 0.4, 0.3)

@export var health: HealthComponent
@export var invincibility_duration: float = 0.0

var invincible: bool = false


func _ready() -> void:
	for child in get_children():
		if child is CollisionShape2D:
			child.debug_color = DEBUG_COLOR


## 피격이 성립했으면 true (피해가 0이어도 성립). 무적이거나 이미 죽었으면 false.
func receive_hit(hitbox: HitboxComponent) -> bool:
	if health == null:
		# owner가 없으면(씬에 저장되지 않고 코드로만 생성) 컴포넌트 자신의 이름으로 기록한다.
		var label := owner.name if owner else name
		push_warning("[Hurtbox] %s: health reference is missing" % label)
		return false
	if invincible or health.is_dead():
		return false

	hit_received.emit(hitbox)
	health.take_damage(hitbox.damage)

	if invincibility_duration > 0.0 and not health.is_dead():
		_start_invincibility()
	return true


func _start_invincibility() -> void:
	invincible = true
	await get_tree().create_timer(invincibility_duration).timeout
	invincible = false
