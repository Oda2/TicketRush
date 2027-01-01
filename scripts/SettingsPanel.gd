class_name SettingsPanel
extends CanvasLayer
## Menu de configurações: áudio (master/música/SFX/mudo), janela desktop
## (resolução, tela cheia, VSync, limite de FPS), visual/acessibilidade
## (qualidade de partículas, reduzir animações, mostrar nomes) e a zona de
## perigo com o reset de progresso (confirmação dupla; quem escuta
## reset_requested faz backup + reset + apaga o save).
## A UI é construída em código; processa mesmo com o jogo pausado.

signal reset_requested
signal closed

var _master_slider: HSlider
var _music_slider: HSlider
var _sfx_slider: HSlider
var _mute_check: CheckBox
var _resolution_option: OptionButton
var _fullscreen_check: CheckBox
var _vsync_check: CheckBox
var _fps_option: OptionButton
var _particle_option: OptionButton
var _reduce_check: CheckBox
var _names_check: CheckBox
var _status_label: Label
var _first_dialog: ConfirmationDialog
var _second_dialog: ConfirmationDialog
var _syncing: bool = false
var _section_box: VBoxContainer


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()
	Settings.settings_changed.connect(_sync_controls)


func show_settings() -> void:
	_sync_controls()
	_status_label.text = ""
	visible = true


func hide_settings() -> void:
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


## Feedback depois do reset (chamado por quem executou o reset).
func show_status(text: String) -> void:
	_status_label.text = text


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(660, 0)
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style())
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	panel.add_child(margin)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 560)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vbox)

	var eyebrow := Label.new()
	eyebrow.text = "BILHETERIA · AJUSTES DO CONDUTOR"
	UiTheme.style_eyebrow(eyebrow)
	vbox.add_child(eyebrow)
	var title := Label.new()
	title.text = "Configurações"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_title(title, 36)
	vbox.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Áudio, janela e visual — tudo salvo neste aparelho."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_body(subtitle, 13, UiTheme.PAPER_FAINT)
	vbox.add_child(subtitle)

	_add_section(vbox, "Áudio")
	_master_slider = _add_volume_row(vbox, "Volume geral", Settings.set_master_volume)
	_music_slider = _add_volume_row(vbox, "Música", Settings.set_music_volume)
	_sfx_slider = _add_volume_row(vbox, "Efeitos (SFX)", Settings.set_sfx_volume)
	_mute_check = _add_check(vbox, "Silenciar tudo", Settings.set_muted)

	_add_section(vbox, "Janela (PC)")
	_resolution_option = OptionButton.new()
	UiTheme.style_option(_resolution_option)
	for resolution in Settings.RESOLUTIONS:
		_resolution_option.add_item("%d × %d" % [resolution.x, resolution.y])
	_resolution_option.item_selected.connect(func(index: int) -> void:
		if not _syncing:
			Settings.set_resolution_index(index))
	_target(vbox).add_child(_labeled_row("Resolução", _resolution_option))
	_fullscreen_check = _add_check(vbox, "Tela cheia", Settings.set_fullscreen)
	_vsync_check = _add_check(vbox, "VSync", Settings.set_vsync)
	_fps_option = OptionButton.new()
	UiTheme.style_option(_fps_option)
	for fps in [0, 30, 60, 120]:
		_fps_option.add_item("Sem limite" if fps == 0 else "%d FPS" % fps)
	_fps_option.item_selected.connect(func(index: int) -> void:
		if not _syncing:
			Settings.set_fps_limit([0, 30, 60, 120][index]))
	_target(vbox).add_child(_labeled_row("Limite de FPS", _fps_option))
	if not Settings.is_desktop():
		_resolution_option.disabled = true
		_fullscreen_check.disabled = true
		_vsync_check.disabled = true
		var note := Label.new()
		note.text = "Resolução/tela cheia só no PC; aqui a janela segue o aparelho."
		note.add_theme_font_size_override("font_size", 12)
		UiTheme.style_body(note, 12, UiTheme.PAPER_FAINT)
		_target(vbox).add_child(note)

	_add_section(vbox, "Visual e acessibilidade")
	_particle_option = OptionButton.new()
	UiTheme.style_option(_particle_option)
	for label in ["Baixa", "Média", "Alta"]:
		_particle_option.add_item(label)
	_particle_option.item_selected.connect(func(index: int) -> void:
		if not _syncing:
			Settings.set_particle_quality(index))
	_target(vbox).add_child(_labeled_row("Partículas (fumaça e efeitos)", _particle_option))
	_reduce_check = _add_check(vbox, "Reduzir animações", Settings.set_reduce_animations)
	_names_check = _add_check(vbox, "Mostrar nomes dos passageiros", Settings.set_show_names)

	_add_section(vbox, "Ajuda")
	var tutorial_button := Button.new()
	tutorial_button.name = "ReplayTutorialButton"
	tutorial_button.text = "Rever tutorial"
	tutorial_button.custom_minimum_size = Vector2(0, 44)
	UiTheme.apply_button(tutorial_button, "secondary", 15)
	tutorial_button.pressed.connect(func() -> void:
		GameManager.restart_tutorial()
		show_status("Tutorial reativado: ele aparece ao voltar ao menu principal."))
	_target(vbox).add_child(tutorial_button)

	_add_section(vbox, "Zona de perigo")
	var danger_note := Label.new()
	danger_note.text = "Reiniciar apaga moedas, níveis, estações, habilidades e álbum. Um backup do save atual é guardado antes."
	danger_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	danger_note.add_theme_font_size_override("font_size", 13)
	UiTheme.style_body(danger_note, 13, Color(1, 0.82, 0.78, 0.95))
	_target(vbox).add_child(danger_note)

	var reset_button := Button.new()
	reset_button.name = "ResetProgressButton"
	reset_button.text = "Reiniciar Progresso"
	reset_button.custom_minimum_size = Vector2(0, 46)
	UiTheme.apply_button(reset_button, "danger", 15)
	reset_button.pressed.connect(func() -> void: _first_dialog.popup_centered())
	_target(vbox).add_child(reset_button)

	_section_box = null
	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.style_body(_status_label, 13, UiTheme.SIGNAL)
	vbox.add_child(_status_label)

	var close_button := Button.new()
	close_button.name = "CloseButton"
	close_button.text = "Fechar"
	close_button.custom_minimum_size = Vector2(0, 50)
	UiTheme.apply_button(close_button, "primary", 17)
	close_button.pressed.connect(hide_settings)
	vbox.add_child(close_button)

	_first_dialog = _make_dialog(
		"Reiniciar Progresso",
		"Isso apagará todas as moedas, níveis, estações e habilidades desbloqueadas. Deseja continuar?",
		"Continuar")
	_first_dialog.confirmed.connect(func() -> void:
		_first_dialog.hide()
		_second_dialog.popup_centered())
	add_child(_first_dialog)

	_second_dialog = _make_dialog(
		"Tem certeza absoluta?",
		"Última chance: o progresso volta ao zero. Um backup do save atual será guardado antes de apagar.",
		"Apagar tudo")
	_second_dialog.confirmed.connect(func() -> void: reset_requested.emit())
	add_child(_second_dialog)


func _make_dialog(dialog_title: String, text: String, ok_text: String) -> ConfirmationDialog:
	var dialog := ConfirmationDialog.new()
	dialog.title = dialog_title
	dialog.dialog_text = text
	dialog.ok_button_text = ok_text
	dialog.cancel_button_text = "Cancelar"
	dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	return dialog


## Cada seção vira um cartão; os controles seguintes entram nele
## (os helpers redirecionam o pai quando ele é a raiz do painel).
func _add_section(parent: VBoxContainer, text: String) -> void:
	var danger: bool = text == "Zona de perigo"
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.card_style(
		UiTheme.DANGER_PANEL if danger else UiTheme.PANEL_RAISED,
		Color(0.92, 0.36, 0.32, 0.55) if danger else UiTheme.LINE_SOFT, 16))
	parent.add_child(card)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 20)
	for side in ["margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 14)
	card.add_child(margin)
	_section_box = VBoxContainer.new()
	_section_box.add_theme_constant_override("separation", 10)
	margin.add_child(_section_box)
	_section_box.add_child(UiTheme.section_header(text, UiTheme.DANGER if danger else UiTheme.BRASS))


func _target(parent: VBoxContainer) -> VBoxContainer:
	return _section_box if _section_box != null else parent


func _labeled_row(text: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(240, 0)
	UiTheme.style_body(label, 15, UiTheme.PAPER)
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


func _add_volume_row(parent: VBoxContainer, text: String, setter: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	UiTheme.style_slider(slider)
	slider.custom_minimum_size = Vector2(0, 28)
	slider.value_changed.connect(func(value: float) -> void:
		if not _syncing:
			setter.call(value))
	_target(parent).add_child(_labeled_row(text, slider))
	return slider


func _add_check(parent: VBoxContainer, text: String, setter: Callable) -> CheckBox:
	var check := CheckBox.new()
	check.text = text
	UiTheme.style_check(check)
	check.toggled.connect(func(pressed: bool) -> void:
		if not _syncing:
			setter.call(pressed))
	_target(parent).add_child(check)
	return check


## Reflete os valores atuais nos controles sem disparar os setters.
func _sync_controls() -> void:
	if _master_slider == null:
		return
	_syncing = true
	_master_slider.value = Settings.master_volume
	_music_slider.value = Settings.music_volume
	_sfx_slider.value = Settings.sfx_volume
	_mute_check.button_pressed = Settings.muted
	_resolution_option.selected = Settings.resolution_index
	_fullscreen_check.button_pressed = Settings.fullscreen
	_vsync_check.button_pressed = Settings.vsync
	_fps_option.selected = [0, 30, 60, 120].find(Settings.fps_limit)
	_particle_option.selected = Settings.particle_quality
	_reduce_check.button_pressed = Settings.reduce_animations
	_names_check.button_pressed = Settings.show_names
	_syncing = false
