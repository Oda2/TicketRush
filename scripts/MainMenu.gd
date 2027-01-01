class_name MainMenu
extends CanvasLayer
## Menu principal: iniciar jogo, habilidades, álbum, contratos, prestígio,
## upgrade infinito e configurações (onde mora o reset de progresso).

signal start_game_requested
signal skills_requested

@onready var _coins_label: Label = $Root/Center/Panel/Margin/VBox/Stats/CoinsLabel
@onready var _level_label: Label = $Root/Center/Panel/Margin/VBox/Stats/LevelLabel
@onready var _stations_label: Label = $Root/Center/Panel/Margin/VBox/Stats/StationsLabel
@onready var _contracts_label: Label = $Root/Center/Panel/Margin/VBox/ContractsLabel
@onready var _start_button: Button = $Root/Center/Panel/Margin/VBox/StartButton
@onready var _skills_button: Button = $Root/Center/Panel/Margin/VBox/SkillsButton
@onready var _album_button: Button = $Root/Center/Panel/Margin/VBox/ExtraButtons/AlbumButton
@onready var _meta_button: Button = $Root/Center/Panel/Margin/VBox/ExtraButtons/MetaButton
@onready var _prestige_button: Button = $Root/Center/Panel/Margin/VBox/ExtraButtons/PrestigeButton
@onready var _infinite_button: Button = $Root/Center/Panel/Margin/VBox/ExtraButtons/InfiniteButton
@onready var _reroll_button: Button = $Root/Center/Panel/Margin/VBox/RerollContractButton
@onready var _settings_button: Button = $Root/Center/Panel/Margin/VBox/SettingsButton
@onready var _settings_panel: SettingsPanel = $SettingsPanel
@onready var _panel: PanelContainer = $Root/Center/Panel
@onready var _title: Label = $Root/Center/Panel/Margin/VBox/Title
@onready var _album_panel: AlbumPanel = $Root/AlbumPanel
@onready var _meta_panel: MetaPanel = $Root/MetaPanel


func _ready() -> void:
	GameManager.coins_changed.connect(_on_progress_changed)
	GameManager.level_changed.connect(_on_progress_changed)
	GameManager.contracts_changed.connect(refresh)
	GameManager.album_changed.connect(refresh)
	GameManager.seals_changed.connect(_on_seals_changed)
	GameManager.conductor_changed.connect(_on_conductor_changed)
	_start_button.pressed.connect(_on_start_button_pressed)
	_skills_button.pressed.connect(_on_skills_button_pressed)
	_album_button.pressed.connect(_on_album_button_pressed)
	_meta_button.pressed.connect(_on_meta_button_pressed)
	_prestige_button.pressed.connect(_on_prestige_button_pressed)
	_infinite_button.pressed.connect(_on_infinite_button_pressed)
	_reroll_button.pressed.connect(_on_reroll_button_pressed)
	_settings_button.pressed.connect(_on_settings_button_pressed)
	_settings_panel.reset_requested.connect(_on_reset_confirmed)
	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_theme()
	_apply_responsive_layout()
	refresh()


## Visual de estação: painel tinta/latão, estatísticas em chips de
## bilhete, ação principal em latão e secundárias discretas.
func _apply_theme() -> void:
	_panel.add_theme_stylebox_override("panel", UiTheme.panel_style())
	UiTheme.style_title(_title, 56)
	var eyebrow: Label = get_node_or_null("Root/Center/Panel/Margin/VBox/Eyebrow") as Label
	if eyebrow != null:
		UiTheme.style_eyebrow(eyebrow)
	var subtitle: Label = get_node_or_null("Root/Center/Panel/Margin/VBox/Subtitle") as Label
	if subtitle != null:
		UiTheme.style_body(subtitle, 14, UiTheme.PAPER_DIM)
		subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for chip in [_coins_label, _level_label, _stations_label]:
		chip.add_theme_stylebox_override("normal", UiTheme.chip_style())
		chip.add_theme_color_override("font_color", UiTheme.PAPER)
		chip.add_theme_font_size_override("font_size", 15)
	UiTheme.apply_button(_start_button, "primary", 24)
	UiTheme.apply_button(_skills_button, "secondary", 20)
	for button in [_album_button, _meta_button, _prestige_button, _infinite_button]:
		UiTheme.apply_button(button, "ghost", 14)
	UiTheme.apply_button(_reroll_button, "ghost", 13)
	UiTheme.apply_button(_settings_button, "ghost", 15)
	_contracts_label.add_theme_stylebox_override("normal", UiTheme.card_style(UiTheme.PANEL_SOFT, UiTheme.LINE_SOFT, 12))
	UiTheme.style_body(_contracts_label, 13, UiTheme.PAPER_DIM)


## Menu maior e adaptado à tela: painel, título e botões escalam com a
## janela (celular estreito encolhe sem cortar; tela grande cresce).
func _apply_responsive_layout() -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0:
		return
	var scale_factor: float = clampf(minf(viewport_size.x / 1280.0, viewport_size.y / 720.0), 0.72, 1.30)
	var panel_width: float = clampf(viewport_size.x * 0.62, 430.0, 880.0)
	_panel.custom_minimum_size = Vector2(panel_width, 0.0)
	_title.add_theme_font_size_override("font_size", int(round(56.0 * scale_factor)))
	_start_button.custom_minimum_size = Vector2(0.0, 68.0 * scale_factor)
	_start_button.add_theme_font_size_override("font_size", int(round(25.0 * scale_factor)))
	_skills_button.custom_minimum_size = Vector2(0.0, 54.0 * scale_factor)
	_skills_button.add_theme_font_size_override("font_size", int(round(19.0 * scale_factor)))
	for button in [_album_button, _meta_button, _prestige_button, _infinite_button, _settings_button]:
		button.custom_minimum_size = Vector2(0.0, 48.0 * scale_factor)


func refresh() -> void:
	_coins_label.text = "Moedas: %d" % GameManager.coins
	_level_label.text = "Condutor: Nv. %d" % GameManager.conductor_level
	_stations_label.text = "Estações: %d · Selos: %d" % [GameManager.stations_completed, GameManager.seals]
	_refresh_contracts()
	_refresh_extra_buttons()
	if _album_panel != null and _album_panel.visible:
		_album_panel.refresh()
	if _meta_panel != null and _meta_panel.visible:
		_meta_panel.refresh()
	var animated_background: CanvasItem = get_node_or_null("Root/AnimatedBackground") as CanvasItem
	if animated_background != null:
		animated_background.queue_redraw()


func _refresh_contracts() -> void:
	if not GameManager.can_use_contracts():
		_contracts_label.text = "Contratos: desbloqueia no Nv. 4"
		_reroll_button.disabled = true
		return
	GameManager.refresh_contracts_if_needed()
	var lines: Array[String] = ["Contratos:"]
	for contract in GameManager.contracts:
		var daily_prefix: String = "[Diário] " if bool(contract.get("diario", false)) else ""
		lines.append("%s%s (%d/%d)" % [daily_prefix, str(contract.get("descricao", "")), int(contract.get("progresso", 0)), int(contract.get("alvo", 1))])
	_contracts_label.text = "\n".join(lines)
	_reroll_button.disabled = GameManager.daily_contract_rerolled


func _refresh_extra_buttons() -> void:
	if GameManager.can_use_album():
		_album_button.text = "Álbum"
		_album_button.disabled = false
	else:
		_album_button.text = "Álbum (Nv. %d)" % GameManager.get_album_unlock_level()
		_album_button.disabled = true
	_prestige_button.disabled = not GameManager.can_prestige()
	if GameManager.can_prestige():
		_prestige_button.text = "Nova Linha (+%d Selos)" % GameManager.get_prestige_reward()
	else:
		_prestige_button.text = "Nova Linha (Est. 50 / Nv. %d)" % GameManager.get_conductor_level_cap()
	_infinite_button.text = "Força Infinita +2%% (%d moedas)" % GameManager.get_infinite_forca_cost()
	_infinite_button.disabled = GameManager.coins < GameManager.get_infinite_forca_cost()


func _on_progress_changed(_value: int) -> void:
	refresh()


func _on_seals_changed(_value: int) -> void:
	refresh()


func _on_conductor_changed(_level: int, _xp: int) -> void:
	refresh()


func _on_start_button_pressed() -> void:
	start_game_requested.emit()


func _on_skills_button_pressed() -> void:
	skills_requested.emit()


func _on_album_button_pressed() -> void:
	if not GameManager.can_use_album():
		return
	_album_panel.show_album()


func show_album_for_tier(tier: int) -> void:
	if not GameManager.can_use_album():
		return
	_album_panel.show_album_for_tier(tier)


func _on_meta_button_pressed() -> void:
	_meta_panel.show_panel()


func _on_prestige_button_pressed() -> void:
	if GameManager.prestige():
		refresh()


func _on_infinite_button_pressed() -> void:
	if GameManager.buy_infinite_forca():
		refresh()


func _on_reroll_button_pressed() -> void:
	if GameManager.reroll_daily_contract():
		refresh()


func _on_settings_button_pressed() -> void:
	_settings_panel.show_settings()


## Reset confirmado duas vezes no painel: backup do save antes de apagar.
## As configurações (Settings) não são tocadas.
func _on_reset_confirmed() -> void:
	var backed_up: bool = SaveSystem.backup_before_reset()
	GameManager.reset_progress()
	SaveSystem.delete_save()
	_settings_panel.show_status(
		"Progresso reiniciado. Backup do save anterior guardado." if backed_up
		else "Progresso reiniciado.")
	if _album_panel != null:
		_album_panel.hide_album()
	if _meta_panel != null:
		_meta_panel.hide_panel()
	refresh()
