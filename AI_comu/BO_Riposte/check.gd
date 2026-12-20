extends "res://combat/combo_test.gd"

const DIR = "res://AI_comu/BO_Riposte/"
var rows := []
var texture: ImageTexture
var data: JSON

func bind_combo() -> void:
	var a: Attack = _player.o_b
	for n in range(1,5):
		var clip := SheetClip.new()
		clip.release = data
		clip.startup = PackedStringArray(["ready%d:fit" % n])
		clip.active = PackedStringArray(["hit%d:fit" % n])
		clip.recovery = PackedStringArray(["exit%d:fit" % n])
		_check(clip.problem(), clip.problem().is_empty())
		a.body_sheet = clip
		a.active_vfx = null # The sword edge is already painted into the candidate.
		a = a.chain_next

func _run() -> void:
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1280,720))
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR+"capture"))
	var play := "--play" in OS.get_cmdline_user_args()
	var im := Image.load_from_file(ProjectSettings.globalize_path(DIR+"body.png"))
	texture = ImageTexture.create_from_image(im)
	texture.take_over_path(DIR+"body.png")
	data = JSON.new()
	data.parse(FileAccess.get_file_as_string(DIR+"release.json"))
	data.take_over_path(DIR+"release.json")
	for distance in [90, 600]:
		if _level:
			_level.queue_free()
			await _frames(2)
		_level=load("res://levels/arena/arena.tscn").instantiate()
		root.add_child(_level)
		_player=_level.get_node("Actors/Player")
		_boss=_level.get_node("Actors/Boss")
		_player.position.x=400
		_boss.position.x=400+distance
		_player.rit_attack=null
		_boss.rit_attack=null
		_boss.test_behavior.mode=0
		_boss.test_behavior.recounter_chance=0
		await _frames(6)
		bind_combo()
		_player.body_sprite.z_index=1 # Keep the blade visible under contact sparks, above the target.
		if play:
			DisplayServer.window_set_title("PLYIN  /  BO     •     Z  ×  4     •     Esc")
			while not Input.is_key_pressed(KEY_ESCAPE):
				await process_frame
			quit()
			return
		var last: Attack
		var contacts := 0
		var launched := false
		var hits := {}
		var hp := _boss.health.hp
		for i in 180:
			var a := _player.attack
			if i>3 and not a:
				break
			if a:
				if a != last:
					print(a.name,"  start ",i, "  tempo ",_player.get_tempo())
					last = a
				if a.landed and not hits.has(a):
					hits[a]=true
					contacts+=1
					print("hit ", i, " frame ", a.frame, " stop ",_player.hitstop)
				var sprite := _player.body_sprite
				_check("body texture", sprite.texture==texture)
				var f := int(sprite.region_rect.position.x / 272) + 8*int(sprite.region_rect.position.y/248)
				_check("sheet frame %d" % f, f==a.body_sheet.frame_of(a,true))
				rows.append([distance,i,String(a.name),a.frame,f,_player.position.x,_player.position.y,_boss.position.x,_boss.position.y,_player.hitstop])
				launched = launched or not _boss.is_on_floor()
			if i==0 or (a and a.landed and a.chain_next and _player.hitstop==0):
				Input.action_press("player_attack")
			else:
				Input.action_release("player_attack")
			if distance==90 and DisplayServer.get_name()!="headless":
				RenderingServer.force_draw(false)
				var frame := root.get_texture().get_image().get_region(Rect2i(265,345,480,312))
				frame.save_png(DIR+"capture/%03d.png" % i)
			await physics_frame
		Input.action_release("player_attack")
		_check("contact count", contacts==(4 if distance==90 else 0))
		_check("launch", launched==(distance==90))
		_check("idle restored", _player.attack==null and _player.body_sprite.texture!=texture)
		print("damage ",hp-_boss.health.hp," hits ",contacts," launched ",launched)
	var out:=FileAccess.open(DIR+"timing.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(rows))
	out.close()
	print("BO CHECK ",_ok)
	quit(0 if _ok else 1)
