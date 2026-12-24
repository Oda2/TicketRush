class_name SkillNode
extends Button
## Botão comprável de um nó da árvore de habilidades.
## Mostra nome, ícone, custo e estado (desbloqueado / bloqueado / disponível).
## Não altera o estado do jogo: apenas emite purchase_requested para a SkillTree.

## Emitido quando o jogador clica em um nó disponível.
signal purchase_requested(skill: SkillData)

## Cores dos estados (feedback visual).
const COR_DESBLOQUEADO: Color = Color(0.72, 1.0, 0.78, 1.0)
const COR_BLOQUEADO: Color = Color(0.6, 0.6, 0.66, 0.85)
const COR_DISPONIVEL: Color = Color(1.0, 1.0, 1.0, 1.0)
const COR_SEM_MOEDAS: Color = Color(1.0, 1.0, 1.0, 0.8)
const COR_CUSTO_OK: Color = Color(1.0, 0.9, 0.45, 1.0)
const COR_CUSTO_FALTA: Color = Color(1.0, 0.45, 0.45, 1.0)
const COR_TEXTO_OK: Color = Color(0.62, 1.0, 0.68, 1.0)
const COR_TEXTO_BLOQUEADO: Color = Color(0.85, 0.55, 0.55, 1.0)

@onready var _icon: TextureRect = $Content/Row/Icon
@onready var _name_label: Label = $Content/Row/Texts/NameLabel
@onready var _cost_label: Label = $Content/Row/Texts/CostLabel

var _skill: SkillData


## Preenche o nó com os dados da habilidade (chamar após add_child).
func setup(skill: SkillData) -> void:
	_skill = skill
	if skill == null:
		return
	_name_label.text = skill.nome
	_icon.texture = skill.icone
	_icon.visible = skill.icone != null
	tooltip_text = "%s\n%s" % [skill.nome, skill.descricao]


## Atualiza o estado visual do botão.
func refresh_state(unlocked: bool, prerequisites_met: bool, can_afford: bool) -> void:
	if _skill == null:
		return

	_update_tooltip(unlocked, not unlocked)
	if unlocked:
		disabled = true
		modulate = COR_DESBLOQUEADO
		_cost_label.text = "Desbloqueado"
		_cost_label.modulate = COR_TEXTO_OK
	elif not prerequisites_met:
		disabled = true
		modulate = COR_BLOQUEADO
		_cost_label.text = "Bloqueado"
		if _skill.categoria == "forca":
			_cost_label.text += "\n" + _breakpoint_short(true)
		_cost_label.modulate = COR_TEXTO_BLOQUEADO
	else:
		disabled = false
		modulate = COR_DISPONIVEL if can_afford else COR_SEM_MOEDAS
		_cost_label.text = "Custo: %d" % _skill.custo
		if _skill.categoria == "forca":
			_cost_label.text += "\n" + _breakpoint_short(true)
		_cost_label.modulate = COR_CUSTO_OK if can_afford else COR_CUSTO_FALTA


func _breakpoint_short(preview: bool) -> String:
	if _skill == null or _skill.categoria != "forca":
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


func _update_tooltip(unlocked: bool, preview: bool) -> void:
	if _skill == null:
		return
	var detail: String = ""
	if _skill.categoria == "forca":
		var before_power: float = GameManager.get_click_power()
		var after_power: float = GameManager.get_click_power_with_skill(_skill) if preview else before_power
		var comum_before: int = _clicks_for_base(3, before_power)
		var comum_after: int = _clicks_for_base(3, after_power)
		var elite_before: int = _clicks_for_base(12, before_power)
		var elite_after: int = _clicks_for_base(12, after_power)
		if unlocked:
			detail = "\nComum: %d cliques · Elite: %d cliques" % [comum_before, elite_before]
		else:
			detail = "\nComum: %d → %d cliques · Elite: %d → %d cliques" % [comum_before, comum_after, elite_before, elite_after]
	tooltip_text = "%s\n%s%s" % [_skill.nome, _skill.descricao, detail]


## Feedback de compra negada (ex.: moedas insuficientes): pisca em vermelho.
func play_deny_feedback() -> void:
	modulate = Color(1.0, 0.45, 0.45, 1.0)
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate", COR_SEM_MOEDAS, 0.35)


func _on_pressed() -> void:
	if _skill == null:
		return
	purchase_requested.emit(_skill)
