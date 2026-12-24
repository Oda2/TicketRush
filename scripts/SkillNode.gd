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

	if unlocked:
		disabled = true
		modulate = COR_DESBLOQUEADO
		_cost_label.text = "Desbloqueado"
		_cost_label.modulate = COR_TEXTO_OK
	elif not prerequisites_met:
		disabled = true
		modulate = COR_BLOQUEADO
		_cost_label.text = "Bloqueado"
		_cost_label.modulate = COR_TEXTO_BLOQUEADO
	else:
		disabled = false
		modulate = COR_DISPONIVEL if can_afford else COR_SEM_MOEDAS
		_cost_label.text = "Custo: %d" % _skill.custo
		_cost_label.modulate = COR_CUSTO_OK if can_afford else COR_CUSTO_FALTA


## Feedback de compra negada (ex.: moedas insuficientes): pisca em vermelho.
func play_deny_feedback() -> void:
	modulate = Color(1.0, 0.45, 0.45, 1.0)
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate", COR_SEM_MOEDAS, 0.35)


func _on_pressed() -> void:
	if _skill == null:
		return
	purchase_requested.emit(_skill)
