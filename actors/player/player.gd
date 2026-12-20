extends PlayableFighter

## Plyin. 조작·슬롯 규칙은 PlayableFighter(보스와 같은 규격), 슬롯 표·수치는 player.tscn / player_tuning.cfg.
## 여기엔 Plyin만의 것(애니메이션)만 둔다.


func _enter_tree() -> void:
	Tuning.apply(self)


func _update_animation() -> void:
	if _play_hitstun_animation() or _play_attack_pose():
		return
	var animation := &"idle"
	if not is_on_floor():
		animation = &"jump"
	elif state == State.DASH:
		animation = &"run"  # 임시: 대시 애니메이션이 아직 없다 (색으로 구분)
	elif state != State.FREE:
		animation = &"idle"  # ARC 자세·SBS·가드 등 전용 그림이 아직 없는 상태
	elif velocity.x != 0.0 and _running:
		animation = &"run"
	elif velocity.x != 0.0:
		animation = &"walk"
	elif animation_player.assigned_animation == &"jump" \
			or (animation_player.assigned_animation == &"land" and animation_player.is_playing()):
		# 막 착지했으면 land를 끝까지 보여주고 idle로. 착지하며 움직이면 바로 walk/run.
		animation = &"land"
	if style == 1 and animation_player.has_animation(animation + "_b"):
		animation = StringName(animation + "_b")  # B = 빛의 검을 든 그림. 아직 없는 동작은 A 그림 그대로
	# assigned_animation은 재생이 끝나도 남아 있어서, 한 번만 도는 jump가 공중에서 다시 시작되지 않는다.
	if animation_player.assigned_animation != animation:
		animation_player.play(animation)
