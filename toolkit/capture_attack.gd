extends SceneTree

## 기술 하나를 실제 아레나에서 쓰고 공격 프레임마다 화면을 저장한다 (창이 잠깐 뜸, 헤드리스 불가). V 비교 후보가 있으면 후보마다.
## 보통 .claude/kinetic/kinetic.py film이 부르고, 그 결과를 한 장의 그림 띠로 모은다.
## 실행: godot --path . -s res://toolkit/capture_attack.gd -- <결과 폴더> <기술 노드 이름> [boss] [chain] [every] [air=픽셀] [gap=픽셀] [tail=프레임]
##   boss = 보스의 기술 / chain = 맞히면 다음 타(chain_next)로 바로 이어감 / air = 시작 높이 / gap = 상대와의 거리 (기본 750, 맞히는 장면은 100 안팎)
##   every = 히트스톱 동안에도 매 프레임 (기술과 따로 흐르는 투사체) / tail = 기술이 끝난 뒤 더 찍을 프레임 (기본 5)

## 노드들의 _process가 끝나고 다시 그리기 요청까지 처리된 뒤에 부른다. 창이 가려지면 엔진이 그리기를 멈추므로 직접 그린다.
class Camera extends Node:
	signal shot(image: Image)
	func _ready() -> void:
		process_priority = 1000
	func _process(_delta: float) -> void:
		_shoot.call_deferred()
	func _shoot() -> void:
		RenderingServer.force_draw(false)
		shot.emit(get_viewport().get_texture().get_image())


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var options := {"air": 0.0, "gap": 750.0, "tail": 5.0}
	for arg in args.slice(2):
		if "=" in arg:
			options[arg.get_slice("=", 0)] = float(arg.get_slice("=", 1))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_physics_steps_per_frame = 1  # 저장이 느려도 프레임을 건너뛰지 않게
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)  # 찍는 동안 누른 키·패드가 장면에 섞이지 않게
	var level: Node = load("res://levels/arena/arena.tscn").instantiate()
	root.add_child(level)
	var toolkit: Node = load("res://toolkit/toolkit.tscn").instantiate()
	root.add_child(toolkit)
	var camera := Camera.new()
	root.add_child(camera)
	var user: PlayableFighter = level.get_node(^"Actors/Boss" if "boss" in args else ^"Actors/Player")
	var foe: PlayableFighter = level.get_node(^"Actors/Player" if "boss" in args else ^"Actors/Boss")
	for fighter: PlayableFighter in [user, foe]:
		fighter.test_behavior.mode = 0
		fighter.rit_chance_full_hp = 0.0
		fighter.rit_chance_low_hp = 0.0
		fighter.set_tempo(Vector4.ONE)
	var attack := user.get_node_or_null("Combat/" + args[1]) as Attack
	if attack == null:
		print("[Capture] 기술 %s 없음" % args[1])
		quit(1)
		return
	var floor_y := user.position.y
	var log := []
	if toolkit.compare_attack != StringName(args[1]):
		toolkit.compare_values = [] as Array[Dictionary]  # 다른 기술의 수치
	for v in toolkit.compare_count() + 1:
		if v > 0:
			toolkit.compare_attack = StringName(args[1])
			toolkit.cycle_body()
		user.position = Vector2(400, floor_y)
		foe.position = Vector2(400 + options.gap, foe.position.y)
		for i in 70:
			await physics_frame
		user.position.y -= options.air
		user.set_facing(1)
		user.fill_ult()
		attack.cooldown_left = 0
		if not user.start_attack(attack):
			print("[Capture] %s를 시작할 수 없음 (거리·자원·공중 조건 확인)" % args[1])
			quit(1)
			return
		var last := ""
		var after := 0
		while after < options.tail:
			var image: Image = await camera.shot
			if "chain" in args and user.attack and user.attack.landed and user.attack.chain_next and user.hitstop == 0:
				user.start_attack(user.attack.chain_next)
			var now := user.attack
			var key := "%s %d" % [now.name, now.frame] if now else "끝 %d" % after
			if now == null:
				after += 1
			if key == last and not "every" in args:
				continue
			last = key
			var file := "v%d_%03d.png" % [v, log.filter(func(e: Dictionary) -> bool: return e.v == v).size()]
			image.save_png(out.path_join(file))
			log.append({"v": v, "file": file, "attack": String(now.name) if now else "", "frame": now.frame if now else 0,
				"phase": Attack.Phase.keys()[now.phase] if now else "END", "x": user.global_position.x, "y": user.global_position.y, "foe_x": foe.global_position.x})
	var file := FileAccess.open(out.path_join("log.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(log))
	file.close()
	print("[Capture] %d장" % log.size())
	quit()
