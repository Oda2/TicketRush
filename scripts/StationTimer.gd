class_name StationTimer
extends Control
## Widget do timer da estação: label "Timer: X.Xs" + barra de progresso.
## Recebe o tempo via set_time() (chamado pelo HUD), sem acoplar à Station.

const LIMITE_ALERTA: float = 3.0
const COR_NORMAL: Color = Color(1.0, 1.0, 1.0, 1.0)
const COR_ALERTA: Color = Color(1.0, 0.45, 0.4, 1.0)

@onready var _label: Label = $VBox/TimerLabel
@onready var _bar: ProgressBar = $VBox/TimeBar


func _ready() -> void:
	set_time(0.0, 0.0)


## Atualiza o texto e a barra. total <= 0 indica que não há estação ativa.
func set_time(remaining: float, total: float) -> void:
	var safe_remaining: float = maxf(0.0, remaining)
	_label.text = "Timer: %.1fs" % safe_remaining
	if total > 0.0:
		_bar.value = clampf(safe_remaining / total, 0.0, 1.0)
	else:
		_bar.value = 0.0

	var running_out: bool = total > 0.0 and safe_remaining <= LIMITE_ALERTA
	var color: Color = COR_ALERTA if running_out else COR_NORMAL
	_label.modulate = color
	_bar.modulate = color
