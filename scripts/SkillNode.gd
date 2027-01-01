class_name SkillNode
extends Button
## Botão comprável da árvore (indicador, linha, vagão ou regra).
## Mostra nome, ícone, estado (boss/nível/pré-requisito/moedas) e tooltip.

signal purchase_requested(skill: SkillData)

const COR_DESBLOQUEADO: Color = Color(0.72, 1.0, 0.78, 1.0)
const COR_BLOQUEADO: Color = Color(0.6, 0.6, 0.66, 0.85)
const COR_DISPONIVEL: Color = Color(1.0, 1.0, 1.0, 1.0)
const COR_SEM_MOEDAS: Color = Color(1.0, 1.0, 1.0, 0.8)
const COR_CUSTO_OK: Color = Color(1.0, 0.9, 0.45, 1.0)
const COR_CUSTO_FALTA: Color = Color(1.0, 0.45, 0.45, 1.0)
const COR_TEXTO_OK: Color = Color(0.62, 1.0, 0.68, 1.0)
const COR_TEXTO_BLOQUEADO: Color = Color(0.85, 0.55, 0.55, 1.0)
const COR_NIVEL: Color = Color(0.62, 0.64, 0.7, 0.85)
const COR_FUNDACAO: Color = Color(0.95, 0.72, 0.95, 0.9)

@onready var _icon: TextureRect = $Content/Row/Icon
@onready var _name_label: Label = $Content/Row/Texts/NameLabel
@onready var _cost_label: Label = $Content/Row/Texts/CostLabel

var _skill: SkillData


func setup(skill: SkillData) -> void:
	_skill = skill
	if skill == null:
		return
	_name_label.text = skill.nome
	_name_label.add_theme_font_size_override("font_size", 15)
	_name_label.add_theme_color_override("font_color", UiTheme.PAPER)
	_cost_label.add_theme_font_size_override("font_size", 12)
	_icon.texture = skill.icone
	_icon.visible = skill.icone != null
	_update_tooltip(false)


## Compatibilidade com o fluxo antigo (recalcula a partir do GameManager).
func refresh_state(unlocked: bool, _prerequisites_met: bool, _can_afford: bool) -> void:
	refresh_skill(unlocked)


func refresh_skill(unlocked: bool) -> void:
	if _skill == null:
		return
	var can_buy: bool = GameManager.can_purchase_skill(_skill)
	var reason: String = GameManager.get_skill_lock_reason(_skill)
	var tooltip_reason: String = GameManager.get_skill_lock_reason(_skill)
	_update_tooltip(unlocked)
	if unlocked:
		disabled = true
		modulate = Color.WHITE
		_apply_state_style(UiTheme.SIGNAL, Color(0.08, 0.2, 0.14, 0.95))
		_cost_label.text = "Desbloqueado"
		_cost_label.modulate = COR_TEXTO_OK
		return
	disabled = not can_buy
	if can_buy:
		_apply_state_style(UiTheme.BRASS, Color(0.16, 0.15, 0.08, 0.97), true)
	elif reason.begins_with("Custo"):
		_apply_state_style(Color(0.92, 0.45, 0.4, 0.55), UiTheme.PANEL_RAISED)
	else:
		_apply_state_style(UiTheme.LINE_SOFT, Color(0.06, 0.09, 0.14, 0.9))
	if reason.begins_with("Nv."):
		modulate = Color(1,1,1,0.82)
		_cost_label.modulate = COR_NIVEL
	elif reason.begins_with("Requer") or reason.begins_with("Boss") or reason.begins_with("Capstone"):
		modulate = Color(1,1,1,0.82)
		_cost_label.modulate = COR_FUNDACAO
	elif reason.begins_with("Custo"):
		if can_buy:
			modulate = Color.WHITE
			_cost_label.modulate = COR_CUSTO_OK
		else:
			modulate = Color(1,1,1,0.92)
			_cost_label.modulate = COR_CUSTO_FALTA
	else:
		modulate = Color(1,1,1,0.72)
		_cost_label.modulate = COR_TEXTO_BLOQUEADO
	_cost_label.text = reason if reason != "" else ("Custo: %d" % _skill.custo)
	if tooltip_reason == "":
		tooltip_reason = "Disponível"


## Cartão do nó: faixa de estado à esquerda, fundo tinta e brilho
## quando comprável. O estado também vai no texto do custo (não só cor).
func _apply_state_style(accent: Color, bg: Color, glow: bool = false) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = bg.lightened(0.06) if state == "hover" else bg
		style.border_color = accent
		style.border_width_left = 5
		style.border_width_top = 1
		style.border_width_right = 1
		style.border_width_bottom = 1
		style.set_corner_radius_all(12)
		if glow and state != "disabled":
			style.shadow_color = Color(0.98, 0.72, 0.25, 0.35)
			style.shadow_size = 10
			style.shadow_offset = Vector2(0, 2)
		if state == "focus":
			style.border_color = UiTheme.BRASS
			style.set_border_width_all(2)
			style.border_width_left = 5
		add_theme_stylebox_override(state, style)


func _breakpoint_short(preview: bool) -> String:
	if _skill == null or _skill.tipo != "indicador" or _skill.categoria != "forca":
		return ""
	var before_power: float = GameManager.get_click_power()
	var after_power: float = GameManager.get_click_power_with_skill(_skill) if preview else before_power
	var before: int = _clicks_for_base(3, before_power)
	var after: int = _clicks_for_base(3, after_power)
	if before != after:
		return "Comum %d→%d" % [before, after]
	var elite_before: int = _clicks_for_base(12, before_power)
	var elite_after: int = _clicks_for_base(12, after_power)
	if elite_before != elite_after:
		return "Elite %d→%d" % [elite_before, elite_after]
	return "Comum %d" % before


func _clicks_for_base(cliques_base: int, click_power: float) -> int:
	var hp: float = GameManager.get_passenger_hp_max(cliques_base)
	var damage: float = GameManager.balance.dano_base_clique * maxf(0.01, click_power)
	return maxi(1, ceili(hp / maxf(0.01, damage)))


func _update_tooltip(unlocked: bool) -> void:
	if _skill == null:
		return
	var lines: Array[String] = [_skill.nome, _skill.descricao]
	if _skill.tipo == "indicador" and _skill.categoria == "forca":
		var before_power: float = GameManager.get_click_power()
		var after_power: float = GameManager.get_click_power_with_skill(_skill) if not unlocked else before_power
		var comum_before: int = _clicks_for_base(3, before_power)
		var comum_after: int = _clicks_for_base(3, after_power)
		var elite_before: int = _clicks_for_base(12, before_power)
		var elite_after: int = _clicks_for_base(12, after_power)
		if unlocked:
			lines.append("Comum: %d cliques · Elite: %d cliques" % [comum_before, elite_before])
		else:
			lines.append("Comum: %d → %d cliques · Elite: %d → %d cliques" % [comum_before, comum_after, elite_before, elite_after])
	if _skill.tipo == "indicador":
		if _skill.nivel_requisito > 1:
			lines.append("Rank %d/15 · Maestria pós-prestígio · Nv. %d" % [_skill.rank, _skill.nivel_requisito])
		else:
			lines.append("Rank %d/15 · livre (só moedas)" % _skill.rank)
	elif _skill.tipo == "vagao":
		lines.append("Assentos: %d -> %d · Nv. %d" % [GameManager.get_base_seat_capacity(), GameManager.get_base_seat_capacity() + 10, _skill.nivel_requisito])
	elif _skill.tipo == "linha":
		var tier: int = _skill.tier_desbloqueado
		var gain: int = GameManager.get_tier_ticket_gain_percent(tier)
		lines.append("Tier %d: +%d%% bilhetes/passageiro" % [tier, gain])
		var names: Array[String] = GameManager.get_passenger_names_for_tier(tier)
		if GameManager.is_tier_unlocked(tier):
			lines.append("Passageiros: %s" % " · ".join(names))
		else:
			var silhouettes: Array[String] = []
			for _i in names.size():
				silhouettes.append("???")
			lines.append("Novos passageiros: %s" % " · ".join(silhouettes))
	elif _skill.tipo == "regra":
		lines.append("Ramo: %s · Custo crescente em moedas (próxima regra: %d)" % [_skill.ramo.capitalize(), GameManager.get_skill_cost(_skill)])
	if _skill.payback_estacoes > 0.0:
		lines.append("Payback estimado: ~%.1f estações" % _skill.payback_estacoes)
	if not unlocked:
		lines.append("Status: " + GameManager.get_skill_lock_reason(_skill))
	tooltip_text = "\n".join(lines)


func play_deny_feedback() -> void:
	modulate = Color(1.0, 0.45, 0.45, 1.0)
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate", COR_SEM_MOEDAS, 0.35)


func _on_pressed() -> void:
	if _skill == null:
		return
	purchase_requested.emit(_skill)
