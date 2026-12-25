class_name AlbumPanel
extends Control
## Álbum: passageiros (contador por tipo) + cartas por raridade
## (vista = silhueta, escolhida = desbloqueada), fragmentos e títulos.

const TIER_NAMES: Dictionary = {
	1: "Comum",
	2: "Regular",
	3: "Premium",
	4: "Elite",
	5: "Lendário",
}

@onready var _content_label: Label = $Center/Panel/Margin/VBox/Scroll/ContentLabel
@onready var _close_button: Button = $Center/Panel/Margin/VBox/CloseButton

var _highlight_tier: int = 0


var _fragment_buttons: Array[Button] = []


func _ready() -> void:
	visible = false
	_close_button.pressed.connect(hide_album)
	var vbox: VBoxContainer = $Center/Panel/Margin/VBox
	for bonus in ["reroll", "rara"]:
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 40)
		button.pressed.connect(_on_redeem_pressed.bind(bonus))
		vbox.add_child(button)
		vbox.move_child(button, _close_button.get_index())
		_fragment_buttons.append(button)
	GameManager.card_album_changed.connect(refresh)


func show_album() -> void:
	_highlight_tier = 0
	refresh()
	visible = true


func show_album_for_tier(tier: int) -> void:
	_highlight_tier = tier
	refresh()
	visible = true


func hide_album() -> void:
	visible = false


func refresh() -> void:
	var lines: Array[String] = []
	if _highlight_tier > 0:
		lines.append("★ Novo Tier %d desbloqueado! ★" % _highlight_tier)
		lines.append("")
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
	lines.append("")
	lines.append("== Álbum de Cartas ==")
	var title: String = GameManager.get_card_album_title()
	if not title.is_empty():
		lines.append("Título: %s" % title)
	for rarity in GameManager.CARD_RARITIES:
		var progress: Array[int] = GameManager.get_card_album_progress(rarity)
		lines.append("%s (%d/%d)" % [str(GameManager.CARD_RARITY_LABELS[rarity]), progress[0], progress[1]])
		for passive in GameManager.passive_catalog:
			if passive.raridade != rarity:
				continue
			if GameManager.card_album_chosen.has(passive.id):
				lines.append("  %s — %s" % [passive.nome, passive.descricao])
			elif GameManager.card_album_seen.has(passive.id):
				lines.append("  ??? (vista, ainda não escolhida)")
			else:
				lines.append("  ???")
	lines.append("")
	lines.append("Fragmentos: %d (100 = reroll grátis ou carta Rara garantida)" % GameManager.card_fragments)
	if not GameManager.card_fragment_bonus.is_empty():
		lines.append("Bônus ativo: %s" % ("reroll grátis" if GameManager.card_fragment_bonus == "reroll" else "carta Rara garantida"))
	_content_label.text = "\n".join(lines)
	_refresh_fragment_buttons()


func _refresh_fragment_buttons() -> void:
	var labels: Array[String] = ["Trocar 100 fragmentos: reroll grátis", "Trocar 100 fragmentos: carta Rara garantida"]
	for i in _fragment_buttons.size():
		_fragment_buttons[i].text = labels[i]
		_fragment_buttons[i].disabled = GameManager.card_fragments < GameManager.balance.card_fragment_cost \
			or not GameManager.card_fragment_bonus.is_empty()


func _on_redeem_pressed(bonus: String) -> void:
	if GameManager.redeem_card_fragments(bonus):
		refresh()
