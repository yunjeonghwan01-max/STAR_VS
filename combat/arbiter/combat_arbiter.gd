class_name CombatArbiter
extends RefCounted

## 전투 판정: 같은 물리 틱의 타격 후보를 모두 모은 뒤 STAR 규칙(combat_rules.md 1장)으로 결과를 정하고,
## 성립한 타격만 Hurtbox로 한 번씩 적용한다. 노드·씬 트리 순서와 결과가 무관하다.
##
##   1. 후보 감지  - 켜져 있는(active) 모든 Hitbox의 겹친 Hurtbox (이미 친 대상·맞을 수 없는 대상 제외)
##   2. 공격 대 공격 (1.2) - A가 B를, B가 A를 같은 틱에 치면 "동시 충돌". 우선도(Hitbox.attack_priority) 비교:
##        다르면 높은 쪽만 적중, 낮은 쪽 타격은 무효 / 같으면 상쇄(둘 다 무효, 양쪽 히트스톱)
##        P3끼리는 먼저 시작한 공격이 이김 (같은 프레임이면 상쇄 [임시])
##   3. 공격 대 방어 (1.3) - 남은 타격을 Hurtbox.receive_hit()로 적용. 가드·슈퍼아머는 맞는 Fighter가 판단
##   4. 무효·상쇄된 타격도 그 대상은 이번 공격 동안 다시 치지 않는다 (다음 틱에 되살아나지 않게)
##
## 호출: 모든 Fighter가 _physics_process 처음에 step()을 부르고, 틱마다 처음 한 번만 실제로 돈다.
## Hitbox는 감지만, 결과는 여기, 피격 반응은 Fighter — RIT·ARC·ADF도 이 흐름에 끼운다.

## 디버그 HUD: 마지막으로 후보가 있었던 틱의 판정 근거.
static var last_report: String = ""
static var _last_frame: int = -1


static func step(tree: SceneTree) -> void:
	var frame := Engine.get_physics_frames()
	if frame == _last_frame:
		return
	_last_frame = frame

	var hits: Array = []  # [HitboxComponent, HurtboxComponent]
	for node in tree.get_nodes_in_group(&"hitboxes"):
		var hitbox := node as HitboxComponent
		if not hitbox.active:
			continue
		for area in hitbox.get_overlapping_areas():
			var hurtbox := area as HurtboxComponent
			if hurtbox and hurtbox not in hitbox.hit_targets and hurtbox.can_be_hit():
				hits.append([hitbox, hurtbox])
	if hits.is_empty():
		return
	# 같은 상황이면 트리 순서와 상관없이 같은 순서로 적용한다.
	hits.sort_custom(func(a: Array, b: Array) -> bool: return _key(a) < _key(b))

	var notes := PackedStringArray()
	var void_hits := {}  # 무효가 된 hits 인덱스
	for i in hits.size():
		for j in range(i + 1, hits.size()):
			if not _mutual(hits[i], hits[j]):
				continue
			var a: HitboxComponent = hits[i][0]
			var b: HitboxComponent = hits[j][0]
			var winner := _compare(a, b)
			if winner == 0:
				void_hits[i] = true
				void_hits[j] = true
				var stop := maxi(a.hitstop, b.hitstop)
				var reason := "상쇄: 같은 우선도 P%d = P%d" % [a.attack_priority, b.attack_priority]
				_notify_clash(a.get_attacker(), stop, reason)
				_notify_clash(b.get_attacker(), stop, reason)
				notes.append("%s ⇄ %s → %s" % [_label(a), _label(b), reason])
			else:
				var loser := j if winner > 0 else i
				var w: HitboxComponent = a if winner > 0 else b
				var l: HitboxComponent = b if winner > 0 else a
				void_hits[loser] = true
				notes.append("%s ⇄ %s → 우선도 %s 승리 (P%d > P%d, 낮은 쪽 타격 무효)" % [_label(a), _label(b), w.get_attacker().name, w.attack_priority, l.attack_priority])

	for i in hits.size():
		var hitbox: HitboxComponent = hits[i][0]
		var hurtbox: HurtboxComponent = hits[i][1]
		if void_hits.has(i):
			hitbox.hit_targets.append(hurtbox)
			continue
		var result := hurtbox.receive_hit(hitbox)
		if result != HurtboxComponent.Result.REJECTED:
			hitbox.record_hit(hurtbox, result)
			notes.append("%s → %s: %s" % [_label(hitbox), hurtbox.owner.name, HurtboxComponent.Result.keys()[result]])
	last_report = "틱 %d: %s" % [frame, " / ".join(notes)]
	print("[Arbiter] " + last_report)


## +1: a 승리, -1: b 승리, 0: 상쇄.
static func _compare(a: HitboxComponent, b: HitboxComponent) -> int:
	if a.attack_priority != b.attack_priority:
		return 1 if a.attack_priority > b.attack_priority else -1
	if a.attack_priority >= 3:
		# P3끼리: 먼저 입력(시작)한 궁극기 우선 — 진행 프레임이 큰 쪽이 먼저 시작했다
		var fa := _attack_frame(a)
		var fb := _attack_frame(b)
		if fa != fb:
			return 1 if fa > fb else -1
	return 0


static func _attack_frame(hitbox: HitboxComponent) -> int:
	var attack := hitbox.get_parent() as Attack
	return attack.frame if attack else 0


## 서로가 서로를 치는 두 후보인가 (동시 충돌).
static func _mutual(x: Array, y: Array) -> bool:
	return x[0].get_attacker() == y[1].owner and y[0].get_attacker() == x[1].owner


static func _notify_clash(attacker: Node, hitstop: int, reason: String) -> void:
	var fighter := attacker as Fighter
	if fighter:
		fighter.on_clash(hitstop, reason)


static func _label(hitbox: HitboxComponent) -> String:
	return "%s %s(P%d)" % [hitbox.get_attacker().name, hitbox.get_parent().name, hitbox.attack_priority]


static func _key(hit: Array) -> String:
	return "%s/%s/%s" % [hit[0].get_attacker().name, hit[0].get_path(), hit[1].owner.name]
