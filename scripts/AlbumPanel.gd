class_name AlbumPanel
extends Control
## Álbum de passageiros: contador por tipo, tiers travados como ??? (silhueta).

const TIER_NAMES: Dictionary = {
	1: "Comum",
	2: "Regular",
	3: "Premium",
	4: "Elite",
	5: "Lendário",
}

@onready var _content_label: Label = $Center/Panel/Margin/VBox/Scroll/ContentLabel
@onready var _close_button: Button = $Center/Panel/Margin/VBox/CloseButton


func _ready() -> void:
	visible = false
	_close_button.pressed.connect(hide_album)


func show_album() -> void:
	refresh()
	visible = true


func hide_album() -> void:
	visible = false


func refresh() -> void:
	var lines: Array[String] = []
	for tier in range(1, 6):
		if not GameManager.is_tier_unlocked(tier):
			lines.append("Tier %d — ??? (bloqueado)" % tier)
			continue
		lines.append("Tier %d — %s" % [tier, str(TIER_NAMES.get(tier, ""))])
		for passenger in GameManager.passenger_catalog:
			if passenger.tier != tier:
				continue
			var count: int = int(GameManager.album_counts.get(passenger.nome, 0))
			var suffix: String = ""
			for milestone in GameManager.balance.album_milestones:
				if count >= milestone:
					suffix = " ★"
			lines.append("  %s: %d embarques%s" % [passenger.nome, count, suffix])
	lines.append("")
	lines.append("Shiny: 1/200 (x5 bilhetes) · Marcos: 100/1.000")
	_content_label.text = "\n".join(lines)
