extends SceneTree

## 실제 게임 씬(app/main.tscn) 자가검사: 아레나의 Player·Boss가 전투 스크립트를 가진 채 인스턴스되고
## (에디터 저장으로 script = null 등이 덮어써지지 않았는지), 보스가 실제로 맞고 밀려나며, 보스 공격이 플라인에게 닿는지.
## 실행: godot --path . --headless -s res://levels/arena/arena_test.gd

var _ok := true


func _initialize() -> void:
	change_scene_to_file("res://app/main.tscn")
	_run.call_deferred()


func _run() -> void:
	while current_scene == null:  # 씬 전환은 다음 프레임에 일어난다
		await process_frame
	await _frames(3)
	var player := current_scene.get_node_or_null("Arena/Actors/Player")
	var boss := current_scene.get_node_or_null("Arena/Actors/Boss")
	_check("Player가 Fighter", player is Fighter)
	_check("Boss가 Fighter (script가 지워지지 않음)", boss is Fighter)
	if not (player is Fighter and boss is Fighter):
		_finish()
		return
	# RIT 신호는 무작위 — 이 테스트는 피격·적중만 본다
	player.rit_attack = null
	boss.rit_attack = null
	boss.get_node("TestBehavior").mode = 0  # 테스트 행동 명시 (보스 기본은 AI)
	_check("몸끼리는 통과 (바디 layer 0)", player.collision_layer == 0 and boss.collision_layer == 0)
	await _frames(20)

	# 플라인이 보스 앞에서 때리면 보스가 맞고 밀려난다
	player.position.x = boss.position.x - 90.0
	player.set_facing(1)
	var x: float = boss.position.x
	var hp: int = boss.health.hp
	player.start_attack(player.get_node("Combat/BO"))
	await _frames(40)
	_check("보스 피격 (HP %d → %d)" % [hp, boss.health.hp], boss.health.hp < hp)
	_check("보스 넉백 (x %.0f → %.0f)" % [x, boss.position.x], boss.position.x > x)

	# 보스 공격 요청 → 플라인에게 닿는다
	await _frames(60)
	hp = player.health.hp
	boss.get_node("TestBehavior").request_attack()
	await _frames(60)
	_check("보스 공격 적중 (플라인 HP %d → %d)" % [hp, player.health.hp], player.health.hp < hp)
	_finish()


func _finish() -> void:
	print("[ArenaTest] OK" if _ok else "[ArenaTest] FAIL")
	quit(0 if _ok else 1)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(label: String, condition: bool) -> void:
	if not condition:
		_ok = false
		print("[ArenaTest] 실패: %s" % label)
