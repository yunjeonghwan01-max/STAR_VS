class_name Fighter
extends CharacterBody2D

## Plyin과 보스가 공유하는 전투 몸통. 공통 행동(공격 시작, 피격 반응, 히트스톱, 밀어내기)을 실행한다.
## 무엇을 할지는 고르지 않는다: Player는 입력을 해석해서, Boss는 AI 판단으로 같은 API(start_attack 등)를 부른다.
##
## velocity는 _physics_process 한 곳에서 상태별로만 정한다 (입력이 넉백을 덮어쓰지 않도록):
##   FREE    - _control()이 정한다 (Player: 입력, Boss: AI)
##   ATTACK  - 공격이 정한다 (지상: 전진 또는 정지 / 공중: 관성 유지, 착지해도 공격은 이어짐)
##   HITSTUN - 넉백 (땅에서는 마찰로 감속), 경직이 끝나면 FREE
## 히트스톱 중에는 아무것도 진행하지 않는다 (이동·중력·공격 구간·애니메이션 모두 정지).
##
## 씬 구성: Visual, BodyCollision, Pushbox(Area2D), Combat/Health, Combat/Hurtbox, Combat/<기술>(Attack), AnimationPlayer.

enum State { FREE, ATTACK, HITSTUN }

const HIT_FLASH := Color(3.0, 3.0, 3.0)

@export var gravity: float = 2000.0
## 피격 넉백이 땅에서 줄어드는 정도 (px/s²). 클수록 덜 밀려남.
@export var knockback_friction: float = 1200.0

var state: State = State.FREE
## +1 오른쪽, -1 왼쪽. Visual.scale.x와 같다.
var facing: int = 1
var attack: Attack = null
var hitstun: int = 0
var hitstop: int = 0
## 디버그 HUD용 마지막 전투 이벤트.
var last_event: String = ""

@onready var visual: Node2D = $Visual
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var pushbox: Area2D = $Pushbox
@onready var health: HealthComponent = $Combat/Health
@onready var hurtbox: HurtboxComponent = $Combat/Hurtbox


func _ready() -> void:
	add_to_group(&"fighters")
	facing = 1 if visual.scale.x >= 0.0 else -1
	hurtbox.hit_received.connect(_on_hit_received)
	for node in $Combat.get_children():
		if node is Attack:
			node.hitbox.hit_landed.connect(_on_hit_landed.bind(node.hitbox))


func _physics_process(delta: float) -> void:
	if hitstop > 0:
		hitstop -= 1
		animation_player.speed_scale = 0.0
		visual.modulate = HIT_FLASH if state == State.HITSTUN else Color.WHITE
		return
	animation_player.speed_scale = 1.0
	visual.modulate = Color.WHITE

	if not is_on_floor():
		velocity.y += gravity * delta
	match state:
		State.FREE:
			_control(delta)
		State.ATTACK:
			if attack.tick():
				if is_on_floor():
					velocity.x = facing * attack.advance_speed if attack.is_advancing() else 0.0
			else:
				attack = null
				state = State.FREE
		State.HITSTUN:
			if is_on_floor():
				velocity.x = move_toward(velocity.x, 0.0, knockback_friction * delta)
			hitstun -= 1
			if hitstun <= 0:
				state = State.FREE

	move_and_slide()
	_push_apart()
	_update_animation()


## FREE 상태에서 매 프레임 이동과 행동을 고른다. Player는 입력, Boss는 AI로 덮어쓴다.
func _control(_delta: float) -> void:
	if is_on_floor():
		velocity.x = 0.0


## 상태에 맞는 애니메이션을 고른다. 하위 클래스가 덮어쓴다.
func _update_animation() -> void:
	pass


func set_facing(direction: int) -> void:
	facing = direction
	visual.scale.x = direction


## FREE일 때만 시작된다. 시작했으면 true.
func start_attack(next: Attack) -> bool:
	if state != State.FREE:
		return false
	attack = next
	state = State.ATTACK
	attack.start(facing)
	if is_on_floor():
		velocity.x = 0.0
	return true


func _on_hit_received(hitbox: HitboxComponent) -> void:
	if attack:
		attack.stop()  # 맞으면 공격이 끊기고 판정도 즉시 꺼진다
		attack = null
	state = State.HITSTUN
	hitstun = hitbox.hitstun
	velocity = hitbox.get_knockback_velocity()
	hitstop = maxi(hitstop, hitbox.hitstop)
	_log("피격 ← %s: -%d HP, 경직 %df, 히트스톱 %df" % [hitbox.get_attacker().name, hitbox.damage, hitbox.hitstun, hitbox.hitstop])


func _on_hit_landed(target: HurtboxComponent, hitbox: HitboxComponent) -> void:
	hitstop = maxi(hitstop, hitbox.hitstop)
	_log("적중 → %s" % target.owner.name)


## 격투게임식 밀어내기: 몸(BodyCollision)은 서로 통과하고, Pushbox가 겹치면 겹친 만큼의 절반씩 서로 옆으로 민다.
## 한쪽이 벽에 막히면 다른 쪽이 다음 프레임들에 마저 밀려난다.
func _push_apart() -> void:
	var mine := _area_rect(pushbox)
	for area in pushbox.get_overlapping_areas():
		var theirs := _area_rect(area)
		var overlap := minf(mine.end.x, theirs.end.x) - maxf(mine.position.x, theirs.position.x)
		if overlap <= 0.0:
			continue
		var side := signf(mine.get_center().x - theirs.get_center().x)
		if side == 0.0:
			side = 1.0 if pushbox.get_instance_id() > area.get_instance_id() else -1.0
		move_and_collide(Vector2(side * overlap * 0.5, 0.0))


func _area_rect(area: Area2D) -> Rect2:
	var shape := area.get_node(^"CollisionShape2D") as CollisionShape2D
	return shape.global_transform * shape.shape.get_rect()


func _log(text: String) -> void:
	last_event = text
	print("[Combat] %s %s" % [name, text])


func debug_text() -> String:
	var line := "%s  %s  HP %d/%d" % [name, State.keys()[state], health.hp, health.max_hp]
	if attack:
		line += "  %s %s %d/%d" % [attack.name, Attack.Phase.keys()[attack.phase], attack.frame, attack.total_frames()]
	if state == State.HITSTUN:
		line += "  경직 %df" % hitstun
	if hitstop > 0:
		line += "  히트스톱 %df" % hitstop
	if last_event:
		line += "\n    " + last_event
	return line
