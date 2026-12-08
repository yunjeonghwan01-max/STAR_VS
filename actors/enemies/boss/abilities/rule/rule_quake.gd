extends FollowStage

## RULE+ 두 번째 충격 (DETONATION 궁극기, 디렉터 2026-12-08): 착지 1초 뒤 바닥 전체가 한 번 더 요동치며 폭발.
## 판정 = 맵 전체 바닥 (FollowStage, skip 없음 — 직격을 맞은 상대도 다시 맞는다: 두 번 다 맞아야 다운).
## 판정 첫 프레임에 화면을 크게 흔들고, 판정 폭을 따라 바닥에 폭발 그림을 고르게 터뜨린다 (보스 페이즈 열기 색).

## 바닥에 터뜨릴 폭발 그림과 개수.
@export var blast: PackedScene
@export var blasts: int = 15
## 폭발 그림 크기 배율.
@export var blast_scale: float = 1.6
## 화면 흔들림 배율 (ShakeCamera.big).
@export var shake: float = 1.5


func _on_strike() -> void:
	ShakeCamera.big(get_tree(), shake)
	if blast == null:
		return
	var node := hitbox.get_node(^"CollisionShape2D") as CollisionShape2D
	var box := node.global_transform * node.shape.get_rect()
	for i in blasts:
		var x := lerpf(box.position.x, box.end.x, (i + 0.5) / blasts)
		Vfx.play(blast, Vector2(x, box.end.y - 20.0), self).scale *= blast_scale
