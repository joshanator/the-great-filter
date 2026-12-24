class_name MainHUD
extends Control

## Full carved stone-and-gold Steam PC HUD for The Great Filter:
##   - Resource bar + live yields + AP pips + Population Class strip
##   - Always-visible Active Research Progress Strip (makes Insight 100% clear!)
##   - Floating Over-Hex Staffing Widgets (◀ 1/3 ▶ right above every 3D structure!)
##   - Extinction Horizon radar + 6-Vector Risk Telemetry
##   - Interactive Card Hand + Shop, Branching Visual Tech Tree & Age Reformation modals
##   - Dramatic Run Summary / Extinction Epitaph overlay transitioning into the 3D DNA Helix!

signal open_genome_requested()
signal open_home_requested()
signal open_codex_requested(tab: String)
signal open_settings_requested()
signal rematch_run_requested(region_id: String, ascension_tier: int, custom_seed: int, seed_label: String, is_daily: bool)
signal card_selected_for_preview(hand_index: int)

const GameIconsScript := preload("res://src/ui/game_icons.gd")

var state: GameState
var diorama: DioramaWorld
var sfx: Node
var settings: SettingsManager
var audio_mute_btn: Button
var menu_seed_btn: Button
var _last_ended_summary: Dictionary = {}

var armed_card_index: int = -1
var selected_hex: Vector2i = Vector2i(999, 999)
var hovered_hex: Vector2i = Vector2i(999, 999)
var _pending_downgrade_hex: Vector2i = Vector2i(999, 999)
var shop_peeking: bool = false
var _was_in_shop_phase: bool = false

# Hideable HUD panel states (decluttered defaults: Log & Tribal Actions collapsed!)
var horizon_visible: bool = true
var tribal_visible: bool = false
var log_visible: bool = false
var labels_visible: bool = true
var hand_visible: bool = true
var _last_seen_log_count: int = 0

# Floating over-hex 3D-to-2D staffing widgets + live hover placement tooltip + floating harvest popups
var hex_overlays_layer: Control
var hex_overlay_widgets: Dictionary = {} # Vector2i -> {panel: PanelContainer, world_pos: Vector3}
var hover_tooltip_panel: PanelContainer
var hover_tooltip_lbl: Label
var popups_layer: Control

# Top bar labels, stat chips, Active Research strip & HUD toggle pills
var top_panel: PanelContainer
var age_pill: PanelContainer
var age_badge_lbl: Label
var season_pill: PanelContainer
var season_lbl: Label
var golden_age_pill: PanelContainer
var golden_age_lbl: Label
var milestone_pill: PanelContainer
var milestone_lbl: Label
var top_stats_row: HBoxContainer
var ap_label: Label
var auto_staff_btn: Button
var end_turn_btn: Button
var tech_open_btn: Button
var advance_age_btn: Button
var soul_btn: Button
var menu_btn: Button
var menu_popover: PanelContainer
var horizon_toggle_btn: Button
var tribal_toggle_btn: Button
var tribal_corner_toggle_btn: Button
var log_toggle_btn: Button
var labels_toggle_btn: Button
var hand_toggle_btn: Button
var tribal_drawer: PanelContainer
var tribal_forage_btn: Button
var tribal_scout_btn: Button
var tribal_observe_btn: Button
var tribal_safeguard_btn: Button
var research_lbl: Label
var research_bar: ProgressBar
var keystone_pill: PanelContainer
var genius_ready_pill: PanelContainer
var toast_panel: PanelContainer
var toast_lbl: Label
var _toast_timer: float = 0.0
var _end_turn_confirm_timer: float = 0.0
var _pending_decommission_hex: Vector2i = Vector2i(-999, -999)
var _decommission_confirm_timer: float = 0.0
var event_banner_panel: PanelContainer
var event_banner_title_lbl: Label
var event_banner_sub_lbl: Label
var _event_banner_timer: float = 0.0
var _event_banner_duration: float = 4.2
var screen_flash_rect: ColorRect
var _screen_flash_timer: float = 0.0
var _screen_flash_duration: float = 0.65
var _screen_flash_color: Color = Color(1.0, 0.85, 0.30)
var peek_banner: PanelContainer
var onboarding_strip: PanelContainer
var onboarding_steps_box: HBoxContainer
var _onboarding_dismissed: bool = false
var cataclysm_banner: PanelContainer
var cataclysm_lbl: Label

# Right Horizon panel (collapsible)
var horizon_panel: PanelContainer
var horizon_clarity_pill: PanelContainer
var horizon_risk_pill: PanelContainer
var threats_box: VBoxContainer

# Left Hex Inspector & Collapsible Log
var hex_panel: PanelContainer
var hex_title_lbl: Label
var hex_info_lbl: Label
var hex_staff_box: HFlowContainer
var log_panel: PanelContainer
var log_box: VBoxContainer

# Bottom Card Hand & Interactive Deck Piles
var hand_center: Control
var hand_box: Control
var _hand_cards: Array[CardWidget] = []
var _hand_hovered_index: int = -1
var _hand_tweens: Dictionary = {}
var deck_counts_lbl: Label
var deck_view_btn: Button
var draw_pile_btn: Button
var discard_pile_btn: Button
var burned_pile_btn: Button
var hint_panel: PanelContainer
var hint_lbl: Label
var shuffle_fx_layer: Control

# Modals
var shop_modal: PanelContainer
var shop_stats_row: HBoxContainer
var shop_dawn_panel: PanelContainer
var shop_dawn_row: HFlowContainer
var shop_incidents_panel: PanelContainer
var shop_incidents_box: VBoxContainer
var shop_wealth_lbl: Label
var shop_odds_row: HBoxContainer
var shop_grid: HBoxContainer
var shop_prune_cost_lbl: Label
var shop_prune_box: HFlowContainer
var shop_reroll_btn: Button

var dilemma_modal: PanelContainer
var dilemma_sub_lbl: Label
var dilemma_title_lbl: Label
var dilemma_body_lbl: Label
var dilemma_choices_box: VBoxContainer

var tech_modal: PanelContainer
var tech_canvas: TechTreeCanvas
var tech_detail_lbl: Label
var tech_unlocks_row: HFlowContainer
var tech_action_btn: Button
var genius_strip: HBoxContainer
var _inspected_tech_id: String = ""

var deck_modal: PanelContainer
var deck_tabs_box: HBoxContainer
var deck_summary_row: HFlowContainer
var deck_curve_bar: HBoxContainer
var deck_subtitle_lbl: Label
var deck_cards_grid: GridContainer
var _deck_modal_tab: String = "full"
var _deck_modal_filter: String = "all"
var salvage_all_btn: Button
var _threat_focus_cycle: Dictionary = {}
var _hovered_horizon_threat: Dictionary = {}

var soul_modal: PanelContainer
var soul_title_lbl: Label
var soul_sub_lbl: Label
var soul_timeline_box: HBoxContainer
var soul_ethos_box: VBoxContainer
var soul_doctrines_box: HFlowContainer
var soul_geniuses_box: VBoxContainer
var soul_chronicle_box: VBoxContainer

var vignette_modal: PanelContainer
var vignette_hero_art: CardArt
var vignette_epoch_lbl: Label
var vignette_headline_lbl: Label
var vignette_prose_lbl: Label
var vignette_retired_pill: PanelContainer
var vignette_retired_lbl: Label
var vignette_awakened_pill: PanelContainer
var vignette_awakened_lbl: Label

var reform_modal: PanelContainer
var reform_preview_title_lbl: Label
var reform_preview_box: HFlowContainer
var reform_relic_box: HBoxContainer
var reform_purge_box: HFlowContainer
var reform_purge_lbl: Label
var reform_modernize_btn: Button

var summary_modal: PanelContainer
var summary_hero_frame: PanelContainer
var summary_hero_art: CardArt
var summary_text: RichTextLabel
var dependent_modal: PanelContainer
var modal_dim_backdrop: ColorRect

var card_inspect_backdrop: Control
var card_inspect_modal: PanelContainer
var card_inspect_preview_slot: Control
var card_inspect_details_box: VBoxContainer
var card_inspect_play_btn: Button
var card_inspect_recycle_btn: Button
var _inspected_card_hand_idx: int = -1
var dev_panel: PanelContainer
var dev_ages_box: GridContainer
var tech_age_bar: HBoxContainer
var tech_search_input: LineEdit
var tech_search_count_lbl: Label
var tech_search_clear_btn: Button
var _tech_search_idx: int = 0

var downgrade_modal: ColorRect
var downgrade_summary_lbl: Label
var extinction_ff_modal: ColorRect


func _ready() -> void:
	theme = ThemeFactory.build_global_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	call_deferred("_sync_viewport_size")
	get_viewport().size_changed.connect(_sync_viewport_size)
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			var foc := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
			if (foc is LineEdit) or (foc is TextEdit):
				if ke.keycode == KEY_ESCAPE:
					if foc == tech_search_input and tech_search_input != null and not tech_search_input.text.strip_edges().is_empty():
						tech_search_input.text = ""
						_tech_search_idx = 0
						_refresh_tech_modal()
					foc.release_focus()
					if get_viewport() != null:
						get_viewport().set_input_as_handled()
				return
			if downgrade_modal != null and downgrade_modal.visible:
				if ke.keycode == KEY_ESCAPE:
					_close_downgrade_modal(true)
					get_viewport().set_input_as_handled()
				elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
					_confirm_downgrade_modal()
					get_viewport().set_input_as_handled()
				return
			if extinction_ff_modal != null and extinction_ff_modal.visible:
				if ke.keycode == KEY_ESCAPE:
					_close_extinction_ff_modal(true)
					get_viewport().set_input_as_handled()
				elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
					_confirm_extinction_ff_modal()
					get_viewport().set_input_as_handled()
				return
			if ke.keycode == KEY_F9 and dev_panel != null:
				dev_panel.visible = not dev_panel.visible
				if dev_panel.visible:
					_refresh_dev_panel()
				return
			if vignette_modal != null and vignette_modal.visible and (ke.keycode == KEY_ESCAPE or ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER or ke.keycode == KEY_SPACE):
				vignette_modal.visible = false
				return
			if dependent_modal != null and dependent_modal.visible and (ke.keycode == KEY_ESCAPE or ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER):
				dependent_modal.visible = false
				refresh()
				return
			if ke.keycode == KEY_ESCAPE:
				var closed_any := true
				if card_inspect_backdrop != null and card_inspect_backdrop.visible:
					_close_card_inspector()
				elif soul_modal != null and soul_modal.visible:
					soul_modal.visible = false
				elif menu_popover != null and menu_popover.visible:
					menu_popover.visible = false
				elif deck_modal != null and deck_modal.visible:
					deck_modal.visible = false
				elif dev_panel != null and dev_panel.visible:
					dev_panel.visible = false
				elif state != null and state.in_shop_phase and state.run_active and not state.awaiting_reformation:
					shop_peeking = not shop_peeking
					refresh()
				elif tech_modal.visible:
					tech_modal.visible = false
				elif armed_card_index >= 0:
					armed_card_index = -1
					card_selected_for_preview.emit(-1)
					_refresh_hand()
					_refresh_hover_tooltip()
				elif hex_panel != null and hex_panel.visible:
					selected_hex = Vector2i(999, 999)
					_refresh_hex_inspector()
				else:
					closed_any = false
				if closed_any:
					if sfx != null:
						sfx.play("click", -0.05)
					if get_viewport() != null:
						get_viewport().set_input_as_handled()
				return

			# Quick-focus Tech Tree Search via Ctrl+F or / while Tech Modal is open!
			if tech_modal != null and tech_modal.visible and tech_search_input != null:
				if (ke.keycode == KEY_F and (ke.ctrl_pressed or ke.meta_pressed)) or ke.keycode == KEY_SLASH:
					tech_search_input.grab_focus()
					tech_search_input.select_all()
					if get_viewport() != null:
						get_viewport().set_input_as_handled()
					return

			# Toggle-close hotkeys for T (Tech Tree), K (Civilization Soul), V (Deck Viewer) even while open!
			if ke.keycode == KEY_T and tech_modal != null and tech_modal.visible:
				tech_modal.visible = false
				if sfx != null:
					sfx.play("click", -0.05)
				if get_viewport() != null:
					get_viewport().set_input_as_handled()
				return
			if ke.keycode == KEY_K and soul_modal != null and soul_modal.visible:
				soul_modal.visible = false
				if sfx != null:
					sfx.play("click", -0.05)
				if get_viewport() != null:
					get_viewport().set_input_as_handled()
				return
			if ke.keycode == KEY_V and deck_modal != null and deck_modal.visible:
				deck_modal.visible = false
				if sfx != null:
					sfx.play("click", -0.05)
				if get_viewport() != null:
					get_viewport().set_input_as_handled()
				return

			# Modal-specific speed-play hotkeys when Shop, Dilemma, or Age Reformation is frontmost!
			var inspector_open := card_inspect_backdrop != null and card_inspect_backdrop.visible
			if not inspector_open and shop_modal != null and shop_modal.visible and state != null and state.in_shop_phase and state.run_active:
				if ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
					finish_shop_from_hud()
					if get_viewport() != null:
						get_viewport().set_input_as_handled()
					return
				elif ke.keycode == KEY_R:
					if try_shop_hotkey_reroll() and get_viewport() != null:
						get_viewport().set_input_as_handled()
					return
				elif ke.keycode >= KEY_1 and ke.keycode <= KEY_4:
					if try_shop_hotkey_buy(int(ke.keycode) - int(KEY_1)) and get_viewport() != null:
						get_viewport().set_input_as_handled()
					return
			if not inspector_open and dilemma_modal != null and dilemma_modal.visible and state != null and not state.active_dilemma.is_empty():
				if ke.keycode >= KEY_1 and ke.keycode <= KEY_3:
					if try_dilemma_hotkey(int(ke.keycode) - int(KEY_1)) and get_viewport() != null:
						get_viewport().set_input_as_handled()
					return
			if not inspector_open and reform_modal != null and reform_modal.visible and state != null and state.awaiting_reformation:
				if ke.keycode == KEY_M:
					if try_reformation_hotkey_modernize() and get_viewport() != null:
						get_viewport().set_input_as_handled()
					return
				elif ke.keycode >= KEY_1 and ke.keycode <= KEY_3:
					if try_reformation_hotkey_relic(int(ke.keycode) - int(KEY_1)) and get_viewport() != null:
						get_viewport().set_input_as_handled()
					return
			if not inspector_open and deck_modal != null and deck_modal.visible:
				var dtabs: Array[String] = ["full", "draw", "discard", "burned"]
				if ke.keycode >= KEY_1 and ke.keycode <= KEY_4:
					switch_deck_tab(dtabs[int(ke.keycode) - int(KEY_1)])
					if get_viewport() != null:
						get_viewport().set_input_as_handled()
					return
			if not inspector_open and summary_modal != null and summary_modal.visible:
				if ke.keycode == KEY_R:
					trigger_summary_rematch()
					if get_viewport() != null:
						get_viewport().set_input_as_handled()
					return
				elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER or ke.keycode == KEY_SPACE or ke.keycode == KEY_G:
					trigger_summary_genome()
					if get_viewport() != null:
						get_viewport().set_input_as_handled()
					return

			# Quick HUD toggle & power-user hotkeys when no modal blocks input (WASD/QE kept free for 3D camera!)
			var any_modal := (
				(card_inspect_backdrop != null and card_inspect_backdrop.visible)
				or (vignette_modal != null and vignette_modal.visible)
				or (soul_modal != null and soul_modal.visible)
				or (dependent_modal != null and dependent_modal.visible)
				or (deck_modal != null and deck_modal.visible)
				or (dev_panel != null and dev_panel.visible)
				or (dilemma_modal != null and dilemma_modal.visible)
				or (shop_modal != null and shop_modal.visible)
				or (tech_modal != null and tech_modal.visible)
				or (reform_modal != null and reform_modal.visible)
				or (summary_modal != null and summary_modal.visible)
			)
			if not any_modal:
				match ke.keycode:
					KEY_H:
						horizon_visible = not horizon_visible
						_apply_panel_toggles()
					KEY_X:
						tribal_visible = not tribal_visible
						_apply_panel_toggles()
					KEY_L:
						log_visible = not log_visible
						if log_visible and state != null:
							_last_seen_log_count = state.event_log.size()
						_apply_panel_toggles()
					KEY_M:
						labels_visible = not labels_visible
						_apply_panel_toggles()
					KEY_C:
						hand_visible = not hand_visible
						_apply_panel_toggles()
					KEY_K:
						open_soul_chronicle()
					KEY_V:
						_open_deck_viewer("full")
					KEY_F:
						if state != null and state.run_active and not state.in_shop_phase and not state.awaiting_reformation:
							_trigger_smart_auto_staff(ke.shift_pressed)
					KEY_R:
						if state != null and state.run_active and not state.in_shop_phase and not state.awaiting_reformation:
							if int(state.get_obsolete_hand_summary()["count"]) > 0:
								var rres := state.recycle_all_obsolete_in_hand()
								if bool(rres.get("ok", false)) and sfx != null:
									sfx.play("salvage", 0.04)
					KEY_T:
						if state != null and not state.in_shop_phase and state.run_active:
							_open_tech_modal()
					KEY_G:
						open_genome_requested.emit()
					KEY_SPACE:
						if state != null and state.run_active and not state.in_shop_phase and not state.awaiting_reformation:
							if state.ap <= 0 or _end_turn_confirm_timer > 0.0:
								_request_end_turn()
							else:
								_end_turn_confirm_timer = 4.5
								_sync_end_turn_button(false)
								_on_tile_event_triggered("AP REMAINING", "You still have %d AP left! Press SPACE or click END TURN again to pass early." % state.ap, "gold")
					KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
						if state != null and state.run_active and not state.in_shop_phase:
							var idx := int(ke.keycode) - int(KEY_1)
							if ke.shift_pressed and idx >= 0 and idx < 4 and not state.awaiting_reformation:
								var act_ids := ["forage", "scout", "observe", "safeguard"]
								var act_sfx := ["harvest", "card", "click", "shield"]
								var ares := state.perform_tribal_action(act_ids[idx])
								if bool(ares.get("ok", false)) and sfx != null:
									sfx.play(act_sfx[idx], 0.04)
							elif idx >= 0 and idx < state.deck.hand.size():
								_on_card_clicked(idx)


func _request_end_turn() -> void:
	if state == null or not state.run_active or state.in_shop_phase or state.awaiting_reformation:
		return
	var warns := state.get_end_turn_warnings()
	if not warns.is_empty() and _end_turn_confirm_timer <= 0.0:
		if sfx != null:
			sfx.play("warn", 0.02)
		_end_turn_confirm_timer = 4.5
		_sync_end_turn_button(false)
		_on_tile_event_triggered("WAIT — CHECK BEFORE ENDING TURN", warns[0] + " (Click END TURN again to proceed.)", "gold")
		return
	_end_turn_confirm_timer = 0.0
	armed_card_index = -1
	card_selected_for_preview.emit(-1)
	if diorama != null:
		diorama.set_hovered_threat({})
	if sfx != null:
		sfx.play("turn_dawn", 0.02)
	state.end_turn()


func _sync_end_turn_button(locked_by_shop: bool) -> void:
	if end_turn_btn == null or state == null:
		return
	end_turn_btn.disabled = locked_by_shop
	if _end_turn_confirm_timer > 0.0 and not locked_by_shop:
		end_turn_btn.text = "⚠ CONFIRM END TURN?"
		ThemeFactory.apply_button_style(end_turn_btn, "danger")
	else:
		end_turn_btn.text = "END TURN ▶ (%d AP)" % state.ap if (state.ap > 0 and not locked_by_shop) else "END TURN  ▶"
		ThemeFactory.apply_button_style(end_turn_btn, "gold")


func _trigger_smart_auto_staff(rebalance: bool = false) -> void:
	if state == null or not state.run_active or state.in_shop_phase or state.awaiting_reformation:
		return
	var cnt := state.rebalance_workers() if rebalance else state.auto_staff_idle()
	if cnt > 0:
		if sfx != null:
			sfx.play("assign", 0.03)
		var roles: Array[String] = state.population.last_auto_staff_roles
		var r_txt := (" (%s)" % ", ".join(roles)) if not roles.is_empty() else ""
		if rebalance:
			_on_tile_event_triggered("WORKERS REBALANCED", "Reassigned %d worker%s by survival & Era priority%s!" % [cnt, "s" if cnt != 1 else "", r_txt], "good")
		else:
			_on_tile_event_triggered("SMART AUTO-STAFF", "Assigned %d idle worker%s%s!" % [cnt, "s" if cnt != 1 else "", r_txt], "good")


func _sync_viewport_size() -> void:
	_layout_hand_cards(_hand_hovered_index, false)


func bind(game_state: GameState, world: DioramaWorld) -> void:
	state = game_state
	diorama = world
	state.state_changed.connect(refresh)
	state.tech_discovered.connect(_on_tech_discovered)
	state.first_dependent_born.connect(_on_first_dependent_born)
	state.deck_reshuffled.connect(_on_deck_reshuffled)
	state.tile_event_triggered.connect(_on_tile_event_triggered)
	state.harvest_popup.connect(_on_harvest_popup)
	state.milestone_unlocked.connect(_on_milestone_unlocked)
	state.era_vignette_ready.connect(open_era_vignette)
	state.dramatic_event_triggered.connect(_on_dramatic_event)
	state.run_ended.connect(_on_run_ended)
	if diorama != null:
		diorama.hex_clicked.connect(_on_hex_clicked)
		diorama.hex_hovered.connect(_on_hex_hovered)
	sync_audio_button()
	refresh()


func sync_audio_button() -> void:
	if audio_mute_btn == null:
		return
	var is_m := settings.sfx_muted if settings != null else (bool(sfx.get("muted")) if sfx != null else false)
	audio_mute_btn.text = "OFF" if is_m else "SFX"
	audio_mute_btn.modulate = Color(0.62, 0.62, 0.66, 0.85) if is_m else Color(1, 1, 1, 1)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and toast_panel != null:
			toast_panel.visible = false
	if _end_turn_confirm_timer > 0.0:
		_end_turn_confirm_timer -= delta
		if _end_turn_confirm_timer <= 0.0 and state != null:
			var locked := state.in_shop_phase and state.run_active and not state.awaiting_reformation
			_sync_end_turn_button(locked)
	if _decommission_confirm_timer > 0.0:
		_decommission_confirm_timer -= delta
		if _decommission_confirm_timer <= 0.0:
			_pending_decommission_hex = Vector2i(-999, -999)
			if state != null and hex_panel != null and hex_panel.visible:
				_refresh_hex_inspector()
	if _event_banner_timer > 0.0 and event_banner_panel != null:
		_event_banner_timer -= delta
		if _event_banner_timer <= 0.0:
			event_banner_panel.visible = false
		else:
			var elapsed := _event_banner_duration - _event_banner_timer
			var alpha := 1.0
			if elapsed < 0.25:
				alpha = clampf(elapsed / 0.25, 0.0, 1.0)
			elif _event_banner_timer < 0.65:
				alpha = clampf(_event_banner_timer / 0.65, 0.0, 1.0)
			event_banner_panel.modulate = Color(1.0, 1.0, 1.0, alpha)
	if _screen_flash_timer > 0.0 and screen_flash_rect != null:
		_screen_flash_timer -= delta
		if _screen_flash_timer <= 0.0:
			screen_flash_rect.visible = false
		else:
			var t := clampf(_screen_flash_timer / maxf(0.01, _screen_flash_duration), 0.0, 1.0)
			screen_flash_rect.color = Color(_screen_flash_color.r, _screen_flash_color.g, _screen_flash_color.b, t * t * 0.24)
	if advance_age_btn != null and advance_age_btn.visible:
		var p_glow := 0.96 + 0.12 * (0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.005))
		advance_age_btn.modulate = Color(p_glow, p_glow, p_glow, 1.0)
	elif advance_age_btn != null:
		advance_age_btn.modulate = Color(1, 1, 1, 1)

	# Keep floating over-structure staffing pills locked cleanly above each 3D building!
	if not visible or diorama == null or diorama.camera == null or hex_overlays_layer == null:
		return
	var dep_open := dependent_modal != null and dependent_modal.visible
	var deck_open := deck_modal != null and deck_modal.visible
	var dev_open := dev_panel != null and dev_panel.visible
	var dil_open := dilemma_modal != null and dilemma_modal.visible
	var soul_open := soul_modal != null and soul_modal.visible
	var vig_open := vignette_modal != null and vignette_modal.visible
	var modal_open := dep_open or deck_open or dev_open or dil_open or soul_open or vig_open or shop_modal.visible or tech_modal.visible or reform_modal.visible or summary_modal.visible
	hex_overlays_layer.visible = labels_visible and (not modal_open)
	if modal_open:
		if hover_tooltip_panel != null:
			hover_tooltip_panel.visible = false
		return

	var cam := diorama.camera
	var tip_showing := hover_tooltip_panel != null and hover_tooltip_panel.visible
	var hor_open := horizon_panel != null and horizon_panel.visible
	var hor_bottom := horizon_panel.offset_bottom + 8.0 if hor_open else 0.0
	var hex_open := hex_panel != null and hex_panel.visible
	var log_open := log_panel != null and log_panel.visible
	var bottom_cut := (size.y - 252.0) if hand_visible else (size.y - 102.0)

	var is_globe := state != null and state.hex_map != null and state.hex_map.is_globe
	var cam_dir := cam.global_position.normalized() if is_globe else Vector3.UP
	var cur_age := state.current_age if state != null else 1
	var base_pill_scale := 0.76 if is_globe else (0.74 if cur_age >= 5 else (0.86 if cur_age >= 3 else 1.0))

	if labels_visible:
		for coord in hex_overlay_widgets:
			var entry: Dictionary = hex_overlay_widgets[coord]
			var panel: PanelContainer = entry["panel"]
			var wp: Vector3 = entry["world_pos"]
			var limb_dot := 1.0
			if is_globe:
				var nrm: Vector3 = entry.get("normal", Vector3.UP)
				limb_dot = nrm.dot(cam_dir)
				if limb_dot < 0.20:
					panel.visible = false
					continue
			else:
				if diorama.get_tile_visual_scale(coord) < 0.55:
					panel.visible = false
					continue
			if cam.is_position_behind(wp):
				panel.visible = false
				continue
			var screen_pt := cam.unproject_position(wp)
			var is_feat := bool(entry.get("is_feature", false))
			var under_top := screen_pt.y < 104.0
			var under_horizon := hor_open and screen_pt.x > size.x - 372.0 and screen_pt.y < hor_bottom
			var under_left := (hex_open and screen_pt.x < 326.0 and screen_pt.y < hex_panel.offset_bottom + 8.0) or (log_open and screen_pt.x < 326.0 and screen_pt.y > log_panel.offset_top - 8.0 and screen_pt.y < log_panel.offset_bottom + 8.0)
			var under_bottom := screen_pt.y > bottom_cut
			if under_top or under_horizon or under_left or under_bottom or (is_feat and tip_showing and coord == hovered_hex):
				panel.visible = false
				continue
			panel.visible = true
			var is_focus: bool = (coord == hovered_hex) or (coord == selected_hex)
			var s := 1.0 if is_focus else (minf(base_pill_scale, 0.82) if is_feat else base_pill_scale)
			panel.pivot_offset = Vector2(panel.size.x * 0.5, panel.size.y)
			panel.scale = Vector2(s, s)
			panel.z_index = 24 if is_focus else (1 if is_feat else 3)
			var target_a := 1.0 if is_focus else (clampf((limb_dot - 0.18) / 0.34, 0.62, 0.94) if is_globe else (0.88 if base_pill_scale < 0.95 else 1.0))
			panel.modulate.a = target_a
			panel.position = screen_pt - Vector2(panel.size.x * 0.5, panel.size.y)

	# Keep live placement/biome hover tooltip anchored cleanly above the hovered 3D tile!
	if hover_tooltip_panel != null and hover_tooltip_panel.visible and state != null and state.hex_map.has_tile(hovered_hex):
		var ht := state.hex_map.get_tile(hovered_hex)
		var h_off := 1.35 if not String(ht["building_id"]).is_empty() else 0.55
		var hwp := state.hex_map.get_tile_surface_pos(hovered_hex) + state.hex_map.get_tile_surface_normal(hovered_hex) * h_off
		if cam.is_position_behind(hwp):
			hover_tooltip_panel.visible = false
		else:
			var spt := cam.unproject_position(hwp)
			var clamped_x := clampf(spt.x - hover_tooltip_panel.size.x * 0.5, 16.0, size.x - hover_tooltip_panel.size.x - 16.0)
			var max_tip_y := (size.y - 310.0) if hand_visible else (size.y - 120.0)
			var clamped_y := clampf(spt.y - hover_tooltip_panel.size.y - 6.0, 96.0, max_tip_y)
			hover_tooltip_panel.position = Vector2(clamped_x, clamped_y)


func refresh() -> void:
	if state == null:
		return

	var age_data := state.data.get_age(state.current_age)
	var rtrait := state.get_region_trait()
	var t_short := String(rtrait.get("short", ""))
	var p_scale := state.population.cohort_scale
	if age_badge_lbl != null:
		var scale_badge := " %s" % PopulationManager.format_scale_tag(p_scale) if p_scale > 1 else ""
		var asc_badge := ""
		if state.ascension_tier > 0:
			asc_badge = " · %s" % String(GameState.get_ascension_info(state.ascension_tier)["short"]).to_upper()
		age_badge_lbl.text = "AGE %d%s · T%d%s" % [state.current_age, scale_badge, state.turn_number, asc_badge]
	if age_pill != null:
		var asc_note := ""
		if state.ascension_tier > 0:
			var ainfo := GameState.get_ascension_info(state.ascension_tier)
			asc_note = "\n⚠ %s: %s" % [String(ainfo.get("name", "Filter")), String(ainfo.get("desc", ""))]
		age_pill.tooltip_text = "AGE %d — %s (%s · ±%s pop/increment)\nBirthplace: %s%s%s\n%s" % [
			state.current_age,
			String(age_data.get("name", "Dawn Age")),
			String(age_data.get("cohort_label", "1x")),
			PopulationManager.format_pop(p_scale),
			String(state.current_region.get("name", "Earth")),
			("\n★ Trait: " + t_short) if not t_short.is_empty() else "",
			asc_note,
			String(state.current_region.get("description", "")),
		]
	if season_pill != null:
		var agr_on := state.is_agrarian_mechanics_active()
		season_pill.visible = agr_on
		if agr_on:
			var sinfo := state.get_season_info()
			var s_icon_id := "season_%s" % String(sinfo.get("name", "spring")).to_lower()
			var s_tr := season_pill.get_node_or_null("Row/Icon") as TextureRect
			if s_tr != null:
				s_tr.texture = GameIconsScript.get_icon(s_icon_id)
			season_pill.add_theme_stylebox_override("panel", ThemeFactory.pill_box(sinfo["bg"] as Color, sinfo["border"] as Color, 7, 7, 2))
			season_lbl.text = String(sinfo["short"])
			season_lbl.add_theme_color_override("font_color", sinfo["color"] as Color)
			season_pill.tooltip_text = "REGIONAL SEASON (Ages 2–8): %s (%s)\n%s\n(Retired on Full 3D Planet Earth in Age 9+)" % [String(sinfo["name"]), String(sinfo["effect_short"]), String(sinfo["summary"])]
	if golden_age_pill != null and golden_age_lbl != null:
		if state.golden_age_turns > 0:
			golden_age_pill.add_theme_stylebox_override("panel", ThemeFactory.pill_box(Color(0.32, 0.22, 0.04, 0.96), Color(1.0, 0.86, 0.28, 0.95), 7, 8, 2))
			golden_age_lbl.text = "★ GOLDEN AGE (%dt)" % state.golden_age_turns
			golden_age_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.56))
			golden_age_pill.tooltip_text = "★ GOLDEN AGE ACTIVE (%d turn%s remaining)!\n• +1 Action Point per turn\n• +25%% Food, Materials & Insight yields\n• +25%% Named Genius birth chance\nNext Golden Age charge: %d%%" % [
				state.golden_age_turns, "" if state.golden_age_turns == 1 else "s", state.golden_age_meter
			]
		else:
			golden_age_pill.add_theme_stylebox_override("panel", ThemeFactory.pill_box(Color(0.14, 0.12, 0.08, 0.86), Color(0.68, 0.54, 0.26, 0.45), 7, 7, 2))
			golden_age_lbl.text = "✦ GA %d%%" % state.golden_age_meter
			golden_age_lbl.add_theme_color_override("font_color", Color(0.92, 0.82, 0.54))
			golden_age_pill.tooltip_text = "GOLDEN AGE MOMENTUM (%d / 100%%)\nEarn Momentum from prosperous surplus turns (+12%%), Tech discoveries (+18%%), surviving Horizon threats (+20%%), Era Evolution Leaps (+10%%), & Policies/Relics!\nAt 100%%, ignite a 3-Turn GOLDEN AGE (+1 AP/t, +25%% Yields, +25%% Genius Chance)!" % state.golden_age_meter

	if milestone_pill != null and milestone_lbl != null:
		var m_cnt := state.claimed_milestones.size()
		var m_tot := GameState.RUN_MILESTONES.size()
		milestone_lbl.text = "+%d (%d/%d)" % [state.milestone_ep_earned, m_cnt, m_tot]
		var tip_lines: Array[String] = ["RUN LEGACY MILESTONES (+%d Bonus EP earned this run):" % state.milestone_ep_earned]
		for m in state.get_milestone_status_list():
			var mark := "✓" if bool(m["claimed"]) else "○"
			tip_lines.append("%s %s (+%d EP) — %s" % [mark, String(m["title"]), int(m["ep"]), String(m["desc"])])
		tip_lines.append("\n[Click or press K to open Civilization Soul & Chronicle]")
		milestone_pill.tooltip_text = "\n".join(tip_lines)

	if menu_seed_btn != null:
		menu_seed_btn.text = "Copy Seed: %s" % state.get_seed_display_text()
		menu_seed_btn.tooltip_text = "Click to copy this run's deterministic Seed (%d) to your clipboard to share or replay!" % state.run_seed

	var orbs := ""
	for i in range(state.max_ap):
		orbs += "●" if i < state.ap else "○"
	ap_label.text = "%d/%d %s" % [state.ap, state.max_ap, orbs]

	var prof := state.get_era_resource_profile()
	var proj := state.get_projected_yields()
	var demo := state.get_projected_demographics(proj)
	var net_food := int(proj["food"]) - int(proj["food_upkeep"]) - int(proj.get("cataclysm_food_drain", 0))
	var net_mat := int(proj["materials"]) - int(proj.get("cataclysm_mat_drain", 0))
	var food_sign := "+" if net_food >= 0 else ""
	var mat_sign := "+" if net_mat >= 0 else ""
	var mods := state.genome.get_modifiers()
	var proj_warmth := maxi(0, int(proj["warmth"]) + (2 if int(mods["cold_adaptation"]) > 0 else 0) + state.turn_bonus_warmth)
	var active_cats := state.horizon.get_active_cataclysms()
	var food_cap := int(proj.get("food_storage_cap", -1))
	var proj_spoil := int(proj.get("projected_spoilage", 0))

	var idle_n := state.population.get_idle_normals(state.hex_map)
	var idle_s := state.population.get_idle_specialists(state.hex_map)
	var idle_tot := idle_n + idle_s
	var cap := state.population.get_housing_cap(state.hex_map, state.current_age)
	var pop_tot := state.population.normal_total + state.population.specialist_total + state.population.dependent_total
	var spec_rate := int(proj.get("specialist_convert", 0))
	var net_pop := float(demo["net"])
	var births_pt := float(demo["births"])
	var mort_pt := float(demo["mortality"])

	# Update Civilization Soul & Living Chronicle Top-Bar Button
	if soul_btn != null and state.soul != null:
		var act_docs := state.soul.get_active_doctrines()
		var civ_title := state.get_civilization_title()
		soul_btn.text = "Soul %d" % act_docs.size() if not act_docs.is_empty() else "Soul"
		ThemeFactory.apply_button_style(soul_btn, "gold" if not act_docs.is_empty() else "ghost")
		var doc_tip := "No Ethos Doctrine awakened yet (reach ±3 on Stewardship, Solidarity, or Tradition)."
		if not act_docs.is_empty():
			var dt_lines: Array[String] = []
			for d in act_docs:
				dt_lines.append("• %s — %s" % [String(d["name"]), String(d["effect_short"])])
			doc_tip = "ACTIVE DOCTRINES:\n" + "\n".join(dt_lines)
		soul_btn.tooltip_text = "%s\nClick or press K to open Civilization Soul & Living Chronicle (%d chapters)\n\n%s" % [
			civ_title.to_upper(), state.soul.chronicle.size(), doc_tip
		]

	# Rebuild unified Top Bar Resource & Workforce Strip (strictly era-authentic: retired resources disappear!)
	if top_stats_row != null:
		for ch in top_stats_row.get_children():
			top_stats_row.remove_child(ch)
			ch.queue_free()

		if bool(prof["food_retired"]):
			var up_chip := ThemeFactory.make_chip("∞ UPLOADED", Color(0.06, 0.22, 0.28, 0.90), Color(0.40, 0.94, 1.0, 0.82), Color(0.78, 0.98, 1.0), 11, 8, 2)
			up_chip.tooltip_text = "CONSCIOUSNESS UPLOADED (Age 12)\nBiological Food upkeep is retired forever! Your uploaded post-human civilization runs on stellar energy & Matrioshka compute."
			top_stats_row.add_child(up_chip)
		else:
			var food_danger := net_food < 0 and int(state.resources["food"]) + net_food <= 0
			var food_spoiling := (not food_danger) and proj_spoil > 0
			var food_txt := "%d (%s%d)" % [int(state.resources["food"]), food_sign, net_food]
			if food_cap >= 0:
				food_txt = "%d/%d (%s%d%s)" % [
					int(state.resources["food"]), food_cap, food_sign, net_food,
					" -%ds" % proj_spoil if proj_spoil > 0 else ""
				]
			var food_bg := Color(0.32, 0.09, 0.10, 0.72) if food_danger else (Color(0.28, 0.17, 0.06, 0.65) if food_spoiling else Color(0, 0, 0, 0))
			var food_bd := Color(0.96, 0.36, 0.32, 0.78) if food_danger else (Color(0.94, 0.64, 0.24, 0.72) if food_spoiling else Color(0, 0, 0, 0))
			var food_fg := Color(1.0, 0.70, 0.66) if food_danger else (Color(1.0, 0.86, 0.56) if food_spoiling else Color(0.86, 0.96, 0.88))
			var food_chip := ThemeFactory.make_stat_cell("food", food_txt, food_fg, food_bg, food_bd, 12, 16)
			var cap_tip := ""
			if food_cap >= 0:
				cap_tip = "\nGranary Storage Cap: %d / %d (build Granaries +12/Lv or research Pottery +8)" % [int(state.resources["food"]), food_cap]
				if proj_spoil > 0:
					cap_tip += "\n⚠ Projected Spoilage: -%d %s above cap at end of turn!" % [proj_spoil, String(prof["food_name"])]
			food_chip.tooltip_text = "%s Stockpile: %d  |  Harvest: +%d/t  |  Upkeep: -%d/t%s%s" % [
				String(prof["food_name"]).to_upper(),
				int(state.resources["food"]), int(proj["food"]), int(proj["food_upkeep"]),
				("  |  Cataclysm Drain: -%d/t" % int(proj.get("cataclysm_food_drain", 0))) if int(proj.get("cataclysm_food_drain", 0)) > 0 else "",
				cap_tip,
			]
			top_stats_row.add_child(food_chip)

		var mat_danger := net_mat < 0
		var mat_chip := ThemeFactory.make_stat_cell(
			"materials",
			"%d (%s%d)" % [int(state.resources["materials"]), mat_sign, net_mat],
			Color(1.0, 0.74, 0.68) if mat_danger else Color(0.95, 0.90, 0.78),
			Color(0.28, 0.10, 0.10, 0.68) if mat_danger else Color(0, 0, 0, 0),
			Color(0.92, 0.40, 0.34, 0.70) if mat_danger else Color(0, 0, 0, 0),
			12, 16
		)
		mat_chip.tooltip_text = "%s Stockpile: %d  |  Output: +%d/t" % [String(prof["mat_name"]).to_upper(), int(state.resources["materials"]), int(proj["materials"])]
		top_stats_row.add_child(mat_chip)

		# Paleolithic Hearth Warmth: ONLY rendered when relevant (Ages 1-2, or Ages 3-6 during Cold/Ash threats — RETIRED in Ages 7-12!)
		if bool(prof["warmth_active"]):
			var warm_chip := ThemeFactory.make_stat_cell("warmth", "%d" % proj_warmth, Color(0.98, 0.84, 0.64), Color(0, 0, 0, 0), Color(0, 0, 0, 0), 12, 16)
			warm_chip.tooltip_text = "HEARTH WARMTH: %d/turn (defends against Ice Age frost & cold mortality; retired in Age 7+ Industrial Era)." % proj_warmth
			top_stats_row.add_child(warm_chip)

		var ins_chip := ThemeFactory.make_stat_cell("insight", "+%d/t" % int(proj["insight"]), Color(0.76, 0.93, 1.0), Color(0, 0, 0, 0), Color(0, 0, 0, 0), 12, 16)
		ins_chip.tooltip_text = "%s (+%d/turn) fills your Active Tech Tree research automatically every turn.\n\n[Click or press T to open Historical Tech Tree]" % [String(prof["ins_name"]).to_upper(), int(proj["insight"])]
		_wire_clickable_pill(ins_chip, func():
			if state != null and state.run_active and not state.in_shop_phase:
				_open_tech_modal(true)
		)
		top_stats_row.add_child(ins_chip)

		top_stats_row.add_child(ThemeFactory.make_hairline_vsep(16))

		var at_cap := pop_tot >= cap and (not bool(demo.get("starving", false)))
		var pop_crisis := (net_pop < -0.20) or (net_pop < -0.05 and not at_cap)
		var pop_bg := Color(0.30, 0.09, 0.10, 0.72) if pop_crisis else (Color(0.28, 0.18, 0.06, 0.62) if at_cap else Color(0, 0, 0, 0))
		var pop_bd := Color(0.96, 0.38, 0.34, 0.76) if pop_crisis else (Color(0.92, 0.70, 0.28, 0.68) if at_cap else Color(0, 0, 0, 0))
		var pop_fg := Color(1.0, 0.74, 0.70) if pop_crisis else (Color(1.0, 0.88, 0.56) if at_cap else Color(0.92, 0.94, 0.90))
		var pop_scaled := PopulationManager.format_pop(pop_tot * p_scale)
		var cap_scaled := PopulationManager.format_pop(cap * p_scale)
		var rate_scaled := PopulationManager.format_pop_rate(net_pop, p_scale)
		var rate_disp := "CAP" if (at_cap and absf(net_pop) <= 0.10) else rate_scaled
		var able_tot := state.population.get_able_bodied_tokens()
		var assigned_tot := state.population.get_assigned_total(state.hex_map)
		var able_scaled := PopulationManager.format_pop(able_tot * p_scale)
		var assigned_scaled := PopulationManager.format_pop(assigned_tot * p_scale)
		var idle_scaled := PopulationManager.format_pop(idle_tot * p_scale)
		var pop_chip := ThemeFactory.make_stat_cell(
			"population",
			"%s/%s (%s)" % [pop_scaled, cap_scaled, rate_disp],
			pop_fg, pop_bg, pop_bd, 12, 16
		)
		var spec_rate_txt := " (+%s/t)" % PopulationManager.format_pop(spec_rate * p_scale) if spec_rate > 0 else ""
		var scale_hdr := "Scale: %s (±%s/increment)" % [String(age_data.get("cohort_label", "1x")), PopulationManager.format_pop(p_scale)]
		var cap_note := "\n⚠ HOUSING FULL: Build Shelters, Tenements, or Arcologies to resume population growth!" if at_cap else ""
		var pop_tooltip := "POPULATION & WORKFORCE — %s\nAble-Bodied Workforce: %s / %s total (%s Working · %s Idle)\nNormals: %s (%s idle) | Specialists: %s%s (%s idle) | ★ Geniuses: %d | Dependents: %s\nGrowth/turn = Births (%s/t) minus Mortality (-%s/t) = %s/t\nProgress Bank: %d%% (+100%% = +%s birth; -100%% = -%s death!)%s" % [
			scale_hdr,
			able_scaled,
			pop_scaled,
			assigned_scaled,
			idle_scaled,
			PopulationManager.format_pop(state.population.normal_total * p_scale),
			PopulationManager.format_pop(idle_n * p_scale),
			PopulationManager.format_pop(state.population.specialist_total * p_scale),
			spec_rate_txt,
			PopulationManager.format_pop(idle_s * p_scale),
			state.population.geniuses.size(),
			state.population.format_dependent_summary_inline(),
			PopulationManager.format_pop_rate(births_pt, p_scale),
			PopulationManager.format_pop_rate(mort_pt, p_scale).trim_prefix("+"),
			rate_scaled,
			int(round(float(demo["bank"]) * 100.0)),
			PopulationManager.format_pop(p_scale),
			PopulationManager.format_pop(p_scale),
			cap_note,
		]
		pop_chip.tooltip_text = pop_tooltip
		top_stats_row.add_child(pop_chip)

		# Dedicated Able-Bodied Workforce Readout (clickable -> Smart Auto-Staff [F] / Shift+Click Rebalance All!)
		var able_txt := "%s able · %s idle" % [able_scaled, idle_scaled]
		var able_bg := Color(0.08, 0.20, 0.25, 0.65) if idle_tot > 0 else Color(0, 0, 0, 0)
		var able_bd := Color(0.38, 0.80, 0.92, 0.52) if idle_tot > 0 else Color(0, 0, 0, 0)
		var able_fg := Color(0.80, 0.96, 1.0) if idle_tot > 0 else Color(0.82, 0.82, 0.78)
		var able_chip := ThemeFactory.make_stat_cell("worker", able_txt, able_fg, able_bg, able_bd, 12, 16)
		able_chip.tooltip_text = "ABLE-BODIED WORKFORCE: %s of %s total population can staff structures.\nWorking: %s  |  Idle: %s\nNormals: %s (%s idle)  |  Specialists: %s%s (%s idle)\n\n[Click or press F to Auto-Staff Idle · Shift+Click to Rebalance All]" % [
			able_scaled, pop_scaled, assigned_scaled, idle_scaled,
			PopulationManager.format_pop(state.population.normal_total * p_scale),
			PopulationManager.format_pop(idle_n * p_scale),
			PopulationManager.format_pop(state.population.specialist_total * p_scale),
			spec_rate_txt,
			PopulationManager.format_pop(idle_s * p_scale),
		]
		_wire_clickable_pill(able_chip, func():
			if state != null and state.run_active and not state.in_shop_phase and not state.awaiting_reformation:
				_trigger_smart_auto_staff(Input.is_key_pressed(KEY_SHIFT))
		)
		top_stats_row.add_child(able_chip)

		# Dependents Chip (subtly tinted rose whenever Dependents > 0; hover shows exact breakdown + Accommodation Stage!)
		var era_sys: Dictionary = proj.get("era_systems", state.get_era_systems_status())
		if state.population.dependent_total > 0:
			var dep_scaled := PopulationManager.format_pop(state.population.dependent_total * p_scale)
			var dep_stage := int(era_sys.get("dependent_stage", 0))
			var dep_chip := ThemeFactory.make_stat_cell(
				"dependent",
				"%s dep%s" % [dep_scaled, " ★" if dep_stage > 0 else ""],
				Color(0.76, 0.98, 0.86) if dep_stage >= 3 else Color(0.98, 0.78, 0.82),
				Color(0.08, 0.22, 0.18, 0.70) if dep_stage >= 3 else Color(0.24, 0.10, 0.14, 0.62),
				Color(0.38, 0.92, 0.72, 0.65) if dep_stage >= 3 else Color(0.86, 0.44, 0.54, 0.52),
				12, 15
			)
			var dep_lines := state.population.format_dependent_breakdown_lines()
			var breakdown_txt := "\n".join(dep_lines) if not dep_lines.is_empty() else "• Dependents: %s" % dep_scaled
			var acc_note := "Later-Age Accommodation techs (Printing Press, Assistive Tech, Neural Accessibility) empower Dependents!"
			if bool(era_sys.get("no_food_upkeep", false)):
				acc_note = "★ CONSCIOUSNESS UPLOADED: 0 Food Upkeep & full cognitive contribution!"
			elif dep_stage == 3:
				acc_note = "★ STAGE 3 ACCOMMODATION (Neural Accessibility): Dependents generate +3 Insight & +2 Mat/t each, 50% upkeep, & +20% Genius chance!"
			elif dep_stage == 2:
				acc_note = "★ STAGE 2 ACCOMMODATION (Assistive Tech): Dependents consume 50% Food upkeep & contribute +1 Insight, +1 Mat/t each!"
			elif dep_stage == 1:
				acc_note = "★ STAGE 1 ACCOMMODATION (Printing Press): Dependents contribute +1 Insight/t each as scribes & scholars!"
			dep_chip.tooltip_text = "DEPENDENTS: %s\n\nWHY THEY ARE DEPENDENT:\n%s\n\n%s" % [
				dep_scaled,
				breakdown_txt,
				acc_note,
			]
			top_stats_row.add_child(dep_chip)

		# ── Live Era Mechanic Chips (interactive: hover scans 3D map, click orbits camera to tiles!) ──
		if bool(prof["cohesion_active"]):
			var coh := int(era_sys.get("cohesion", 3))
			var strain := int(era_sys.get("cohesion_strain", 3))
			var harmony := bool(era_sys.get("cohesion_harmony", true))
			var coh_tip := "AGES 3–6 CIVIC COHESION: %d / %d Strain (%s)\n• Harmony (Cohesion >= Strain): +12%% %s & +15%% %s!\n• Unrest (Cohesion < Strain): -15%% %s & %s!\nRaise Cohesion with Temples, Libraries, Bathhouses, Guildhalls, Universities, Society Geniuses, Solidarity Doctrine, or Golden Ages.\n\n[Click to scan & focus Cohesion structures on map]" % [
				coh, strain,
				"CIVIC HARMONY ✓" if harmony else "⚠ CIVIC UNREST",
				String(prof["mat_name"]), String(prof["ins_name"]),
				String(prof["mat_name"]), String(prof["ins_name"]),
			]
			top_stats_row.add_child(_make_era_scan_chip(
				"cohesion",
				"◆ COH %d/%d" % [coh, strain],
				Color(0.08, 0.22, 0.16, 0.88) if harmony else Color(0.34, 0.10, 0.11, 0.92),
				Color(0.42, 0.92, 0.66, 0.68) if harmony else Color(1.0, 0.38, 0.32, 0.88),
				Color(0.78, 1.0, 0.86) if harmony else Color(1.0, 0.74, 0.70),
				coh_tip
			))

		var t_ports := int(era_sys.get("trade_ports", 0))
		if state.current_age >= 3 and t_ports > 0:
			var t_bon := int(era_sys.get("trade_bonus_each", 0))
			var tr_tip := "AGE 3+ MARITIME TRADE NETWORK\nActive Trade Ports: %d  |  Bonus per Port: +%d Food & +%d Mat/t\nLink multiple Coast/Ocean Trade Ports to multiply yields!\n\n[Click to scan & focus Trade Ports on map]" % [t_ports, t_bon, t_bon]
			top_stats_row.add_child(_make_era_scan_chip(
				"trade",
				"◆ Trade %d (+%d)" % [t_ports, t_bon],
				Color(0.08, 0.18, 0.26, 0.85),
				Color(0.40, 0.80, 0.96, 0.58),
				Color(0.72, 0.94, 1.0),
				tr_tip
			))

		if bool(prof["power_active"]):
			var p_gen := int(era_sys.get("power_gen", 0))
			var p_dem := int(era_sys.get("power_demand", 0))
			var powered := bool(era_sys.get("grid_powered", true))
			var p_tip := "AGE 7+ ELECTRICAL POWER GRID: %d Generated / %d Demand (%s)\n• Powered (Gen >= Demand): Powered factories & labs run at 150%% output!\n• Brownout (Gen < Demand): Powered buildings drop to 50%% output!\n\n[Click to scan & orbit to Power Plants / Demand tiles]" % [
				p_gen, p_dem, "POWERED 150%" if powered else "⚠ BROWNOUT 50%"
			]
			top_stats_row.add_child(_make_era_scan_chip(
				"power",
				"⚡%d/%d" % [p_gen, p_dem],
				Color(0.08, 0.22, 0.14, 0.86) if powered else Color(0.34, 0.10, 0.10, 0.90),
				Color(0.46, 0.94, 0.62, 0.65) if powered else Color(1.0, 0.38, 0.32, 0.88),
				Color(0.76, 1.0, 0.80) if powered else Color(1.0, 0.72, 0.68),
				p_tip
			))

			var heat := int(era_sys.get("climate_heat", 0))
			if bool(prof["climate_active"]) or heat > 0:
				var net_c := int(era_sys.get("net_carbon", 0))
				var heat_bad := heat > 6
				var c_tip := "AGES 7–10 PLANETARY CLIMATE HEAT: %d / 6 Safe Threshold (%+d/turn)\n• Above 6 Heat accelerates Runaway Climate Tipping!\n• Cool Earth with Solar, Nuclear, Fusion Grids, & Atmospheric Scrubbers.\n\n[Click to scan & orbit to Emitting / Cooling tiles]" % [heat, net_c]
				top_stats_row.add_child(_make_era_scan_chip(
					"climate",
					"CO2 %d/6" % heat,
					Color(0.36, 0.12, 0.08, 0.92) if heat_bad else Color(0.14, 0.13, 0.12, 0.78),
					Color(1.0, 0.44, 0.24, 0.90) if heat_bad else Color(0.64, 0.56, 0.44, 0.46),
					Color(1.0, 0.70, 0.48) if heat_bad else Color(0.86, 0.82, 0.74),
					c_tip
				))

		if bool(prof["compute_active"]):
			var comp := int(era_sys.get("compute", 0))
			var align := int(era_sys.get("ai_alignment", 0))
			var aligned := bool(era_sys.get("ai_aligned", true))
			var ai_tip := "AGE 9+ GLOBAL COMPUTE vs AI ALIGNMENT (3D PLANET EARTH)\nAI Alignment: %d  |  Global Compute: %d (+%d%% %s)\n• %s\n\n[Click to scan & orbit to Alignment / Compute clusters]" % [
				align, comp, comp * 4, String(prof["ins_name"]),
				"ALIGNED ✓ — Superintelligence remains safely bounded." if aligned else "⚠ UNALIGNED! Compute exceeds Alignment — Rogue AGI accelerates 2x!"
			]
			top_stats_row.add_child(_make_era_scan_chip(
				"ai",
				"AI %d/%d%s" % [align, comp, "" if aligned else "!"],
				Color(0.08, 0.22, 0.26, 0.88) if aligned else Color(0.38, 0.08, 0.16, 0.94),
				Color(0.36, 0.92, 0.98, 0.72) if aligned else Color(1.0, 0.26, 0.42, 0.95),
				Color(0.72, 0.98, 1.0) if aligned else Color(1.0, 0.68, 0.76),
				ai_tip
			))

		if bool(age_data.get("final_age", false)):
			var mp: Dictionary = era_sys.get("megaprojects", {})
			var mp_c := int(mp.get("count", 0))
			var mp_ready := bool(mp.get("ready_to_transcend", false))
			var mp_tip := "POST-HUMAN TRANSCENDENCE MEGAPROJECTS (%d / 3):\n%s Dyson Swarm Collector\n%s Matrioshka Orbital Brain\n%s Transcendence Conduit\nBuild all 3 to transcend 3D spacetime & WIN!\n\n[Click to orbit 3D Earth to built Megaprojects]" % [
				mp_c,
				"✓" if bool(mp.get("dyson_swarm", false)) else "○",
				"✓" if bool(mp.get("matrioshka_brain", false)) else "○",
				"✓" if bool(mp.get("transcendence_conduit", false)) else "○",
			]
			top_stats_row.add_child(_make_era_scan_chip(
				"megaprojects",
				"★ %d/3" % mp_c,
				Color(0.28, 0.20, 0.06, 0.92) if mp_ready else Color(0.10, 0.18, 0.28, 0.88),
				Color(1.0, 0.88, 0.36, 0.96) if mp_ready else Color(0.42, 0.88, 1.0, 0.72),
				Color(1.0, 0.96, 0.66) if mp_ready else Color(0.74, 0.96, 1.0),
				mp_tip
			))

	# Update clear Active Research progress bar right in the top HUD!
	_refresh_research_strip(int(proj["insight"]))

	# Auto-open Shop at the beginning of every turn (reset peek state on phase entry!)
	if state.in_shop_phase and not _was_in_shop_phase:
		shop_peeking = false
		tech_modal.visible = false
		armed_card_index = -1
		card_selected_for_preview.emit(-1)
	_was_in_shop_phase = state.in_shop_phase

	var dep_open := dependent_modal != null and dependent_modal.visible
	var locked_by_shop := state.in_shop_phase and state.run_active and not state.awaiting_reformation
	shop_modal.visible = locked_by_shop and not shop_peeking and not dep_open
	peek_banner.visible = locked_by_shop and shop_peeking and not dep_open

	# Show dramatic Active Cataclysm Alert Banner whenever a multi-turn extinction event is raging!
	if cataclysm_banner != null:
		var show_cat := (not active_cats.is_empty()) and state.run_active and not dep_open and not shop_modal.visible and not tech_modal.visible and not reform_modal.visible and not summary_modal.visible
		cataclysm_banner.visible = show_cat
		if show_cat:
			var top_offset := 152.0 if peek_banner.visible else 96.0
			cataclysm_banner.offset_top = top_offset
			cataclysm_banner.offset_bottom = top_offset + 52.0
			var parts: Array[String] = []
			for cinst in active_cats:
				var rem := int(cinst.get("turns_remaining", 1))
				var summ := String(cinst.get("active_event", {}).get("summary", "Severe depletion!"))
				parts.append("%s [%d TURN%s LEFT] — %s" % [String(cinst["name"]).to_upper(), rem, "S" if rem != 1 else "", summ])
			cataclysm_lbl.text = "⚠ ACTIVE CATACLYSM:  " + "   |   ".join(parts)

	_end_turn_confirm_timer = 0.0
	var assignable_idle := state.get_assignable_idle_worker_count()
	var staffed_tot := (state.population.normal_total + state.population.specialist_total) - idle_tot
	auto_staff_btn.disabled = locked_by_shop or (idle_tot <= 0 and staffed_tot <= 0)
	ThemeFactory.apply_button_style(auto_staff_btn, "gold" if (assignable_idle > 0 and not locked_by_shop) else "ghost")
	auto_staff_btn.tooltip_text = ("★ Smart Auto-Staff [F]: %d idle worker%s ready! Prioritizes Food/Survival & highest-Age slots.\nShift+Click or [Shift+F]: Rebalance ALL workers across structures." % [assignable_idle, "" if assignable_idle == 1 else "s"]) if assignable_idle > 0 else ("Smart Auto-Staff [F] (%s idle · ±%s/slot) — Prioritizes Food/Survival & modern buildings.\nShift+Click or [Shift+F]: Rebalance ALL %d staffed workers across structures." % [
		PopulationManager.format_pop(idle_tot * p_scale),
		PopulationManager.format_pop(p_scale),
		maxi(0, staffed_tot),
	])
	_sync_end_turn_button(locked_by_shop)
	tech_open_btn.disabled = locked_by_shop

	var era_step := maxi(0, state.current_age - 1)
	var tribal_locked := locked_by_shop or state.ap < 1 or not state.run_active or state.awaiting_reformation
	if tribal_forage_btn != null:
		tribal_forage_btn.disabled = tribal_locked
		var fg := (3 if state.tech_tree.is_discovered("foraging_lore") else 2) + era_step * 2
		var mg := 1 + era_step
		var flbl := String(prof["forage_name"])
		if bool(prof["food_retired"]):
			tribal_forage_btn.text = "[S1] %s · +%d %s" % [flbl, fg + mg, String(prof["mat_short"])]
			tribal_forage_btn.tooltip_text = "%s (1 AP · Hotkey: Shift+1): Immediately synthesize +%d %s." % [flbl, fg + mg, String(prof["mat_name"])]
		else:
			tribal_forage_btn.text = "[S1] %s · +%d/%d" % [flbl, fg, mg]
			tribal_forage_btn.tooltip_text = "%s (1 AP · Hotkey: Shift+1): Immediately gather +%d %s & +%d %s." % [flbl, fg, String(prof["food_name"]), mg, String(prof["mat_name"])]
	if tribal_scout_btn != null:
		tribal_scout_btn.disabled = tribal_locked
		var hand_full_s := state.deck.hand.size() >= state.get_max_hand_size()
		var slbl := String(prof["scout_name"])
		var salv := 2 + era_step * 2
		tribal_scout_btn.text = "[S2] %s · %s" % [slbl, "+%d %s" % [salv, String(prof["mat_short"])] if hand_full_s else "+1 Card"]
		tribal_scout_btn.tooltip_text = "%s (1 AP · Hotkey: Shift+2): %s & +15%% Horizon Clarity this turn!" % [slbl, ("Hand full → +%d %s" % [salv, String(prof["mat_name"])]) if hand_full_s else "Draw +1 Card"]
	if tribal_observe_btn != null:
		tribal_observe_btn.disabled = tribal_locked
		var ig := (3 if not state.population.geniuses.is_empty() else 2) + era_step * 2
		var olbl := String(prof["observe_name"])
		tribal_observe_btn.text = "[S3] %s · +%d %s" % [olbl, ig, String(prof["ins_short"])]
		tribal_observe_btn.tooltip_text = "%s (1 AP · Hotkey: Shift+3): Immediately gain +%d %s toward Active Research!" % [olbl, ig, String(prof["ins_name"])]
	if tribal_safeguard_btn != null:
		var sg := state.get_safeguard_action_info()
		var scost := int(sg["mat_cost"])
		var can_sg := (not tribal_locked) and int(state.resources.get("materials", 0)) >= scost
		var urgent_sg := can_sg and state.has_visible_at_risk_threat()
		tribal_safeguard_btn.disabled = not can_sg
		tribal_safeguard_btn.text = "[S4] %s%s (%dM) · %s" % ["★ " if urgent_sg else "", String(sg["name"]), scost, String(sg["short"])]
		tribal_safeguard_btn.tooltip_text = String(sg["tooltip"]) + "\n\nHotkey: Shift+4"
		ThemeFactory.apply_button_style(tribal_safeguard_btn, "gold" if urgent_sg else "cyan")

	var can_win := state.can_transcend_victory()
	var can_adv := state.can_advance_current_age()
	advance_age_btn.visible = (can_win or can_adv) and not state.awaiting_reformation and not locked_by_shop
	if can_win:
		advance_age_btn.text = "★ TRANSCEND REALITY! ★"
		ThemeFactory.apply_button_style(advance_age_btn, "gold")
	else:
		advance_age_btn.text = "★ ADVANCE TO AGE %d! ★" % (state.current_age + 1)
		ThemeFactory.apply_button_style(advance_age_btn, "gold")

	_rebuild_hex_staffing_overlays()
	_refresh_horizon()
	_refresh_hand()
	_refresh_hex_inspector()
	_refresh_log()
	_refresh_onboarding_strip()
	_apply_panel_toggles()

	if shop_modal.visible:
		_refresh_shop_modal()
	if dilemma_modal != null:
		var show_dil := (not state.active_dilemma.is_empty()) and state.run_active and not state.awaiting_reformation and not locked_by_shop and not dep_open
		dilemma_modal.visible = show_dil
		if show_dil:
			_refresh_dilemma_modal()
	if tech_modal.visible:
		_refresh_tech_modal()
	if soul_modal != null and soul_modal.visible:
		_refresh_soul_modal()
	if state.awaiting_reformation:
		reform_modal.visible = true
		_refresh_reformation_modal()
	else:
		reform_modal.visible = false


func _apply_panel_toggles() -> void:
	if horizon_panel != null:
		horizon_panel.visible = horizon_visible
	if tribal_drawer != null:
		tribal_drawer.visible = tribal_visible
	if log_panel != null:
		log_panel.visible = log_visible
		if log_visible:
			var log_top := (hex_panel.offset_bottom + 10.0) if (hex_panel != null and hex_panel.visible) else 96.0
			log_panel.offset_top = log_top
			log_panel.offset_bottom = log_top + 168.0
	if hand_center != null:
		hand_center.visible = hand_visible
	if hex_overlays_layer != null and not labels_visible:
		hex_overlays_layer.visible = false

	# Compact icon-first live toggle buttons (urgent counts stay visible even when collapsed!)
	if horizon_toggle_btn != null and state != null:
		var t_cnt := state.horizon.active_threats.size()
		var at_risk := 0
		var active_c := 0
		var proj_ctx := state.get_projected_threat_context()
		for inst in state.horizon.active_threats:
			if bool(inst.get("active", false)):
				active_c += 1
			elif not bool(inst.get("hidden", false)):
				var rs: Dictionary = state.horizon.get_threshold_status(inst, proj_ctx)
				if bool(rs.get("has_check", false)) and not bool(rs.get("passed", true)):
					at_risk += 1
		var arrow := "▾" if horizon_visible else "▸"
		if active_c > 0:
			horizon_toggle_btn.text = "%d! %s" % [active_c, arrow]
			ThemeFactory.apply_button_style(horizon_toggle_btn, "danger")
		elif at_risk > 0:
			horizon_toggle_btn.text = "%d (%d!) %s" % [t_cnt, at_risk, arrow]
			ThemeFactory.apply_button_style(horizon_toggle_btn, "danger" if not horizon_visible else "active_tab")
		else:
			horizon_toggle_btn.text = "%d %s" % [t_cnt, arrow]
			ThemeFactory.apply_button_style(horizon_toggle_btn, "active_tab" if horizon_visible else "ghost")
		horizon_toggle_btn.tooltip_text = "Extinction Horizon (%d threats, %d at risk) — Click or press H to toggle" % [t_cnt, at_risk]

	var act_group := String(state.get_era_resource_profile()["action_group"]) if state != null else "Tribal Actions"
	if tribal_toggle_btn != null:
		var empty_ap := state != null and state.deck.hand.is_empty() and state.ap > 0 and not state.in_shop_phase
		tribal_toggle_btn.text = "▾" if tribal_visible else "▸"
		tribal_toggle_btn.tooltip_text = "Show/Hide 1 AP %s drawer (Hotkey: X)" % act_group
		ThemeFactory.apply_button_style(tribal_toggle_btn, "active_tab" if (tribal_visible or empty_ap) else "ghost")
	if tribal_corner_toggle_btn != null:
		var empty_ap2 := state != null and state.deck.hand.is_empty() and state.ap > 0 and not state.in_shop_phase
		tribal_corner_toggle_btn.text = "%s %s" % [act_group, "▾" if tribal_visible else "▴"]
		tribal_corner_toggle_btn.tooltip_text = "Toggle 1 AP %s (Hotkey: X)" % act_group
		ThemeFactory.apply_button_style(tribal_corner_toggle_btn, "active_tab" if (tribal_visible or empty_ap2) else "stone")

	if log_toggle_btn != null and state != null:
		var unread := maxi(0, state.event_log.size() - _last_seen_log_count) if not log_visible else 0
		log_toggle_btn.text = "%d" % unread if unread > 0 else ""
		ThemeFactory.apply_button_style(log_toggle_btn, "active_tab" if log_visible else "ghost")

	if labels_toggle_btn != null:
		labels_toggle_btn.text = ""
		labels_toggle_btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if labels_visible else Color(0.55, 0.56, 0.60, 0.85)
		ThemeFactory.apply_button_style(labels_toggle_btn, "active_tab" if labels_visible else "ghost")
		labels_toggle_btn.tooltip_text = "3D Map Labels: %s — Click or press M to toggle hex badges" % ("ON" if labels_visible else "OFF")

	if hand_toggle_btn != null and state != null:
		hand_toggle_btn.text = "▾" if hand_visible else "▲%d" % state.deck.hand.size()
		ThemeFactory.apply_button_style(hand_toggle_btn, "ghost" if hand_visible else "active_tab")


func _refresh_research_strip(insight_per_turn: int) -> void:
	var tid := state.tech_tree.active_tech_id
	var adv := state.get_age_advance_status()
	var k_cur := int(adv["keystones_have"])
	var k_need := int(adv["keystones_need"])
	var t_cur := int(adv["threats_have"])
	var t_need := int(adv["threats_need"])
	var g_cnt := state.population.geniuses.size()
	if keystone_pill != null:
		var klbl := keystone_pill.get_node("Row/Label") as Label
		var is_final := bool(adv.get("is_final_age", false))
		var kdone := k_cur >= k_need
		var tdone := t_cur >= t_need
		if is_final:
			klbl.text = "★ %d/3" % k_cur
			var mp: Dictionary = adv.get("megaprojects", {})
			keystone_pill.tooltip_text = "POST-HUMAN TRANSCENDENCE VICTORY (%d / 3 Megaprojects):\n%s Dyson Swarm Collector\n%s Matrioshka Orbital Brain\n%s Transcendence Conduit\nBuild all 3 to ascend beyond 3D spacetime!" % [
				k_cur,
				"✓" if bool(mp.get("dyson_swarm", false)) else "○",
				"✓" if bool(mp.get("matrioshka_brain", false)) else "○",
				"✓" if bool(mp.get("transcendence_conduit", false)) else "○",
			]
			keystone_pill.add_theme_stylebox_override("panel", ThemeFactory.pill_box(
				Color(0.08, 0.24, 0.28, 0.94) if kdone else Color(0.11, 0.12, 0.16, 0.80),
				Color(0.42, 0.94, 1.0, 0.92) if kdone else Color(0.46, 0.78, 0.94, 0.45),
				5, 7, 1
			))
		else:
			if kdone and not tdone:
				klbl.text = "✓ %d/%d · %d/%d Threat" % [k_cur, k_need, t_cur, t_need]
			else:
				klbl.text = "%d/%d" % [k_cur, k_need]
			keystone_pill.tooltip_text = "Age %d Advancement Requirements:\n• Tier-2 Keystones: %d / %d %s\n• Extinction Threats Survived: %d / %d %s" % [
				state.current_age,
				k_cur, k_need, "✓" if kdone else "(discover Tier-2 Capstone techs)",
				t_cur, t_need, "✓" if tdone else "(avert or survive a Horizon threat)",
			]
			var all_done := kdone and tdone
			keystone_pill.add_theme_stylebox_override("panel", ThemeFactory.pill_box(
				Color(0.08, 0.20, 0.14, 0.90) if all_done else (Color(0.20, 0.14, 0.07, 0.88) if kdone else Color(0.11, 0.10, 0.09, 0.72)),
				Color(0.42, 0.86, 0.62, 0.75) if all_done else (Color(0.92, 0.64, 0.28, 0.72) if kdone else Color(0.58, 0.50, 0.32, 0.38)),
				5, 7, 1
			))
	if genius_ready_pill != null:
		genius_ready_pill.visible = g_cnt > 0
		if g_cnt > 0:
			(genius_ready_pill.get_node("Row/Label") as Label).text = "%d" % g_cnt
			var g_lines: Array[String] = ["LIVING NAMED GENIUSES (%d active — radiating passive Auras while alive!):" % g_cnt]
			for g in state.population.geniuses:
				var gn := String(g["name"])
				var gd := String(g["discipline"])
				g_lines.append("★ %s [%s] — %s" % [gn, gd, PopulationManager.get_genius_aura_text(gd)])
			g_lines.append("\nKeep them alive for passive Auras, or click this badge to jump straight to a Breakthrough Wall in Tech Tree!")
			genius_ready_pill.tooltip_text = "\n".join(g_lines)

	if tid.is_empty():
		research_lbl.text = "All Age %d techs complete!" % state.current_age
		research_lbl.add_theme_color_override("font_color", Color(0.62, 0.95, 0.76))
		research_lbl.tooltip_text = "All currently researchable Age %d technologies are complete! Press T to inspect future Eras." % state.current_age
		research_bar.max_value = 1.0
		research_bar.value = 1.0
		return
	var t := state.data.get_tech(tid)
	var cost := float(t.get("insight_cost", 10))
	var prog := float(state.tech_tree.progress.get(tid, 0.0))
	var eta_str := format_research_eta(prog, cost, insight_per_turn)
	var eta_suffix := (" · %s" % eta_str) if not eta_str.is_empty() else ""
	research_lbl.text = "%s %d/%d%s" % [
		String(t["name"]), int(floor(prog)), int(cost), eta_suffix
	]
	var ready_next := eta_str == "1t!"
	research_lbl.add_theme_color_override("font_color", Color(0.56, 0.96, 1.0) if ready_next else Color(0.92, 0.94, 0.96))
	var unlock_names: Array[String] = []
	for ucid in t.get("unlocks_cards", []):
		var uc := state.data.get_card(String(ucid))
		unlock_names.append(String(uc.get("name", ucid)))
	var ul_txt := ("\nUnlocks: %s" % ", ".join(unlock_names)) if not unlock_names.is_empty() else ""
	var ks_tag := "  ◆ KEYSTONE" if bool(t.get("keystone", false)) else ""
	var tip_txt := "ACTIVE RESEARCH: %s [Age %d · %s]%s\nProgress: %d / %d (+%d/turn%s)\n%s%s\n\nPress T or click Tech to switch research." % [
		String(t["name"]), int(t.get("age", 1)), String(t.get("discipline", "")), ks_tag,
		int(floor(prog)), int(cost), insight_per_turn,
		(" · completes in %s" % eta_str) if not eta_str.is_empty() else " · build Insight structures or use Observe!",
		String(t.get("description", "")), ul_txt
	]
	research_lbl.tooltip_text = tip_txt
	research_bar.tooltip_text = tip_txt
	research_bar.max_value = cost
	research_bar.value = prog


static func format_research_eta(prog: float, cost: float, rate: int) -> String:
	if rate <= 0:
		return ""
	var rem := maxf(0.0, cost - prog)
	var turns := maxi(1, int(ceil(rem / float(rate))))
	return "1t!" if turns == 1 else "%dt" % turns


static func format_origin_capital_heritage(bonuses: Dictionary, prof: Dictionary = {}) -> String:
	var parts: Array[String] = []
	var f_val := int(bonuses.get("food", 0))
	var m_val := int(bonuses.get("materials", 0))
	var i_val := int(bonuses.get("insight", 0))
	var w_val := int(bonuses.get("warmth", 0))
	if f_val > 0 and not bool(prof.get("food_retired", false)):
		parts.append("+%d %s/t" % [f_val, String(prof.get("food_short", "Food"))])
	if m_val > 0:
		parts.append("+%d %s/t" % [m_val, String(prof.get("mat_short", "Mat"))])
	if i_val > 0:
		parts.append("+%d %s/t" % [i_val, String(prof.get("ins_short", "Ins"))])
	if w_val > 0 and bool(prof.get("warmth_active", true)):
		parts.append("+%d Warmth/t" % w_val)
	return " · ".join(parts)


func _format_tile_output_line(coord: Vector2i, proj: Dictionary) -> String:
	var per_tile: Dictionary = proj.get("per_tile", {})
	var per_bd: Dictionary = proj.get("per_tile_breakdown", {})
	var pt: Dictionary = per_tile.get(coord, {})
	var bd: Array = per_bd.get(coord, [])
	if pt.is_empty():
		return ""
	var prof := state.get_era_resource_profile()
	var totals: Array[String] = []
	if int(pt.get("food", 0)) > 0 and not bool(prof["food_retired"]):
		totals.append("+%d %s" % [int(pt["food"]), String(prof["food_short"])])
	if int(pt.get("materials", 0)) > 0:
		totals.append("+%d %s" % [int(pt["materials"]), String(prof["mat_short"])])
	if bool(prof["warmth_active"]) and int(pt.get("warmth", 0)) > 0:
		totals.append("+%d Warm" % int(pt["warmth"]))
	if int(pt.get("insight", 0)) > 0:
		totals.append("+%d %s" % [int(pt["insight"]), String(prof["ins_short"])])
	if not bool(pt.get("worked", false)) and totals.is_empty():
		return "Output: 0/t (Unstaffed — assign a worker!)"
	var total_str := ", ".join(totals) if not totals.is_empty() else "Passive"
	if bd.is_empty():
		return "Output: %s/t" % total_str
	return "Output: %s/t  (%s)" % [total_str, " · ".join(bd)]


func _rebuild_hex_staffing_overlays() -> void:
	for ch in hex_overlays_layer.get_children():
		hex_overlays_layer.remove_child(ch)
		ch.queue_free()
	hex_overlay_widgets.clear()

	var idle_n := state.population.get_idle_normals(state.hex_map)
	var idle_s := state.population.get_idle_specialists(state.hex_map)
	var proj := state.get_projected_yields()
	var per_tile: Dictionary = proj.get("per_tile", {})
	var per_bd: Dictionary = proj.get("per_tile_breakdown", {})

	for coord in state.hex_map.tiles:
		var t: Dictionary = state.hex_map.tiles[coord]
		var bid := String(t["building_id"])
		if bid.is_empty():
			var fid := String(t.get("feature", ""))
			if not fid.is_empty():
				var finfo := HexMap.get_feature_info(fid)
				var is_danger := bool(finfo.get("dangerous", false))
				var fpill := PanelContainer.new()
				fpill.name = "FeatureBadge_%d_%d" % [coord.x, coord.y]
				fpill.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var fbg := Color(0.32, 0.07, 0.08, 0.94) if is_danger else Color(0.08, 0.19, 0.12, 0.90)
				var fbd := Color(1.0, 0.28, 0.22, 1.0) if is_danger else Color(0.42, 0.92, 0.56, 0.92)
				var fsb := ThemeFactory.stone_panel(fbg, fbd, 8)
				fsb.content_margin_left = 6
				fsb.content_margin_right = 6
				fsb.content_margin_top = 2
				fsb.content_margin_bottom = 2
				fpill.add_theme_stylebox_override("panel", fsb)
				hex_overlays_layer.add_child(fpill)

				var flbl := Label.new()
				flbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				flbl.add_theme_font_size_override("font_size", 10)
				if is_danger:
					var risk_pct := int(round(HexMap.get_danger_fail_chance(fid, state.tech_tree.discovered) * 100.0))
					flbl.text = "⚠ DANGER %d%%" % risk_pct
					flbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.70))
				else:
					flbl.text = "★ %s" % String(finfo.get("short_tag", "Resource"))
					flbl.add_theme_color_override("font_color", Color(0.76, 1.0, 0.82))
				fpill.add_child(flbl)

				var fnrm := state.hex_map.get_tile_surface_normal(coord)
				var fwp := state.hex_map.get_tile_surface_pos(coord) + fnrm * (0.64 if is_danger else 0.54)
				hex_overlay_widgets[coord] = {"panel": fpill, "world_pos": fwp, "normal": fnrm, "is_feature": true}
			continue
		var card := state.data.get_card(bid)
		if card.is_empty():
			continue
		var lvl := int(t["level"])
		var era_eff := HexMap.get_building_era_efficiency(int(card.get("age", 1)), state.current_age)
		var is_outdated := era_eff < 1.0
		var max_slots := state.population.get_max_slots_for_tile(t, card)
		var filled := int(t["staffed_normals"]) + int(t["staffed_specialists"])
		var slot_type := String(card.get("slot_type", "none"))
		var p_scale := state.population.cohort_scale
		var fid_b := String(t.get("feature", ""))
		var has_feat_b := (not fid_b.is_empty()) and (not HexMap.is_dangerous_feature(fid_b))
		var finfo_b := HexMap.get_feature_info(fid_b) if has_feat_b else {}

		var pill := PanelContainer.new()
		pill.name = "HexOverlay_%d_%d" % [coord.x, coord.y]
		var border := Color(0.75, 0.62, 0.34, 0.90)
		var bg := Color(0.12, 0.10, 0.09, 0.90)
		if is_outdated:
			border = Color(0.76, 0.50, 0.24, 0.92) # Muted rust-amber: outdated prior-Age structure!
			bg = Color(0.18, 0.12, 0.08, 0.92)
		elif max_slots > 0:
			if filled == 0:
				border = Color(0.98, 0.56, 0.22, 1.0) # Urgent amber: unstaffed!
				bg = Color(0.24, 0.13, 0.08, 0.94)
			elif filled >= max_slots:
				border = Color(0.36, 0.92, 0.58, 1.0) # Emerald: fully staffed!
				bg = Color(0.10, 0.20, 0.14, 0.94)
			else:
				border = Color(0.96, 0.82, 0.34, 1.0) # Gold: partially staffed
		var sb := ThemeFactory.stone_panel(bg, border, 9)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		pill.add_theme_stylebox_override("panel", sb)

		var tip_parts: Array[String] = ["%s Lv %d" % [String(card["name"]), lvl]]
		var out_line := _format_tile_output_line(coord, proj)
		if not out_line.is_empty():
			tip_parts.append(out_line)
		if is_outdated:
			tip_parts.append("Outdated Age %d building (%d%% efficiency in Age %d) — evolve or overbuild!" % [
				int(card.get("age", 1)), int(round(era_eff * 100.0)), state.current_age
			])
		pill.tooltip_text = "\n".join(tip_parts)
		hex_overlays_layer.add_child(pill)

		var pv := VBoxContainer.new()
		pv.add_theme_constant_override("separation", 2)
		pill.add_child(pv)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		pv.add_child(hb)

		var short_name := String(card["name"]).split(" ")[0]
		var name_lbl := Label.new()
		name_lbl.text = "%s L%d%s" % [short_name, lvl, " [OLD]" if is_outdated else ""]
		name_lbl.add_theme_font_size_override("font_size", 11)
		name_lbl.add_theme_color_override("font_color", Color(0.96, 0.72, 0.42) if is_outdated else Color(0.96, 0.90, 0.76))
		hb.add_child(name_lbl)

		if max_slots > 0:
			var step_str := PopulationManager.format_pop(p_scale)
			var minus_btn := Button.new()
			minus_btn.name = "StaffMinus"
			minus_btn.text = "◀"
			minus_btn.tooltip_text = "Unassign -%s worker%s" % [step_str, "" if p_scale == 1 else "s"]
			minus_btn.custom_minimum_size = Vector2(20, 20)
			minus_btn.add_theme_font_size_override("font_size", 10)
			minus_btn.disabled = state.in_shop_phase or (filled <= 0)
			ThemeFactory.apply_button_style(minus_btn, "stone")
			minus_btn.pressed.connect(func(): state.unassign_human(coord))
			hb.add_child(minus_btn)

			var cnt_lbl := Label.new()
			cnt_lbl.text = "%s/%s" % [PopulationManager.format_pop(filled * p_scale), PopulationManager.format_pop(max_slots * p_scale)]
			cnt_lbl.add_theme_font_size_override("font_size", 11)
			cnt_lbl.add_theme_color_override("font_color", Color(1.0, 0.65, 0.32) if filled == 0 else (Color(0.45, 0.98, 0.66) if filled >= max_slots else Color(1.0, 0.90, 0.45)))
			hb.add_child(cnt_lbl)

			var plus_btn := Button.new()
			plus_btn.name = "StaffPlus"
			plus_btn.text = "▶"
			plus_btn.tooltip_text = "Assign +%s %s" % [step_str, slot_type.capitalize()]
			plus_btn.custom_minimum_size = Vector2(20, 20)
			plus_btn.add_theme_font_size_override("font_size", 10)
			var can_add := (not state.in_shop_phase) and (filled < max_slots) and ((slot_type == "specialist" and idle_s > 0) or (slot_type == "normal" and (idle_n > 0 or idle_s > 0)))
			plus_btn.disabled = not can_add
			ThemeFactory.apply_button_style(plus_btn, "emerald" if (slot_type == "normal" and idle_n > 0) or (slot_type == "specialist" and idle_s > 0) else "danger")
			plus_btn.pressed.connect(func(): _quick_add_staff(coord, slot_type))
			hb.add_child(plus_btn)
		else:
			var pass_lbl := Label.new()
			pass_lbl.text = "✓ Passive"
			pass_lbl.add_theme_font_size_override("font_size", 10)
			pass_lbl.add_theme_color_override("font_color", Color(0.55, 0.92, 0.72))
			hb.add_child(pass_lbl)

		# Row 2: Live per-turn Output strip (icons + exact numbers) & preserved ★ Resource indicator!
		var out_row := HBoxContainer.new()
		out_row.name = "TileOutputRow"
		out_row.alignment = BoxContainer.ALIGNMENT_CENTER
		out_row.add_theme_constant_override("separation", 5)
		out_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pt: Dictionary = per_tile.get(coord, {})
		var is_worked := bool(pt.get("worked", false)) or (max_slots <= 0)

		if is_worked:
			var tile_prof := state.get_era_resource_profile()
			var yield_defs := [
				["food", "food", Color(0.54, 0.98, 0.66)],
				["materials", "materials", Color(0.98, 0.88, 0.58)],
				["warmth", "warmth", Color(1.0, 0.74, 0.38)],
				["insight", "insight", Color(0.58, 0.92, 1.0)],
			]
			for yd in yield_defs:
				var yk := String(yd[0])
				if yk == "warmth" and not bool(tile_prof["warmth_active"]):
					continue
				if yk == "food" and bool(tile_prof["food_retired"]):
					continue
				var yval := int(pt.get(yk, 0))
				if yval > 0:
					var yh := HBoxContainer.new()
					yh.add_theme_constant_override("separation", 2)
					yh.mouse_filter = Control.MOUSE_FILTER_IGNORE
					yh.add_child(GameIconsScript.make_icon_rect(String(yd[1]), 12))
					var yl := Label.new()
					yl.text = "+%d" % yval
					yl.mouse_filter = Control.MOUSE_FILTER_IGNORE
					yl.add_theme_font_size_override("font_size", 10)
					yl.add_theme_color_override("font_color", yd[2] as Color)
					yh.add_child(yl)
					out_row.add_child(yh)
			var h_card := int(card.get("housing", card.get("housing_cap", 0)))
			if h_card > 0:
				var raw_h := h_card * lvl
				var eff_h := maxi(1, int(floor(float(raw_h) * era_eff))) if era_eff < 1.0 else raw_h
				var hh := HBoxContainer.new()
				hh.add_theme_constant_override("separation", 2)
				hh.mouse_filter = Control.MOUSE_FILTER_IGNORE
				hh.add_child(GameIconsScript.make_icon_rect("population", 12))
				var hl := Label.new()
				hl.text = "+%s" % PopulationManager.format_pop(eff_h * p_scale)
				hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				hl.add_theme_font_size_override("font_size", 10)
				hl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.52))
				hh.add_child(hl)
				out_row.add_child(hh)
			if card.has("specialist_convert_per_turn") and era_eff >= 1.0 and filled > 0:
				var sl := Label.new()
				sl.text = "+%s Spec" % PopulationManager.format_pop(int(card["specialist_convert_per_turn"]) * filled * p_scale)
				sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				sl.add_theme_font_size_override("font_size", 10)
				sl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.44))
				out_row.add_child(sl)
			if bool(pt.get("feature_active", false)):
				var fshort := String(pt.get("feature_short", "Bonus"))
				var fl := Label.new()
				fl.text = "★ %s" % fshort
				fl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				fl.add_theme_font_size_override("font_size", 9)
				fl.add_theme_color_override("font_color", Color(0.56, 1.0, 0.74))
				out_row.add_child(fl)
		else:
			var un_lbl := Label.new()
			var f_note := (" · ★ %s" % String(finfo_b.get("short_name", ""))) if has_feat_b else ""
			un_lbl.text = "0/t Unstaffed%s" % f_note
			un_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			un_lbl.add_theme_font_size_override("font_size", 9)
			un_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.42))
			out_row.add_child(un_lbl)

		if out_row.get_child_count() > 0:
			pv.add_child(out_row)

		var bnrm := state.hex_map.get_tile_surface_normal(coord)
		var wp := state.hex_map.get_tile_surface_pos(coord) + bnrm * 0.92
		hex_overlay_widgets[coord] = {"panel": pill, "world_pos": wp, "normal": bnrm}


func _quick_add_staff(coord: Vector2i, slot_type: String) -> void:
	if slot_type == "specialist":
		var sres := state.assign_human(coord, "specialist", false)
		if bool(sres.get("ok", false)) and sfx != null:
			sfx.play("assign", 0.04)
		return
	if state.population.get_idle_normals(state.hex_map) > 0:
		var nres := state.assign_human(coord, "normal", false)
		if bool(nres.get("ok", false)) and sfx != null:
			sfx.play("assign", 0.04)
	elif state.population.get_idle_specialists(state.hex_map) > 0:
		open_downgrade_modal(coord, "No idle Normal humans remain.\nAssigning a trained Specialist to this Normal slot will PERMANENTLY DOWNGRADE them into a Normal human.\n\nProceed?")


func _refresh_horizon() -> void:
	if diorama != null:
		diorama.set_hovered_threat({})
	for ch in threats_box.get_children():
		threats_box.remove_child(ch)
		ch.queue_free()
	var clarity := state.get_horizon_clarity()
	if horizon_clarity_pill != null:
		var clbl := horizon_clarity_pill.get_node("Row/Label") as Label
		clbl.text = "%d%%" % int(round(clarity * 100.0))

	var proj_ctx := state.get_projected_threat_context()
	# Show actively raging Cataclysms first!
	var ordered: Array = []
	for inst in state.horizon.active_threats:
		if bool(inst.get("active", false)):
			ordered.append(inst)
	for inst in state.horizon.active_threats:
		if not bool(inst.get("active", false)):
			ordered.append(inst)

	for inst in ordered:
		var win := state.horizon.get_display_window(inst, clarity)
		var is_active := bool(win.get("active", false))
		var is_hidden := bool(win.get("hidden", false))
		var sev := String(inst["severity"])
		var is_frost := String(inst.get("visual_tag", "")) == "frost"

		var border := Color(0.96, 0.32, 0.28, 0.90) if is_active else (Color(0.86, 0.34, 0.28, 0.72) if sev == "FILTER" else (Color(0.76, 0.50, 0.92, 0.72) if sev == "CASCADE" else Color(0.88, 0.58, 0.26, 0.72)))
		var bg := Color(0.18, 0.06, 0.08, 0.94) if is_active else Color(0.055, 0.060, 0.076, 0.90)
		if is_active and is_frost:
			border = Color(0.42, 0.84, 0.98, 0.90)
			bg = Color(0.06, 0.14, 0.22, 0.94)

		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", ThemeFactory.accent_card(bg, border, true, 7, 10, 8))
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.tooltip_text = String(inst.get("counter_hint", ""))
		var scan_info: Dictionary = {} if is_hidden else state.get_threat_relevant_hexes(inst)
		var has_scan_hexes := not is_hidden and not Dictionary(scan_info.get("hexes", {})).is_empty()
		if has_scan_hexes:
			row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if not is_hidden:
			var cap_inst: Dictionary = inst
			row.mouse_entered.connect(func():
				_set_hovered_horizon_threat(cap_inst)
			)
			row.mouse_exited.connect(func():
				_set_hovered_horizon_threat({})
			)
			row.gui_input.connect(func(ev: InputEvent):
				if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
					_focus_threat_target(cap_inst)
			)
		threats_box.add_child(row)

		var rv := VBoxContainer.new()
		rv.add_theme_constant_override("separation", 5)
		rv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(rv)

		# Header row: Severity Badge + Threat Name + ETA Pill
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rv.add_child(top)

		var badge_txt := "⚡ ACTIVE" if is_active else (sev if sev != "CASCADE" else "CASCADE %d/3" % int(inst.get("stage", 1)))
		var badge_bg := Color(0.32, 0.09, 0.11, 0.90) if (is_active or sev == "FILTER") else (Color(0.20, 0.11, 0.28, 0.90) if sev == "CASCADE" else Color(0.24, 0.15, 0.07, 0.90))
		if is_active and is_frost:
			badge_bg = Color(0.08, 0.22, 0.34, 0.90)
		top.add_child(ThemeFactory.make_chip(badge_txt, badge_bg, Color(border.r, border.g, border.b, 0.55), Color(0.98, 0.92, 0.88), 9, 5, 1))

		var title := Label.new()
		title.text = String(win["label"])
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.clip_text = true
		ThemeFactory.apply_bold_font(title, 12)
		title.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88) if is_active else Color(0.94, 0.91, 0.85))
		top.add_child(title)

		var eta_lbl := Label.new()
		eta_lbl.text = String(win["eta_text"]).replace("ETA: ", "")
		ThemeFactory.apply_bold_font(eta_lbl, 10)
		eta_lbl.add_theme_color_override("font_color", border.lightened(0.22))
		top.add_child(eta_lbl)

		# Sleek 5px Countdown Bar
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 5)
		ThemeFactory.style_progress_bar(bar, border, Color(0.04, 0.05, 0.07, 0.92), Color(0.28, 0.30, 0.34, 0.38), 3)
		if is_active:
			var dur_tot := maxi(1, int(inst.get("duration_total", 3)))
			bar.max_value = float(dur_tot)
			bar.value = float(maxi(0, int(inst.get("turns_remaining", 1))))
		else:
			bar.max_value = 12.0
			bar.value = clampf(12.0 - float(inst["true_eta"]), 1.0, 12.0)
		rv.add_child(bar)

		# Live Readiness Status Pill + Live Fill Meter Bar (Warmth 2/5 ⚠ -> 5/5 ✓)!
		if not is_hidden:
			var rstat: Dictionary = state.horizon.get_threshold_status(inst, proj_ctx)
			if bool(rstat.get("has_check", false)):
				var ok := bool(rstat["passed"])
				var ratio := float(rstat.get("ratio", 1.0 if ok else 0.0))
				var rrow := HBoxContainer.new()
				rrow.add_theme_constant_override("separation", 6)
				rrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
				rv.add_child(rrow)
				var rchip := ThemeFactory.make_chip(
					("✓ READY · " if ok else "⚠ AT RISK · ") + String(rstat["summary"]),
					Color(0.08, 0.24, 0.15, 0.95) if ok else Color(0.32, 0.09, 0.10, 0.95),
					Color(0.40, 0.94, 0.62, 0.92) if ok else Color(1.0, 0.36, 0.30, 0.92),
					Color(0.76, 1.0, 0.84) if ok else Color(1.0, 0.78, 0.72),
					10, 7, 2
				)
				rrow.add_child(rchip)
				var rmeter := ProgressBar.new()
				rmeter.show_percentage = false
				rmeter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				rmeter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				rmeter.custom_minimum_size = Vector2(54, 8)
				rmeter.max_value = 100.0
				rmeter.value = roundf(clampf(ratio, 0.0, 1.0) * 100.0)
				var rfill := Color(0.36, 0.94, 0.58) if ok else (Color(0.98, 0.68, 0.24) if ratio >= 0.5 else Color(0.98, 0.34, 0.28))
				ThemeFactory.style_progress_bar(rmeter, rfill, Color(0.07, 0.06, 0.07, 0.94), rfill * 0.55, 3)
				rrow.add_child(rmeter)
				var unstaffed_cnt := int(scan_info.get("unstaffed_helpers", 0))
				if unstaffed_cnt > 0 and not ok:
					rrow.add_child(ThemeFactory.make_chip(
						"⚠ %d IDLE" % unstaffed_cnt,
						Color(0.28, 0.20, 0.05, 0.95),
						Color(1.0, 0.82, 0.24, 0.92),
						Color(1.0, 0.92, 0.56),
						9, 5, 1
					))
				elif is_active:
					var act_lbl := Label.new()
					act_lbl.text = "Draining!"
					act_lbl.add_theme_font_size_override("font_size", 10)
					act_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.56))
					rrow.add_child(act_lbl)

		var hint_txt := ""
		if is_active:
			hint_txt = String(inst.get("active_event", {}).get("summary", String(inst.get("counter_hint", ""))))
		else:
			hint_txt = String(inst.get("counter_hint", "")) if not is_hidden else "Build Watchtower or Solar Calendar to identify!"
		var click_note := " · Click to focus 3D camera" if has_scan_hexes else ""
		var scan_line := ("\n" + String(scan_info.get("summary", "")) + "\n(Hover highlights Cyan=Counter · Gold=Unstaffed · Red=Hazard%s)" % click_note) if not is_hidden else ""
		row.tooltip_text = "%s (%s)\n%s%s" % [String(win["label"]), String(win["eta_text"]), hint_txt, scan_line]
		var hint := Label.new()
		hint.text = hint_txt
		hint.clip_text = false
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		if is_active:
			hint.add_theme_color_override("font_color", Color(1.0, 0.86, 0.76))
		else:
			hint.add_theme_color_override("font_color", Color(0.76, 0.72, 0.66))
		hint.add_theme_font_size_override("font_size", 10)
		rv.add_child(hint)

	# Compact Risk Telemetry Pill in Horizon Header (full 5-vector breakdown on hover!)
	var rv_dict := state.horizon.risk_vectors
	if horizon_risk_pill != null:
		var tot_risk := 0
		var max_v := 0
		var rparts: Array[String] = []
		for vk: String in ["eco", "bio", "soc", "geo", "hub"]:
			var val := int(rv_dict.get(vk, 0))
			tot_risk += val
			max_v = maxi(max_v, val)
			rparts.append("%s: %d" % [vk.to_upper(), val])
		var rlbl := horizon_risk_pill.get_node("Row/Label") as Label
		rlbl.text = "%d" % tot_risk
		var rbg := Color(0.28, 0.09, 0.10, 0.94) if max_v >= 3 else (Color(0.24, 0.16, 0.08, 0.92) if tot_risk > 0 else Color(0.11, 0.10, 0.10, 0.88))
		var rbd := Color(1.0, 0.36, 0.30, 0.92) if max_v >= 3 else (Color(0.92, 0.62, 0.26, 0.84) if tot_risk > 0 else Color(0.36, 0.34, 0.32, 0.60))
		var rfg := Color(1.0, 0.78, 0.72) if max_v >= 3 else (Color(1.0, 0.88, 0.58) if tot_risk > 0 else Color(0.68, 0.66, 0.62))
		horizon_risk_pill.add_theme_stylebox_override("panel", ThemeFactory.pill_box(rbg, rbd, 6, 6, 1))
		rlbl.add_theme_color_override("font_color", rfg)
		horizon_risk_pill.tooltip_text = "6-VECTOR EXTINCTION RISK FOOTPRINT\n" + "  ·  ".join(rparts) + "\nHigher vectors raise the likelihood of matching catastrophes."


func _set_hovered_horizon_threat(threat_inst: Dictionary) -> void:
	_hovered_horizon_threat = threat_inst
	if diorama != null:
		if threat_inst.is_empty():
			diorama.set_hovered_threat({})
		elif armed_card_index < 0:
			diorama.set_hovered_threat(threat_inst)
	var any_changed := false
	for cw in _hand_cards:
		if cw == null or not is_instance_valid(cw):
			continue
		var hit := (not threat_inst.is_empty()) and state != null and state.does_card_counter_threat(cw.card_data, threat_inst)
		if cw.threat_highlighted != hit:
			cw.set_threat_highlight(hit)
			any_changed = true
	if any_changed:
		_layout_hand_cards(_hand_hovered_index, true)


func _focus_threat_target(threat_inst: Dictionary) -> void:
	if state == null or diorama == null or threat_inst.is_empty():
		return
	var scan := state.get_threat_relevant_hexes(threat_inst)
	var hmap: Dictionary = scan.get("hexes", {})
	if hmap.is_empty():
		_on_tile_event_triggered(String(threat_inst.get("name", "Threat")), "No relevant structures built yet — build or research counters from the Shop & Tech Tree!", "info")
		return
	# Priority ordering: 1) Unstaffed counters (amber), 2) Emitting hazards (crimson), 3) Active counters (cyan)
	var ordered: Array[Vector2i] = []
	for role_key: String in ["unstaffed_helper", "hazard", "helper"]:
		for c in hmap:
			if String(hmap[c]) == role_key:
				ordered.append(c)
	if ordered.is_empty():
		return
	var tid := String(threat_inst.get("id", ""))
	var idx := int(_threat_focus_cycle.get(tid, 0)) % ordered.size()
	_threat_focus_cycle[tid] = idx + 1
	var target: Vector2i = ordered[idx]
	var role := String(hmap[target])
	diorama.set_hovered_threat(threat_inst)
	diorama.focus_on_hex(target)
	selected_hex = target
	_refresh_hex_inspector()
	_apply_panel_toggles()
	if sfx != null:
		sfx.play("click", 0.03)
	var t := state.hex_map.get_tile(target)
	var bname := String(state.data.get_card(String(t.get("building_id", ""))).get("name", "Structure"))
	var tname := String(threat_inst.get("name", "Threat"))
	var msg := ""
	var sev := "info"
	if role == "unstaffed_helper":
		msg = "Focused UNSTAFFED %s — staff it to counter %s! (%d/%d)" % [bname, tname, idx + 1, ordered.size()]
		sev = "warn"
	elif role == "hazard":
		msg = "Focused HAZARD %s — unstaff or replace to ease %s! (%d/%d)" % [bname, tname, idx + 1, ordered.size()]
		sev = "danger"
	else:
		msg = "Focused active counter %s defending against %s (%d/%d)" % [bname, tname, idx + 1, ordered.size()]
		sev = "good"
	_on_tile_event_triggered("CAMERA FOCUS · " + tname, msg, sev)


func _make_era_scan_chip(sys_key: String, label_text: String, bg: Color, border: Color, fg: Color, tip: String) -> Button:
	var btn := Button.new()
	btn.name = "EraChip_" + sys_key
	btn.text = label_text
	btn.tooltip_text = tip
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", 11)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg.lightened(0.18))
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	var sb_n := ThemeFactory.pill_box(bg, border, 7, 7, 2)
	var sb_h := ThemeFactory.pill_box(bg.lightened(0.12), border.lightened(0.20), 7, 7, 2)
	sb_h.set_border_width_all(2)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	btn.mouse_entered.connect(func():
		if state != null and diorama != null:
			var sc := state.get_era_system_relevant_hexes(sys_key)
			diorama.set_scan_hexes(sc.get("hexes", {}))
	)
	btn.mouse_exited.connect(func():
		if diorama != null:
			diorama.set_scan_hexes({})
	)
	btn.pressed.connect(func():
		_focus_era_system(sys_key)
	)
	return btn


func _focus_era_system(sys_key: String) -> void:
	if state == null or diorama == null:
		return
	var scan := state.get_era_system_relevant_hexes(sys_key)
	var hmap: Dictionary = scan.get("hexes", {})
	var slabel := String(scan.get("label", "Era System"))
	if hmap.is_empty():
		_on_tile_event_triggered(slabel.to_upper(), String(scan.get("summary", "No matching structures built yet.")), "info")
		return
	var ordered: Array[Vector2i] = []
	for role_key: String in ["hazard", "unstaffed_helper", "helper"]:
		for c in hmap:
			if String(hmap[c]) == role_key:
				ordered.append(c)
	if ordered.is_empty():
		return
	var cyc_key := "era_" + sys_key
	var idx := int(_threat_focus_cycle.get(cyc_key, 0)) % ordered.size()
	_threat_focus_cycle[cyc_key] = idx + 1
	var target: Vector2i = ordered[idx]
	var role := String(hmap[target])
	diorama.set_scan_hexes(hmap)
	diorama.focus_on_hex(target)
	selected_hex = target
	_refresh_hex_inspector()
	_apply_panel_toggles()
	if sfx != null:
		sfx.play("click", 0.03)
	var t := state.hex_map.get_tile(target)
	var bname := String(state.data.get_card(String(t.get("building_id", ""))).get("name", "Structure"))
	var sev := "good"
	var msg := "Focused %s — active %s contributor (%d/%d)" % [bname, slabel, idx + 1, ordered.size()]
	if role == "hazard":
		sev = "danger"
		msg = "Focused %s — straining/emitting in %s! (%d/%d)" % [bname, slabel, idx + 1, ordered.size()]
	elif role == "unstaffed_helper":
		sev = "warn"
		msg = "Focused UNSTAFFED %s — staff it to boost %s! (%d/%d)" % [bname, slabel, idx + 1, ordered.size()]
	_on_tile_event_triggered("SYSTEM SCAN · " + slabel.to_upper(), msg, sev)


func _refresh_hand() -> void:
	for tw_key in _hand_tweens:
		var tw: Tween = _hand_tweens[tw_key] as Tween
		if tw != null and tw.is_valid():
			tw.kill()
	_hand_tweens.clear()
	_hand_cards.clear()
	_hand_hovered_index = -1
	for ch in hand_box.get_children():
		hand_box.remove_child(ch)
		ch.queue_free()
	if armed_card_index >= state.deck.hand.size():
		armed_card_index = -1
		card_selected_for_preview.emit(-1)

	var hand_threat_ctx := state.get_projected_threat_context()
	for i in range(state.deck.hand.size()):
		var cid := state.deck.hand[i]
		var card := state.data.get_card(cid)
		var is_struct := String(card.get("type", "")) == "STRUCTURE"
		var ap_ok := state.ap >= int(card.get("ap_cost", 1))
		var res_ok := true
		var rcost: Dictionary = card.get("resource_cost", {})
		for rk in rcost:
			if int(state.resources.get(rk, 0)) < int(rcost[rk]):
				res_ok = false
				break
		var playable := (not state.in_shop_phase) and ap_ok and res_ok
		if not is_struct:
			playable = state.can_play_card(i)["ok"]
		var cw := CardWidget.new()
		cw.hand_managed = true
		cw.setup(i, card, i == armed_card_index, playable, state.ap, state.resources, state.data, state.population.cohort_scale, state.current_age)
		var c_tags := state.get_card_threat_counter_tags(card, hand_threat_ctx)
		if not c_tags.is_empty():
			cw.set_counter_tags(c_tags)
		if not _hovered_horizon_threat.is_empty() and state.does_card_counter_threat(card, _hovered_horizon_threat):
			cw.set_threat_highlight(true)
		cw.size = cw.custom_minimum_size
		cw.card_clicked.connect(_on_card_clicked)
		cw.card_hovered.connect(_on_hand_card_hovered)
		cw.card_inspect_requested.connect(_open_card_inspector)
		hand_box.add_child(cw)
		_hand_cards.append(cw)
	_layout_hand_cards(-1, false)
	call_deferred("_layout_hand_cards", _hand_hovered_index, false)

	var turn_draw := state.get_turn_draw_count()
	var mh_bd := state.get_max_hand_size_breakdown()
	var max_h := int(mh_bd["total"])
	var hand_full := state.deck.hand.size() >= max_h
	var mh_parts: Array[String] = ["%d Base" % int(mh_bd["base"])]
	if int(mh_bd["dna"]) > 0:
		mh_parts.append("+%d DNA" % int(mh_bd["dna"]))
	if int(mh_bd["tech"]) > 0:
		mh_parts.append("+%d Tech" % int(mh_bd["tech"]))
	if int(mh_bd.get("soul", 0)) > 0:
		mh_parts.append("+%d Soul" % int(mh_bd["soul"]))
	if int(mh_bd["buildings"]) > 0:
		mh_parts.append("+%d Storage" % int(mh_bd["buildings"]))
	deck_counts_lbl.text = "%d/%d%s · +%d/t" % [state.deck.hand.size(), max_h, " FULL" if hand_full else "", turn_draw]
	deck_counts_lbl.tooltip_text = "Hand: %d / %d max (%s)  |  Fresh Draw/Turn: %d\nIncrease Max Hand via Ancestral Memory DNA or Granaries / Clay Archives.\nUnplayed cards (except Retain) discard at End Turn. Click ⊕ or Right-Click any card to enlarge." % [
		state.deck.hand.size(), max_h, " ".join(mh_parts), turn_draw
	]
	deck_counts_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.34) if hand_full else Color(0.84, 0.80, 0.72))
	if salvage_all_btn != null:
		var obs := state.get_obsolete_hand_summary()
		var obs_cnt := int(obs["count"])
		var show_salvage := state.run_active and not state.awaiting_reformation and not state.in_shop_phase and (obs_cnt >= 2 or (obs_cnt >= 1 and hand_full))
		salvage_all_btn.visible = show_salvage
		if show_salvage:
			var prof := state.get_era_resource_profile()
			salvage_all_btn.text = "↻ Salvage %d Obsolete (+%d %s · 0 AP)" % [
				obs_cnt, int(obs["total_mat"]), String(prof["mat_short"])
			]
			salvage_all_btn.tooltip_text = "Permanently burn all %d outdated prior-Age cards in your hand for 0 AP.\nGrants +%d %s and +%d%% Golden Age Momentum (never touches Relics or 1-AP Burdens)." % [
				obs_cnt, int(obs["total_mat"]), String(prof["mat_name"]), int(obs["total_ga"])
			]
	if deck_view_btn != null:
		deck_view_btn.text = "%d" % state.deck.get_all_deck_cards().size()
		deck_view_btn.tooltip_text = "Full Civilization Deck (%d cards)" % state.deck.get_all_deck_cards().size()
	if draw_pile_btn != null:
		draw_pile_btn.text = "%d" % state.deck.draw_pile.size()
		var dfc := state.get_draw_pile_forecast()
		var pool_tag := "%d in Draw Pile%s" % [
			int(dfc["draw_pile_size"]),
			" (+Discard reshuffle = %d pool)" % int(dfc["pool_size"]) if bool(dfc["will_reshuffle"]) else ""
		]
		var counter_line := ""
		if int(dfc["counter_cards"]) > 0:
			counter_line = "\n★ AT-RISK Threat Counter Odds: %d%% (%d counter%s in pool)" % [
				int(dfc["counter_draw_pct"]),
				int(dfc["counter_cards"]),
				"" if int(dfc["counter_cards"]) == 1 else "s",
			]
		var alert_parts: Array[String] = []
		if int(dfc["outdated"]) > 0:
			alert_parts.append("%d Outdated" % int(dfc["outdated"]))
		if int(dfc["burdens"]) > 0:
			alert_parts.append("%d Burden%s" % [int(dfc["burdens"]), "" if int(dfc["burdens"]) == 1 else "s"])
		var alert_line := ("\n⚠ Pool Clutter: " + " · ".join(alert_parts)) if not alert_parts.is_empty() else ""
		draw_pile_btn.tooltip_text = "DRAW PILE FORECAST  (%s)\nNext Dawn Draw: %d cards (Max Hand %d)\nPool Mix: %d Structures · %d Policies/Counters · %d Relics%s%s\n\nClick to inspect Draw Pile (bought cards shuffle randomly in)." % [
			pool_tag,
			int(dfc["next_draw"]),
			int(dfc["max_hand"]),
			int(dfc["structures"]),
			int(dfc["actions"]),
			int(dfc["relics"]),
			counter_line,
			alert_line,
		]
	if discard_pile_btn != null:
		discard_pile_btn.text = "%d" % state.deck.discard_pile.size()
		discard_pile_btn.tooltip_text = "Discard Pile (%d cards) — Unplayed cards go here and reshuffle when Draw empties" % state.deck.discard_pile.size()
	if burned_pile_btn != null:
		burned_pile_btn.text = "%d" % state.deck.exhaust_pile.size()
		burned_pile_btn.tooltip_text = "Burned / Exhausted (%d cards)" % state.deck.exhaust_pile.size()
	if deck_modal != null and deck_modal.visible:
		_refresh_deck_modal()

	# Only show the floating hint pill when a card is actively armed (keeps map clean when idle!)
	_sync_hint_panel_layout()
	_refresh_hover_tooltip()


func _sync_hint_panel_layout() -> void:
	if hint_panel == null or state == null:
		return
	if armed_card_index >= 0 and armed_card_index < state.deck.hand.size() and not state.in_shop_phase:
		var ac := state.data.get_card(state.deck.hand[armed_card_index])
		var ac_id := String(ac.get("id", ""))
		var b_list: Array[String] = []
		for b in ac.get("biomes", []):
			b_list.append(String(b).capitalize())
		var b_str := "Any Land" if b_list.is_empty() else ", ".join(b_list)
		var warn_destroy := ""
		if String(ac.get("type", "")) == "STRUCTURE" and state.hex_map.has_tile(hovered_hex):
			var ht := state.hex_map.get_tile(hovered_hex)
			var hfid := String(ht.get("feature", ""))
			if not hfid.is_empty() and not HexMap.is_dangerous_feature(hfid):
				if not HexMap.is_building_compatible_with_feature(hfid, ac_id):
					var chk := state.can_play_card(armed_card_index, hovered_hex)
					if bool(chk.get("ok", false)):
						var hfi := HexMap.get_feature_info(hfid)
						warn_destroy = "⚠ CAUTION: Building %s here DESTROYS %s (%s)!" % [
							String(ac["name"]), String(hfi.get("name", hfid)), String(hfi.get("short_tag", ""))
						]
		if not warn_destroy.is_empty():
			hint_lbl.text = warn_destroy
			hint_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.62))
			hint_panel.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.24, 0.12, 0.05, 0.96), Color(1.0, 0.56, 0.16, 0.96), 14))
		else:
			hint_lbl.text = "ARMED: %s  ·  Biomes: %s  ·  Click glowing hex to Build (ESC to cancel)" % [String(ac["name"]), b_str]
			hint_lbl.add_theme_color_override("font_color", Color(0.98, 0.92, 0.74))
			hint_panel.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.08, 0.10, 0.14, 0.94), Color(0.95, 0.78, 0.36, 0.92), 14))
		var top_y := 90.0 if (onboarding_strip != null and onboarding_strip.visible) else 50.0
		hint_panel.offset_top = top_y
		hint_panel.offset_bottom = top_y + 32.0
		hint_panel.z_index = 44
		hint_panel.visible = true
	else:
		hint_panel.visible = false


func _on_hand_card_hovered(idx: int, is_hovered: bool) -> void:
	if is_hovered:
		if _hand_hovered_index != idx and sfx != null:
			sfx.play("hover", 0.06)
		_hand_hovered_index = idx
	elif _hand_hovered_index == idx:
		_hand_hovered_index = -1
	_layout_hand_cards(_hand_hovered_index, true)


func _layout_hand_cards(hovered_idx: int = -1, animate: bool = false) -> void:
	if hand_box == null or _hand_cards.is_empty():
		return
	var n := _hand_cards.size()
	var card_w := 214.0
	var uniform_h := 254.0
	for cw_m in _hand_cards:
		if cw_m != null and is_instance_valid(cw_m):
			var ms := cw_m.get_combined_minimum_size()
			card_w = maxf(card_w, ms.x)
			uniform_h = maxf(uniform_h, ms.y)
	card_w = minf(card_w, 256.0)
	uniform_h = clampf(uniform_h, 254.0, 294.0)
	var avail_w := hand_box.size.x
	if avail_w < 100.0:
		avail_w = maxf(260.0, size.x - 620.0)
	var avail_h := hand_box.size.y
	if avail_h < 100.0:
		avail_h = 282.0

	var max_gap := 8.0
	var step := 0.0
	if n > 1:
		step = minf(card_w + max_gap, maxf(28.0, (avail_w - card_w) / float(n - 1)))
	var total_w := card_w + step * float(maxi(0, n - 1))
	var start_x := maxf(0.0, (avail_w - total_w) * 0.5)
	var overlap_amt := maxf(0.0, card_w - step) if n > 1 else 0.0
	var spread_near := minf(42.0, overlap_amt * 0.55)
	var spread_far := spread_near * 0.45

	for i in range(n):
		var cw: CardWidget = _hand_cards[i]
		if cw == null or not is_instance_valid(cw):
			continue
		var norm_t := (float(i) / float(n - 1) - 0.5) * 2.0 if n > 1 else 0.0
		# Classic TCG fan: outer cards rest cleanly on the bottom baseline, inner cards lift gently upward
		var arch_y := -(1.0 - absf(norm_t)) * (5.0 if n >= 4 else 0.0)
		var ms_i := cw.get_combined_minimum_size()
		var actual_cw := maxf(card_w, ms_i.x)
		var actual_h := maxf(uniform_h, ms_i.y)
		cw.size = Vector2(actual_cw, actual_h)
		cw.pivot_offset = Vector2(actual_cw * 0.5, actual_h)

		var base_x := clampf(start_x + step * float(i), 0.0, maxf(0.0, avail_w - actual_cw))
		var base_y := (avail_h - actual_h - 4.0) + arch_y
		var is_hov := (i == hovered_idx)
		var is_arm := (i == armed_card_index)
		var is_thr := cw.threat_highlighted

		var target_x := base_x
		if hovered_idx >= 0 and not is_hov and overlap_amt > 1.0:
			var dist := absi(i - hovered_idx)
			var push := spread_near if dist == 1 else (spread_far if dist == 2 else 0.0)
			if i < hovered_idx:
				target_x = maxf(0.0, base_x - push)
			else:
				target_x = minf(maxf(0.0, avail_w - actual_cw), base_x + push)

		var target_y := base_y - (34.0 if is_hov else (18.0 if is_thr else (14.0 if is_arm else 0.0)))
		var target_pos := Vector2(target_x, target_y)
		var target_scale := Vector2(1.10, 1.10) if is_hov else (Vector2(1.05, 1.05) if is_thr else (Vector2(1.04, 1.04) if is_arm else Vector2.ONE))
		cw.z_index = 30 if is_hov else ((22 + i) if is_thr else ((16 + i) if is_arm else (2 + i)))

		if _hand_tweens.has(i):
			var old_tw: Tween = _hand_tweens[i] as Tween
			if old_tw != null and old_tw.is_valid():
				old_tw.kill()
		if animate and is_inside_tree():
			var tw := create_tween().set_parallel(true)
			tw.tween_property(cw, "position", target_pos, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			tw.tween_property(cw, "scale", target_scale, 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			_hand_tweens[i] = tw
		else:
			cw.position = target_pos
			cw.scale = target_scale


func _on_hex_hovered(coord: Vector2i) -> void:
	hovered_hex = coord
	_sync_hint_panel_layout()
	_refresh_hover_tooltip()


func _refresh_hover_tooltip() -> void:
	if hover_tooltip_panel == null or state == null:
		return
	if not state.hex_map.has_tile(hovered_hex):
		hover_tooltip_panel.visible = false
		return

	var t := state.hex_map.get_tile(hovered_hex)
	var biome := String(t["biome"])
	var globe_reg := state.hex_map.get_globe_region_name(hovered_hex) if state.hex_map.is_globe else ""
	var bname := ("%s (%s)" % [globe_reg, biome.capitalize()]) if not globe_reg.is_empty() else biome.capitalize()
	var bid := String(t["building_id"])
	var fid := String(t.get("feature", ""))
	var finfo := HexMap.get_feature_info(fid) if not fid.is_empty() else {}
	var is_danger := bool(finfo.get("dangerous", false))
	var unlock_info := HexMap.get_tile_unlock_info(biome, state.tech_tree.discovered)
	var usable := bool(unlock_info["usable"])
	var fresh := state.hex_map.is_freshwater(hovered_hex)

	if armed_card_index >= 0 and armed_card_index < state.deck.hand.size():
		var card := state.data.get_card(state.deck.hand[armed_card_index])
		var cid := String(card.get("id", ""))
		var chk := state.can_play_card(armed_card_index, hovered_hex)
		var border := Color(0.96, 0.34, 0.30)
		var bg := Color(0.24, 0.10, 0.10, 0.96)
		var txt := ""
		if chk["ok"]:
			var mode := String(chk.get("mode", "build"))
			var refund := float(chk.get("refund_ratio", 0.0))
			var cost_parts: Array[String] = ["%d AP" % int(card.get("ap_cost", 1))]
			for rk in card.get("resource_cost", {}):
				var amt := int(ceil(float(card["resource_cost"][rk]) * (1.0 - refund)))
				cost_parts.append("%d %s" % [amt, String(rk).capitalize()])
			var cost_str := ", ".join(cost_parts)
			var fw_tag := "  ·  ~ Fresh Water" if fresh else ""
			if is_danger and bid.is_empty():
				var risk_pct := int(round(HexMap.get_danger_fail_chance(fid, state.tech_tree.discovered, cid) * 100.0))
				var pstr := HexMap.format_payout(finfo.get("immediate_payout", {}))
				border = Color(1.0, 0.32, 0.20)
				bg = Color(0.28, 0.08, 0.08, 0.97)
				txt = "⚠ RISKY BUILD: %s on %s (%s)  [%s]\n%d%% AMBUSH RISK: Card BURNED (no build) & -1 Human!  |  Conquest Payout: %s" % [
					String(card["name"]), String(finfo["name"]), bname, cost_str, risk_pct, pstr
				]
			elif mode == "stack":
				border = Color(1.0, 0.85, 0.25)
				bg = Color(0.24, 0.19, 0.09, 0.96)
				txt = "▲ STACK %s → Lv %d (+1 Slot)  [%s]" % [String(card["name"]), int(t["level"]) + 1, cost_str]
			elif mode == "evolve":
				border = Color(0.32, 0.92, 1.0)
				bg = Color(0.09, 0.20, 0.26, 0.96)
				txt = "⚡ EVOLVE → %s (-50%% Refund!)  [%s]" % [String(card["name"]), cost_str]
				if not finfo.is_empty() and not is_danger:
					if HexMap.is_building_compatible_with_feature(fid, cid):
						txt += "\n★ Preserves & harnesses %s (%s kept!)" % [String(finfo["name"]), String(finfo["short_tag"])]
					else:
						txt += "\n⚠ DESTROYS %s (%s lost — incompatible! Needs: %s)" % [String(finfo["name"]), String(finfo["short_tag"]), String(finfo.get("compatible_hint", "matching buildings"))]
						border = Color(1.0, 0.56, 0.22)
						bg = Color(0.28, 0.14, 0.08, 0.97)
			elif mode == "replace":
				var old_name := String(state.data.get_card(bid).get("name", "Outdated"))
				border = Color(0.98, 0.76, 0.30)
				bg = Color(0.24, 0.16, 0.08, 0.96)
				txt = "↻ REPLACE Outdated %s → %s (-25%% Salvage)  [%s]" % [old_name, String(card["name"]), cost_str]
				if not finfo.is_empty() and not is_danger:
					if HexMap.is_building_compatible_with_feature(fid, cid):
						txt += "\n★ Preserves & harnesses %s (%s kept!)" % [String(finfo["name"]), String(finfo["short_tag"])]
						border = Color(0.42, 0.98, 0.62)
						bg = Color(0.09, 0.22, 0.14, 0.97)
					else:
						txt += "\n⚠ DESTROYS %s (%s lost — incompatible! Needs: %s)" % [String(finfo["name"]), String(finfo["short_tag"]), String(finfo.get("compatible_hint", "matching buildings"))]
						border = Color(1.0, 0.48, 0.22)
						bg = Color(0.28, 0.13, 0.08, 0.97)
			elif not finfo.is_empty():
				if HexMap.is_building_compatible_with_feature(fid, cid):
					var pstr := HexMap.format_payout(finfo.get("immediate_payout", {}))
					border = Color(0.42, 0.98, 0.62)
					bg = Color(0.09, 0.23, 0.14, 0.97)
					txt = "✓ BUILD %s on %s · ★ %s HARNESSED%s  [%s]\nPreserves %s while worked (+%s immediately!)" % [
						String(card["name"]), bname, String(finfo["name"]), fw_tag, cost_str, String(finfo["short_tag"]), pstr.trim_prefix("+")
					]
				else:
					border = Color(1.0, 0.54, 0.20)
					bg = Color(0.28, 0.14, 0.08, 0.97)
					txt = "⚠ BUILD %s on %s — DESTROYS %s!%s  [%s]\nIncompatible building clears %s (%s lost)! Compatible: %s" % [
						String(card["name"]), bname, String(finfo["name"]), fw_tag, cost_str,
						String(finfo["name"]), String(finfo["short_tag"]), String(finfo.get("compatible_hint", "matching buildings"))
					]
			else:
				border = Color(0.38, 0.96, 0.62)
				bg = Color(0.10, 0.22, 0.14, 0.96)
				txt = "✓ BUILD %s on %s%s  [%s]" % [String(card["name"]), bname, fw_tag, cost_str]
			var yprev := state.get_placement_yield_preview(hovered_hex, cid)
			var yprof := state.get_era_resource_profile()
			var yparts: Array[String] = []
			if int(yprev.get("food", 0)) > 0:
				yparts.append("+%d %s/t" % [int(yprev["food"]), String(yprof["food_short"])])
			if int(yprev.get("materials", 0)) > 0:
				yparts.append("+%d %s/t" % [int(yprev["materials"]), String(yprof["mat_short"])])
			if int(yprev.get("warmth", 0)) > 0:
				yparts.append("+%d Warm/t" % int(yprev["warmth"]))
			if int(yprev.get("insight", 0)) > 0:
				yparts.append("+%d %s/t" % [int(yprev["insight"]), String(yprof["ins_short"])])
			for ytag in yprev.get("tags", []):
				yparts.append(String(ytag))
			if not yparts.is_empty():
				var wnote := " (per worker)" if bool(yprev.get("per_worker", false)) else " (passive)"
				txt += "\n⚡ YIELD HERE%s: %s" % [wnote, " · ".join(yparts)]
			var sprev := state.hex_map.get_placement_synergy_preview(hovered_hex, cid, state.data)
			var slinks: Array = sprev.get("links", [])
			if not slinks.is_empty():
				var sparts: Array[String] = []
				for lnk in slinks:
					if String(lnk.get("direction", "self")) == "self":
						sparts.append("%s (%s)" % [String(lnk["text"]), String(lnk["neighbor_name"])])
					else:
						sparts.append(String(lnk["text"]))
				txt += "\n★ Adjacency Synergy: " + ", ".join(sparts)
				if not is_danger and HexMap.is_building_compatible_with_feature(fid, cid):
					border = Color(1.0, 0.88, 0.34)
		elif not usable:
			border = Color(0.98, 0.52, 0.26)
			bg = Color(0.24, 0.11, 0.08, 0.97)
			txt = "[LOCKED] %s  (%s)\n%s" % [String(unlock_info["title"]), String(unlock_info["requirement"]), String(unlock_info["description"])]
		else:
			txt = "✕ %s" % String(chk.get("reason", "Cannot build here"))
		hover_tooltip_panel.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(bg, border, 8))
		hover_tooltip_lbl.text = txt
		hover_tooltip_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.72) if (chk["ok"] and (is_danger or (not finfo.is_empty() and not HexMap.is_building_compatible_with_feature(fid, cid)))) else (Color(1.0, 0.96, 0.88) if chk["ok"] else (Color(1.0, 0.86, 0.68) if not usable else Color(1.0, 0.72, 0.68))))
		hover_tooltip_panel.visible = true
		hover_tooltip_panel.reset_size()
	else:
		var proj_h := state.get_projected_yields() if not bid.is_empty() else {}
		if not usable:
			# Prominent informative tooltip whenever highlighting an unusable/locked hex!
			var txt := "[LOCKED] %s  ·  %s\n%s" % [
				String(unlock_info["title"]),
				String(unlock_info["requirement"]),
				String(unlock_info["description"]),
			]
			hover_tooltip_panel.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.22, 0.11, 0.08, 0.96), Color(0.98, 0.56, 0.28, 0.96), 8))
			hover_tooltip_lbl.text = txt
			hover_tooltip_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.72))
			hover_tooltip_panel.visible = true
			hover_tooltip_panel.reset_size()
		elif is_danger:
			var risk_pct := int(round(HexMap.get_danger_fail_chance(fid, state.tech_tree.discovered) * 100.0))
			var pstr := HexMap.format_payout(finfo.get("immediate_payout", {}))
			var mit_name := String(finfo.get("mitigate_tech_name", "Spears"))
			var mit_pct := int(round(float(finfo.get("mitigate_chance", 0.15)) * 100.0))
			var card_hint := String(finfo.get("mitigate_card_hint", "Hunting Party"))
			var loss_label := "-%s %s" % [state.population.format_units(1), state.population.get_unit_noun(1)]
			var txt := "⚠ DANGER: %s (%s)  ·  %d%% Risk\nBuilding Risk: Card BURNED (no build) & %s  |  Conquest Payout: %s\nTip: Research %s to lower risk to %d%% (or build %s)" % [
				String(finfo["name"]), bname, risk_pct, loss_label, pstr, mit_name, mit_pct, card_hint
			]
			hover_tooltip_panel.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.26, 0.08, 0.09, 0.97), Color(1.0, 0.28, 0.24, 1.0), 8))
			hover_tooltip_lbl.text = txt
			hover_tooltip_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.76))
			hover_tooltip_panel.visible = true
			hover_tooltip_panel.reset_size()
		elif not finfo.is_empty():
			var fw_tag := "  ·  ~ Fresh Water" if fresh else ""
			var bldg_tag := ""
			var out_note := ""
			var old_note := ""
			if not bid.is_empty():
				var c := state.data.get_card(bid)
				var eeff := HexMap.get_building_era_efficiency(int(c.get("age", 1)), state.current_age)
				bldg_tag = "  ·  %s Lv %d" % [String(c["name"]), int(t["level"])]
				var ol := _format_tile_output_line(hovered_hex, proj_h)
				if not ol.is_empty():
					out_note = "\n" + ol
				if eeff < 1.0:
					old_note = "\n⚠ OUTDATED (Age %d · %d%% output) — Evolve or overbuild with an Age %d structure!" % [int(c.get("age", 1)), int(round(eeff * 100.0)), state.current_age]
			var body_txt := out_note if not bid.is_empty() else ("\n" + String(finfo["summary"]))
			var txt := "★ %s (%s)%s%s%s%s" % [String(finfo["name"]), bname, fw_tag, bldg_tag, body_txt, old_note]
			hover_tooltip_panel.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.09, 0.19, 0.12, 0.95), Color(0.42, 0.94, 0.58, 0.95), 8))
			hover_tooltip_lbl.text = txt
			hover_tooltip_lbl.add_theme_color_override("font_color", Color(0.86, 1.0, 0.88))
			hover_tooltip_panel.visible = true
			hover_tooltip_panel.reset_size()
		else:
			var canal_irr := state.hex_map.is_canal_irrigated(hovered_hex)
			var txt := "%s Hex" % bname
			if canal_irr:
				txt += "  ·  ~ Canal Irrigated (Fresh Water & Rich Soil)"
			elif fresh:
				txt += "  ·  ~ Fresh Water (River/Lake +1 Food)"
			if state.is_agrarian_mechanics_active() and biome != "ocean" and biome != "lake" and biome != "mountain":
				var sinfo := HexMap.get_soil_info(int(t.get("soil", 3)))
				var fd := int(sinfo["food_delta"])
				var fd_str := ("+%d" % fd) if fd > 0 else ("%d" % fd)
				txt += "  ·  Soil: %s %d/3 (%s Food)" % [String(sinfo["label"]), int(sinfo["level"]), fd_str]
			if not bid.is_empty():
				var c := state.data.get_card(bid)
				var eeff := HexMap.get_building_era_efficiency(int(c.get("age", 1)), state.current_age)
				txt += "  ·  %s Lv %d" % [String(c["name"]), int(t["level"])]
				var ol := _format_tile_output_line(hovered_hex, proj_h)
				if not ol.is_empty():
					txt += "\n" + ol
				if eeff < 1.0:
					txt += "\n⚠ OUTDATED (Age %d · %d%% output) — Evolve or overbuild with an Age %d structure!" % [int(c.get("age", 1)), int(round(eeff * 100.0)), state.current_age]
			else:
				match biome:
					"hills": txt += " (+1 Materials for Quarries)"
					"forest": txt += " (Valid: Foragers, Hunting, Camps)"
					"plains": txt += " (Versatile open terrain)"
					"coast": txt += " (Coastal trade & shelter)"
					"desert": txt += " (Irrigated — open for building!)"
			hover_tooltip_panel.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.12, 0.11, 0.09, 0.92), Color(0.32, 0.78, 0.94, 0.90) if fresh else Color(0.70, 0.58, 0.36, 0.85), 7))
			hover_tooltip_lbl.text = txt
			hover_tooltip_lbl.add_theme_color_override("font_color", Color(0.95, 0.90, 0.80))
			hover_tooltip_panel.visible = true
			hover_tooltip_panel.reset_size()


func _refresh_hex_inspector() -> void:
	if not state.hex_map.has_tile(selected_hex):
		hex_panel.visible = false
		return
	hex_panel.visible = true
	var t := state.hex_map.get_tile(selected_hex)
	var biome := String(t["biome"])
	var bid := String(t["building_id"])
	var fid := String(t.get("feature", ""))
	var finfo := HexMap.get_feature_info(fid) if not fid.is_empty() else {}
	var is_danger := bool(finfo.get("dangerous", false))
	var unlock_info := HexMap.get_tile_unlock_info(biome, state.tech_tree.discovered)
	var canal_irr := state.hex_map.is_canal_irrigated(selected_hex)
	var fresh := state.hex_map.is_freshwater(selected_hex)

	var water_badge := "  ~ CANAL" if canal_irr else ("  ~ RIVER/LAKE" if fresh else "")
	var g_reg := state.hex_map.get_globe_region_name(selected_hex) if state.hex_map.is_globe else ""
	var tile_head := ("%s · %s" % [g_reg, biome.capitalize()]) if not g_reg.is_empty() else ("%s Hex (%d, %d)" % [biome.capitalize(), selected_hex.x, selected_hex.y])
	hex_title_lbl.text = "%s%s%s" % [
		tile_head,
		"  ★ CAPITAL" if bool(t.get("is_capital", false)) else ("  ⚠ DANGER" if is_danger else ""),
		water_badge,
	]

	var soil_line := ""
	if state.is_agrarian_mechanics_active() and biome != "ocean" and biome != "lake" and biome != "mountain":
		var sinfo := HexMap.get_soil_info(int(t.get("soil", 3)))
		var fd := int(sinfo["food_delta"])
		var fd_str := ("+%d Food" % fd) if fd > 0 else ("%d Food" % fd if fd < 0 else "normal")
		soil_line = "\nSoil Fertility: %s (%d/3 · %s)" % [String(sinfo["label"]), int(sinfo["level"]), fd_str]
		if int(sinfo["level"]) <= 1:
			soil_line += " — Unstaff to recover or chain Irrigation Canal!"

	for ch in hex_staff_box.get_children():
		hex_staff_box.remove_child(ch)
		ch.queue_free()

	if bid.is_empty():
		if not bool(unlock_info["usable"]):
			hex_info_lbl.text = "[LOCKED] %s\n%s\n%s" % [
				String(unlock_info["title"]),
				String(unlock_info["requirement"]),
				String(unlock_info["description"]),
			]
			return
		if is_danger:
			var risk_pct := int(round(HexMap.get_danger_fail_chance(fid, state.tech_tree.discovered) * 100.0))
			var pstr := HexMap.format_payout(finfo.get("immediate_payout", {}))
			hex_info_lbl.text = "⚠ %s (%d%% Ambush Risk)\nFailure: Card BURNED (no build) & -%s %s!\nConquest Payout: %s" % [
				String(finfo["name"]), risk_pct, state.population.format_units(1), state.population.get_unit_noun(1), pstr
			]
			return
		var feat_txt := ""
		if not finfo.is_empty():
			feat_txt = "\n★ %s: %s" % [String(finfo["name"]), String(finfo["summary"])]
		var cap_txt := ""
		if bool(t.get("is_capital", false)) and state.current_age >= 2:
			var heritage_str := format_origin_capital_heritage(state.hex_map.origin_capital_bonuses, state.get_era_resource_profile())
			if not heritage_str.is_empty():
				cap_txt = "\n★ Origin Capital Legacy: " + heritage_str
		var fw_txt := "\n~ Canal Irrigated: Chained Fresh Water & permanent Rich Soil (3/3)!" if canal_irr else ("\n~ Fresh Water edge: +1 Food for Forager Camps; unlocks River Farmstead & Irrigation." if fresh else "")
		hex_info_lbl.text = "Empty %s terrain (Frost: %d%%). Select a Structure card to build here.%s%s%s%s" % [
			biome, int(round(float(t.get("frost", 0.0)) * 100.0)), soil_line, feat_txt, fw_txt, cap_txt
		]
		return

	var card := state.data.get_card(bid)
	var era_eff := HexMap.get_building_era_efficiency(int(card.get("age", 1)), state.current_age)
	var outdated_line := ""
	if era_eff < 1.0:
		outdated_line = "\n⚠ OUTDATED (Age %d · %d%% output in Age %d) — Evolve (-50%%) or overbuild (-25%% salvage)!" % [
			int(card.get("age", 1)), int(round(era_eff * 100.0)), state.current_age
		]
	var max_slots := state.population.get_max_slots_for_tile(t, card)
	var filled := int(t["staffed_normals"]) + int(t["staffed_specialists"])
	var slot_type := String(card.get("slot_type", "none"))
	var p_scale := state.population.cohort_scale
	var step_str := PopulationManager.format_pop(p_scale)
	var proj_i := state.get_projected_yields()
	var out_str := _format_tile_output_line(selected_hex, proj_i)
	var output_line := ("\n" + out_str) if not out_str.is_empty() else ""
	var bonus_line := ("\n★ Tile Resource: %s (%s — active while worked)" % [String(finfo["name"]), String(finfo["short_tag"])]) if (not finfo.is_empty() and not is_danger) else ""
	var syn_info := state.hex_map.get_adjacency_synergies(selected_hex, bid, state.data)
	var syn_links: Array = syn_info.get("links", [])
	var syn_line := ""
	if not syn_links.is_empty():
		var sp: Array[String] = []
		for lnk in syn_links:
			sp.append("%s (%s)" % [String(lnk["text"]), String(lnk["neighbor_name"])])
		syn_line = "\n★ Synergies: " + ", ".join(sp)
	var evo_list := state.get_building_evolutions(bid)
	var evo_line := ""
	if not evo_list.is_empty():
		var ep: Array[String] = []
		for ev in evo_list:
			var status_tag := "UNLOCKED" if bool(ev["unlocked"]) else "Age %d" % int(ev["age"])
			ep.append("%s (%s · -50%%)" % [String(ev["name"]), status_tag])
		evo_line = "\n✦ Evolves Into: " + ", ".join(ep)
	var slot_note := slot_type.capitalize() if max_slots > 0 else "Unstaffed"
	if max_slots > 0 and p_scale > 1:
		slot_note += " · ±%s/slot" % step_str
	hex_info_lbl.text = "%s (Lv %d / 3)\nStaffed: %s / %s (%s)%s%s%s%s%s%s\n%s" % [
		String(card["name"]),
		int(t["level"]),
		PopulationManager.format_pop(filled * p_scale),
		PopulationManager.format_pop(max_slots * p_scale),
		slot_note,
		output_line,
		outdated_line,
		evo_line,
		soil_line,
		bonus_line,
		syn_line,
		String(card.get("description", "")),
	]

	if max_slots > 0:
		if filled < max_slots:
			var btn_n := Button.new()
			btn_n.text = "+Normal" if p_scale == 1 else "+%s Normal" % step_str
			ThemeFactory.apply_button_style(btn_n, "emerald")
			btn_n.disabled = state.in_shop_phase or (slot_type == "specialist") or (state.population.get_idle_normals(state.hex_map) <= 0)
			btn_n.pressed.connect(func():
				var ares := state.assign_human(selected_hex, "normal", false)
				if bool(ares.get("ok", false)) and sfx != null:
					sfx.play("assign", 0.04)
			)
			hex_staff_box.add_child(btn_n)

			var btn_s := Button.new()
			btn_s.text = "+Specialist" if p_scale == 1 else "+%s Spec" % step_str
			ThemeFactory.apply_button_style(btn_s, "gold" if slot_type == "specialist" else "danger")
			btn_s.disabled = state.in_shop_phase or (state.population.get_idle_specialists(state.hex_map) <= 0)
			btn_s.pressed.connect(func():
				var res := state.assign_human(selected_hex, "specialist", false)
				if bool(res.get("ok", false)) and sfx != null:
					sfx.play("assign", 0.04)
				elif bool(res.get("needs_downgrade_confirm", false)):
					open_downgrade_modal(selected_hex, "Assigning %s trained Specialist%s to this Normal slot will PERMANENTLY DOWNGRADE them into Normal %s.\n\nProceed?" % [
						step_str, "" if p_scale == 1 else "s", state.population.get_unit_noun(1).to_lower()
					])
			)
			hex_staff_box.add_child(btn_s)
		if filled > 0:
			var btn_u := Button.new()
			btn_u.text = "-Unassign" if p_scale == 1 else "-%s" % step_str
			btn_u.disabled = state.in_shop_phase
			ThemeFactory.apply_button_style(btn_u, "stone")
			btn_u.pressed.connect(func():
				if state.unassign_human(selected_hex) and sfx != null:
					sfx.play("unassign", 0.03)
			)
			hex_staff_box.add_child(btn_u)

	var upg_list := state.get_hand_upgrades_for_tile(selected_hex)
	var upg_prof := state.get_era_resource_profile()
	for upg in upg_list:
		var u_idx := int(upg["hand_index"])
		var u_mode := String(upg["mode"])
		var u_name := String(upg["name"])
		var u_ap := int(upg["ap_cost"])
		var u_ok := bool(upg["can_play"])
		var u_cost_str := DeckManager.format_cost(upg.get("effective_cost", {}), upg_prof)
		var u_btn := Button.new()
		u_btn.name = "HexQuickUpgradeBtn_%s" % String(upg["card_id"])
		u_btn.disabled = not u_ok
		if u_mode == "evolve":
			u_btn.text = "⚡ Evolve → %s (%d AP)" % [u_name, u_ap]
			ThemeFactory.apply_button_style(u_btn, "cyan")
			u_btn.tooltip_text = "Evolve %s directly into %s from hand!\nCost: %d AP · %s (-50%% evolution discount)%s" % [
				String(card["name"]), u_name, u_ap, u_cost_str,
				"" if u_ok else ("\nBlocked: " + String(upg.get("reason", "")))
			]
		else:
			var tgt_lv := int(upg.get("target_level", int(t["level"]) + 1))
			u_btn.text = "↑ Upgrade Lv%d (%d AP)" % [tgt_lv, u_ap]
			ThemeFactory.apply_button_style(u_btn, "gold")
			u_btn.tooltip_text = "Stack %s from hand to upgrade to Lv %d/3!\nCost: %d AP · %s%s" % [
				u_name, tgt_lv, u_ap, u_cost_str,
				"" if u_ok else ("\nBlocked: " + String(upg.get("reason", "")))
			]
		var target_u_hex := selected_hex
		u_btn.pressed.connect(func():
			var pres := state.play_card(u_idx, target_u_hex)
			if bool(pres.get("ok", false)):
				if sfx != null:
					sfx.play("build", 0.04)
				if armed_card_index >= 0:
					armed_card_index = -1
					card_selected_for_preview.emit(-1)
		)
		hex_staff_box.add_child(u_btn)

	var dec_info := state.get_decommission_refund(selected_hex)
	if bool(dec_info.get("ok", false)):
		var prof_d := state.get_era_resource_profile()
		var mat_ref := int(dec_info["materials"])
		var is_poll := bool(dec_info.get("is_polluter", false))
		var armed_here := (_pending_decommission_hex == selected_hex and _decommission_confirm_timer > 0.0)
		var btn_dec := Button.new()
		btn_dec.name = "HexSalvageBtn"
		btn_dec.disabled = state.in_shop_phase or state.awaiting_reformation
		if armed_here:
			btn_dec.text = "⚠ Confirm Salvage? (+%d %s)" % [mat_ref, String(prof_d["mat_short"])]
			ThemeFactory.apply_button_style(btn_dec, "danger")
		else:
			btn_dec.text = "✕ Salvage (+%d %s)" % [mat_ref, String(prof_d["mat_short"])]
			ThemeFactory.apply_button_style(btn_dec, "ghost")
		btn_dec.tooltip_text = "Dismantle %s Lv%d for 0 AP.\nFrees all staffed workers safely back to idle pool & recovers +%d %s.%s" % [
			String(dec_info["card_name"]), int(dec_info["level"]), mat_ref, String(prof_d["mat_name"]),
			"\n★ Dismantling a carbon emitter also cools -1 CO2 Heat & grants +1 Earth Stewards!" if is_poll else ""
		]
		var target_c := selected_hex
		btn_dec.pressed.connect(func():
			if _pending_decommission_hex == target_c and _decommission_confirm_timer > 0.0:
				_pending_decommission_hex = Vector2i(-999, -999)
				_decommission_confirm_timer = 0.0
				var dres := state.decommission_tile(target_c)
				if bool(dres.get("ok", false)):
					if sfx != null:
						sfx.play("salvage", 0.04)
			else:
				_pending_decommission_hex = target_c
				_decommission_confirm_timer = 4.0
				if sfx != null:
					sfx.play("click", 0.03)
				_on_tile_event_triggered("CONFIRM SALVAGE", "Click again within 4s to dismantle %s (+%d %s · 0 AP)." % [String(dec_info["card_name"]), mat_ref, String(prof_d["mat_short"])], "warn")
				_refresh_hex_inspector()
		)
		hex_staff_box.add_child(btn_dec)


func _refresh_log() -> void:
	for ch in log_box.get_children():
		log_box.remove_child(ch)
		ch.queue_free()
	var start: int = maxi(0, state.event_log.size() - 4)
	for i in range(start, state.event_log.size()):
		var entry: Dictionary = state.event_log[i]
		var lbl := Label.new()
		lbl.text = "T%d: %s" % [int(entry["turn"]), String(entry["text"])]
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 11)
		match String(entry["severity"]):
			"gold": lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
			"danger": lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.38))
			"good": lbl.add_theme_color_override("font_color", Color(0.50, 0.96, 0.68))
			"warn": lbl.add_theme_color_override("font_color", Color(1.0, 0.76, 0.34))
			_: lbl.add_theme_color_override("font_color", Color(0.86, 0.82, 0.74))
		log_box.add_child(lbl)


func _on_tech_discovered(tech: Dictionary, eureka: bool, by_name: String) -> void:
	if toast_panel == null:
		return
	toast_panel.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.11, 0.22, 0.16, 0.96), Color(0.45, 0.96, 0.68, 1.0), 10))
	var msg := "★ DISCOVERED: %s — %s" % [String(tech["name"]).to_upper(), String(tech.get("description", ""))]
	if eureka and not by_name.is_empty():
		msg = "⚡ EUREKA (%s)! %s (+3 Food, +2 Mat, +1 AP)" % [by_name, String(tech["name"]).to_upper()]
	toast_lbl.text = msg
	toast_panel.visible = true
	_toast_timer = 5.0


func _on_tile_event_triggered(title: String, message: String, severity: String) -> void:
	if toast_panel == null:
		return
	if severity == "danger":
		var sb := ThemeFactory.accent_card(Color(0.14, 0.05, 0.06, 0.97), Color(0.96, 0.34, 0.28, 0.96), true, 8, 14, 9)
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.72)
		sb.shadow_size = 18
		toast_panel.add_theme_stylebox_override("panel", sb)
		toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.86))
		toast_lbl.text = "⚠  %s  —  %s" % [title, message]
		_toast_timer = 7.5
	elif severity == "gold":
		toast_panel.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.12, 0.10, 0.05, 0.97), Color(0.94, 0.78, 0.34, 0.92), true, 8, 14, 9))
		toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
		toast_lbl.text = "★  %s  —  %s" % [title, message]
		_toast_timer = 5.0
	else:
		toast_panel.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.06, 0.12, 0.09, 0.96), Color(0.42, 0.88, 0.60, 0.90), true, 8, 14, 9))
		toast_lbl.add_theme_color_override("font_color", Color(0.84, 0.98, 0.88))
		toast_lbl.text = "★  %s  —  %s" % [title, message]
		_toast_timer = 5.0
	toast_panel.visible = true


func _on_first_dependent_born() -> void:
	if dependent_modal == null:
		return
	dependent_modal.visible = true
	refresh()


func _on_card_clicked(hand_idx: int) -> void:
	if state.in_shop_phase:
		hint_lbl.text = "Finish the Beginning-of-Turn Shop first before playing cards!"
		return
	if hand_idx < 0 or hand_idx >= state.deck.hand.size():
		return
	var card := state.data.get_card(state.deck.hand[hand_idx])
	var ctype := String(card.get("type", ""))
	if ctype == "STRUCTURE":
		if armed_card_index == hand_idx:
			armed_card_index = -1
		else:
			armed_card_index = hand_idx
		card_selected_for_preview.emit(armed_card_index)
		_refresh_hand()
	else:
		var res := state.play_card(hand_idx)
		if not res["ok"]:
			hint_lbl.text = "Cannot play: " + String(res.get("reason", ""))


func _on_hex_clicked(coord: Vector2i) -> void:
	if menu_popover != null:
		menu_popover.visible = false
	selected_hex = coord
	if not state.in_shop_phase and armed_card_index >= 0 and armed_card_index < state.deck.hand.size():
		var idx := armed_card_index
		armed_card_index = -1
		card_selected_for_preview.emit(-1)
		var res := state.play_card(idx, coord)
		if res["ok"]:
			if sfx != null:
				sfx.play("build")
		else:
			armed_card_index = idx
			card_selected_for_preview.emit(idx)
			_refresh_hand()
			hint_lbl.text = "Cannot build there: " + String(res.get("reason", ""))
			if hint_panel != null:
				hint_panel.visible = true
	_refresh_hex_inspector()
	_apply_panel_toggles()


func _get_sorted_prune_entries() -> Array:
	var dh := state.get_deck_health_summary()
	var counts: Dictionary = dh["counts"]
	var entries: Array = []
	for cid in counts:
		var cid_s := String(cid)
		if state.is_card_protected_from_prune(cid_s):
			continue
		var c := state.data.get_card(cid_s)
		var ctype := String(c.get("type", ""))
		var cage := int(c.get("age", 1))
		var is_burden := (ctype == "BURDEN")
		var is_outdated := (ctype == "STRUCTURE" and cage <= state.current_age - 2)
		var prio := 0 if is_burden else (1 if is_outdated else 2)
		entries.append({
			"id": cid_s,
			"name": String(c.get("name", cid_s)),
			"age": cage,
			"count": int(counts[cid]),
			"is_burden": is_burden,
			"is_outdated": is_outdated,
			"prio": prio,
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["prio"]) != int(b["prio"]):
			return int(a["prio"]) < int(b["prio"])
		if int(a["age"]) != int(b["age"]):
			return int(a["age"]) < int(b["age"])
		return String(a["name"]) < String(b["name"])
	)
	return entries


func _refresh_shop_modal() -> void:
	var max_h := state.get_max_hand_size()
	var shop_proj := state.get_projected_yields()
	var shop_prof := state.get_era_resource_profile()
	var food_retired := bool(shop_prof.get("food_retired", false))
	var food_now := int(state.resources["food"])
	var food_net_turn := int(shop_proj["food"]) - int(shop_proj["food_upkeep"])
	var food_upkeep := int(shop_proj["food_upkeep"])
	var deck_health := state.get_deck_health_summary()
	var owned_counts: Dictionary = deck_health["counts"]
	var proj_ctx := state.get_projected_threat_context()
	if shop_stats_row != null:
		for ch in shop_stats_row.get_children():
			ch.queue_free()
		shop_stats_row.add_child(ThemeFactory.make_chip(
			"AGE %d · T%d" % [state.current_age, state.turn_number],
			Color(0.24, 0.18, 0.08, 0.96), Color(0.96, 0.78, 0.36, 0.92), Color(1.0, 0.92, 0.62), 12, 9, 3
		))
		var food_chip_txt := "%d (%+d/t)" % [food_now, food_net_turn] if not food_retired else "∞"
		var food_tight := (not food_retired) and (food_now + food_net_turn <= 2)
		var sf := ThemeFactory.make_icon_chip(
			"food",
			food_chip_txt,
			Color(0.26, 0.11, 0.08, 0.95) if food_tight else Color(0.08, 0.21, 0.14, 0.94),
			Color(1.0, 0.56, 0.30, 0.92) if food_tight else Color(0.38, 0.90, 0.58, 0.88),
			Color(1.0, 0.84, 0.62) if food_tight else Color(0.76, 1.0, 0.84),
			12, 16, 8, 3
		)
		sf.tooltip_text = "Food Stockpile: %d  |  Projected This Turn: +%d Harvest - %d Upkeep (%+d Net) -> %d Post-Turn Food" % [
			food_now, int(shop_proj["food"]), food_upkeep, food_net_turn, food_now + food_net_turn
		]
		shop_stats_row.add_child(sf)
		var sm := ThemeFactory.make_icon_chip("materials", "%d" % int(state.resources["materials"]), Color(0.20, 0.16, 0.10, 0.94), Color(0.86, 0.70, 0.38, 0.88), Color(0.98, 0.90, 0.68), 12, 16, 8, 3)
		sm.tooltip_text = "Materials Stockpile: %d" % int(state.resources["materials"])
		shop_stats_row.add_child(sm)
		var sd := ThemeFactory.make_icon_chip("draw_pile", "%d" % state.deck.draw_pile.size(), Color(0.18, 0.14, 0.08, 0.94), Color(0.92, 0.76, 0.34, 0.85), Color(1.0, 0.92, 0.64), 12, 16, 8, 3)
		sd.tooltip_text = "Draw Pile: %d cards (bought cards shuffle randomly in)" % state.deck.draw_pile.size()
		shop_stats_row.add_child(sd)
		var sh := ThemeFactory.make_icon_chip("hand", "%d/%d" % [state.deck.hand.size(), max_h], Color(0.10, 0.16, 0.24, 0.94), Color(0.42, 0.78, 0.96, 0.82), Color(0.80, 0.94, 1.0), 12, 16, 8, 3)
		sh.tooltip_text = "Current Hand: %d / %d max" % [state.deck.hand.size(), max_h]
		shop_stats_row.add_child(sh)
		var hpct := int(deck_health["health_pct"])
		var n_out := int(deck_health["outdated"])
		var n_bur := int(deck_health["burdens"])
		var dh_txt := "Deck: %d%% Modern" % hpct
		if n_bur > 0:
			dh_txt = "⚠ %d Burden · %d%% Modern" % [n_bur, hpct]
		elif n_out > 0:
			dh_txt = "↻ %d Outdated · %d%%" % [n_out, hpct]
		var dh_bg := Color(0.28, 0.09, 0.12, 0.94) if n_bur > 0 else (Color(0.24, 0.16, 0.07, 0.94) if hpct < 70 else Color(0.08, 0.20, 0.15, 0.94))
		var dh_bd := Color(0.96, 0.38, 0.48, 0.88) if n_bur > 0 else (Color(0.96, 0.68, 0.28, 0.88) if hpct < 70 else Color(0.38, 0.88, 0.62, 0.82))
		var dh_fg := Color(1.0, 0.80, 0.84) if n_bur > 0 else (Color(1.0, 0.88, 0.60) if hpct < 70 else Color(0.76, 1.0, 0.86))
		var dh_chip := ThemeFactory.make_chip(dh_txt, dh_bg, dh_bd, dh_fg, 11, 8, 3)
		dh_chip.name = "ShopDeckHealthChip"
		dh_chip.tooltip_text = "Deck Era Health (%d Total Cards):\n• %d Modern / Current-Era Cards\n• %d Outdated Structures (2+ Ages behind — consider Pruning or Salvaging!)\n• %d Burdens (prune below to clean draws!)" % [
			int(deck_health["total"]), int(deck_health["modern"]), n_out, n_bur
		]
		shop_stats_row.add_child(dh_chip)

	if shop_dawn_panel != null and shop_dawn_row != null:
		var ds: Dictionary = state.last_dawn_summary
		var has_dawn := not ds.is_empty()
		shop_dawn_panel.visible = has_dawn
		if has_dawn:
			for ch in shop_dawn_row.get_children():
				ch.queue_free()
			var dlbl := Label.new()
			dlbl.text = "Last Dawn (T%d):" % int(ds.get("turn", 1))
			dlbl.add_theme_font_size_override("font_size", 11)
			dlbl.add_theme_color_override("font_color", Color(0.96, 0.88, 0.64))
			shop_dawn_row.add_child(dlbl)
			var dprof := state.get_era_resource_profile()
			var fg := int(ds.get("food_gain", 0))
			var upk := int(ds.get("upkeep", 0))
			var mg := int(ds.get("mat_gain", 0))
			var ig := int(ds.get("ins_gain", 0))
			var sp := int(ds.get("spoiled", 0))
			if bool(dprof["food_retired"]):
				shop_dawn_row.add_child(ThemeFactory.make_chip("∞ Uploaded (0 Food Upkeep)", Color(0.06, 0.22, 0.28, 0.92), Color(0.40, 0.94, 1.0, 0.80), Color(0.78, 0.98, 1.0), 10, 7, 2))
			else:
				shop_dawn_row.add_child(ThemeFactory.make_chip("+%d %s (-%d Upk)" % [fg, String(dprof["food_short"]), upk], Color(0.08, 0.20, 0.13, 0.92), Color(0.36, 0.84, 0.54, 0.78), Color(0.76, 1.0, 0.84), 10, 7, 2))
			if mg > 0:
				shop_dawn_row.add_child(ThemeFactory.make_chip("+%d %s" % [mg, String(dprof["mat_short"])], Color(0.20, 0.16, 0.10, 0.92), Color(0.84, 0.68, 0.38, 0.78), Color(0.98, 0.90, 0.68), 10, 7, 2))
			if ig > 0:
				shop_dawn_row.add_child(ThemeFactory.make_chip("+%d %s" % [ig, String(dprof["ins_name"])], Color(0.08, 0.16, 0.26, 0.92), Color(0.36, 0.80, 1.0, 0.78), Color(0.72, 0.95, 1.0), 10, 7, 2))
			if sp > 0:
				shop_dawn_row.add_child(ThemeFactory.make_chip("-%d Spoiled" % sp, Color(0.28, 0.15, 0.08, 0.94), Color(1.0, 0.62, 0.26, 0.88), Color(1.0, 0.84, 0.54), 10, 7, 2))
			if bool(ds.get("starved", false)):
				shop_dawn_row.add_child(ThemeFactory.make_chip("⚠ STARVATION!", Color(0.32, 0.09, 0.10, 0.96), Color(1.0, 0.34, 0.28, 0.95), Color(1.0, 0.76, 0.72), 10, 7, 2))
			var ds_scale := maxi(1, int(ds.get("cohort_scale", state.population.cohort_scale)))
			if int(ds.get("born_normal", 0)) > 0:
				var b_str := PopulationManager.format_pop(int(ds["born_normal"]) * ds_scale)
				var b_noun := "Human" if ds_scale == 1 else "Pop"
				shop_dawn_row.add_child(ThemeFactory.make_chip("+%s %s" % [b_str, b_noun], Color(0.09, 0.24, 0.16, 0.94), Color(0.42, 0.94, 0.64, 0.85), Color(0.78, 1.0, 0.86), 10, 7, 2))
			if not String(ds.get("born_genius", "")).is_empty():
				shop_dawn_row.add_child(ThemeFactory.make_chip("★ Genius: %s" % String(ds["born_genius"]), Color(0.26, 0.16, 0.34, 0.95), Color(0.86, 0.58, 1.0, 0.92), Color(0.98, 0.88, 1.0), 10, 7, 2))
			if int(ds.get("died_mortality", 0)) > 0:
				var d_str := PopulationManager.format_pop(int(ds["died_mortality"]) * ds_scale)
				shop_dawn_row.add_child(ThemeFactory.make_chip("-%s Pop (Mort)" % d_str, Color(0.30, 0.09, 0.10, 0.94), Color(0.98, 0.36, 0.32, 0.90), Color(1.0, 0.76, 0.72), 10, 7, 2))
			if not String(ds.get("season_name", "")).is_empty():
				shop_dawn_row.add_child(ThemeFactory.make_chip("→ %s" % String(ds["season_name"]), Color(0.10, 0.18, 0.24, 0.92), Color(0.46, 0.82, 1.0, 0.80), Color(0.76, 0.94, 1.0), 10, 7, 2))
			for hl in ds.get("highlights", []):
				shop_dawn_row.add_child(ThemeFactory.make_chip(String(hl), Color(0.24, 0.14, 0.08, 0.94), Color(0.96, 0.68, 0.30, 0.85), Color(1.0, 0.88, 0.60), 10, 7, 2))

	if shop_incidents_panel != null and shop_incidents_box != null:
		var incs: Array = state.last_dawn_summary.get("incidents", [])
		shop_incidents_panel.visible = not incs.is_empty()
		if not incs.is_empty():
			for ch in shop_incidents_box.get_children():
				shop_incidents_box.remove_child(ch)
				ch.queue_free()
			var ihdr := Label.new()
			ihdr.text = "⚠  LOSSES & DESTRUCTION LAST DAWN (TURN %d)" % int(state.last_dawn_summary.get("turn", maxi(1, state.turn_number - 1)))
			ThemeFactory.apply_bold_font(ihdr, 11, Color(1.0, 0.56, 0.52))
			shop_incidents_box.add_child(ihdr)
			for inc in incs:
				var kind := String(inc.get("kind", "death"))
				var tag := "DESTROYED" if kind == "destruction" else "CASUALTY"
				var irow := HBoxContainer.new()
				irow.add_theme_constant_override("separation", 8)
				shop_incidents_box.add_child(irow)
				var ilbl := Label.new()
				ilbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ilbl.text = "• [%s]  %s" % [tag, String(inc.get("detail", ""))]
				ilbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				ilbl.add_theme_font_size_override("font_size", 12)
				ilbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.84) if kind == "destruction" else Color(0.98, 0.80, 0.78))
				irow.add_child(ilbl)
				if inc.has("coord"):
					var target_c: Vector2i = inc["coord"]
					var loc_btn := Button.new()
					loc_btn.text = "⊕ Locate"
					loc_btn.tooltip_text = "Hide Shop & pan 3D camera directly to (%d, %d)!" % [target_c.x, target_c.y]
					loc_btn.custom_minimum_size = Vector2(78, 22)
					loc_btn.add_theme_font_size_override("font_size", 10)
					ThemeFactory.apply_button_style(loc_btn, "danger")
					loc_btn.pressed.connect(func():
						shop_peeking = true
						selected_hex = target_c
						if diorama != null:
							diorama.focus_on_hex(target_c)
						refresh()
					)
					irow.add_child(loc_btn)

	if shop_odds_row != null:
		for ch in shop_odds_row.get_children():
			ch.queue_free()
		var olbl := Label.new()
		olbl.text = "Age %d Drop Odds:" % state.current_age
		olbl.add_theme_font_size_override("font_size", 11)
		olbl.add_theme_color_override("font_color", Color(0.80, 0.76, 0.68))
		shop_odds_row.add_child(olbl)
		var odds: Dictionary = state.deck.get_shop_rarity_odds(state.current_age)
		for tier: String in ["common", "uncommon", "rare", "relic"]:
			var pct := int(round(float(odds.get(tier, 0.0)) * 100.0))
			var rm: Dictionary = DeckManager.get_rarity_meta(tier)
			var locked := pct <= 0
			var txt := "%s %s %d%%%s" % [
				String(rm["gem"]),
				String(rm["label"]).capitalize(),
				pct,
				" (Age 2+)" if (locked and tier == "relic") else "",
			]
			shop_odds_row.add_child(ThemeFactory.make_chip(
				txt,
				Color(0.11, 0.11, 0.13, 0.84) if locked else (rm["bg"] as Color),
				Color(0.30, 0.32, 0.36, 0.60) if locked else (rm["border"] as Color),
				Color(0.52, 0.54, 0.58) if locked else (rm["color"] as Color),
				11, 8, 2
			))

	for ch in shop_grid.get_children():
		ch.queue_free()
	var mods := state.genome.get_modifiers()
	var can_freeze := int(mods["shop_freeze"]) > 0
	var shop_util := state.get_shop_utility_currency()
	var shop_util_key := String(shop_util["key"])
	var shop_util_lbl := String(shop_util["label"])
	shop_reroll_btn.text = "Reroll Shop [R] (%d %s)" % [state.deck.reroll_cost, shop_util_lbl]
	shop_reroll_btn.disabled = int(state.resources.get(shop_util_key, 0)) < state.deck.reroll_cost

	var built_counts: Dictionary = {}
	for hc in state.hex_map.tiles:
		var hbid := String(state.hex_map.tiles[hc].get("building_id", ""))
		if not hbid.is_empty():
			built_counts[hbid] = int(built_counts.get(hbid, 0)) + 1

	# Pre-check if ANY offer triggers an upkeep risk so all 4 Buy buttons stay razor-aligned!
	var any_upkeep_risk := false
	for pre_o in state.deck.shop_offers:
		var pre_cost: Dictionary = pre_o["cost"]
		var pre_fc := int(pre_cost.get("food", 0))
		if (not bool(pre_o["sold"])) and (not food_retired) and pre_fc > 0 and state.can_afford(pre_cost) and (food_now - pre_fc + food_net_turn <= 0):
			any_upkeep_risk = true
			break

	for i in range(state.deck.shop_offers.size()):
		var offer: Dictionary = state.deck.shop_offers[i]
		var card := state.data.get_card(String(offer["card_id"]))
		var cost_dict: Dictionary = offer["cost"]
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 5)
		shop_grid.add_child(box)

		# Uniform 22px spotlight row keeps all 4 Shop cards aligned while highlighting Threat Counters, Relics, Live Map Evolves & Synergies!
		var tag_slot := CenterContainer.new()
		tag_slot.custom_minimum_size = Vector2(206, 22)
		box.add_child(tag_slot)
		var cid_s := String(offer["card_id"])
		var r_key := String(card.get("rarity", "common")).to_lower()
		var counter_tags := state.get_card_threat_counter_tags(card, proj_ctx)
		var map_syn := state.get_card_map_synergy_info(card, built_counts)
		var ev_built := int(map_syn.get("evolves_built_count", 0))
		var ev_name := String(map_syn.get("evolves_from_name", ""))
		var live_syns: Array = map_syn.get("synergies", [])
		var unlocked_by := ""
		for t_it in state.data.techs:
			if state.tech_tree.is_discovered(String(t_it["id"])) and cid_s in t_it.get("unlocks_cards", []):
				unlocked_by = String(t_it["name"])
				break
		if not counter_tags.is_empty():
			var short_ct := String(counter_tags[0])
			if short_ct.length() > 17:
				short_ct = short_ct.left(16) + "…"
			var ct_chip := ThemeFactory.make_chip(
				"★ COUNTERS: %s" % short_ct,
				Color(0.32, 0.10, 0.08, 0.97), Color(1.0, 0.46, 0.30, 0.96), Color(1.0, 0.90, 0.72), 9, 8, 2
			)
			var ct_tip := "TACTICAL COUNTER!\nDirectly answers currently AT-RISK Horizon Threat%s:\n• %s" % [
				"" if counter_tags.size() == 1 else "s", "\n• ".join(counter_tags)
			]
			if ev_built > 0:
				ct_tip += "\n\n✦ Also EVOLVES your %s (×%d on map) at -50%% build cost!" % [ev_name, ev_built]
			elif not live_syns.is_empty():
				var s0: Dictionary = live_syns[0]
				ct_tip += "\n\n⚡ Also SYNERGIZES with your %s (%s)!" % [String(s0["partner_name"]), String(s0["text"])]
			ct_chip.tooltip_text = ct_tip
			tag_slot.add_child(ct_chip)
		elif r_key == "relic" or String(card.get("type", "")) == "RELIC":
			tag_slot.add_child(ThemeFactory.make_chip("★ RELIC FIND", Color(0.28, 0.20, 0.05, 0.96), Color(1.0, 0.86, 0.32, 0.95), Color(1.0, 0.95, 0.62), 9, 8, 2))
		elif ev_built > 0:
			var short_ev := ev_name
			if short_ev.length() > 14:
				short_ev = short_ev.left(13) + "…"
			var ev_chip := ThemeFactory.make_chip(
				"✦ EVOLVES: %s (-50%%)" % short_ev,
				Color(0.06, 0.22, 0.24, 0.96), Color(0.38, 0.94, 0.92, 0.94), Color(0.80, 1.0, 0.98), 9, 8, 2
			)
			ev_chip.tooltip_text = "DIRECT EVOLUTION UPGRADE!\nPlace directly atop your existing %s (×%d on map) for a -50%% build cost refund and +1 card draw (Evolutionary Leap)!" % [ev_name, ev_built]
			tag_slot.add_child(ev_chip)
		elif not live_syns.is_empty():
			var s_first: Dictionary = live_syns[0]
			var short_sp := String(s_first["partner_name"])
			if short_sp.length() > 16:
				short_sp = short_sp.left(15) + "…"
			var syn_chip := ThemeFactory.make_chip(
				"⚡ SYNERGY: %s" % short_sp,
				Color(0.07, 0.22, 0.14, 0.96), Color(0.40, 0.94, 0.62, 0.92), Color(0.78, 1.0, 0.86), 9, 8, 2
			)
			var st_lines: Array[String] = ["LIVE MAP ADJACENCY SYNERGY!"]
			for sx in live_syns:
				st_lines.append("• Adjacent to your %s (×%d on map) → %s" % [String(sx["partner_name"]), int(sx["built_count"]), String(sx["text"])])
			syn_chip.tooltip_text = "\n".join(st_lines)
			tag_slot.add_child(syn_chip)
		elif r_key == "rare":
			tag_slot.add_child(ThemeFactory.make_chip("◆ RARE DISCOVERY", Color(0.22, 0.11, 0.30, 0.96), Color(0.84, 0.52, 1.0, 0.94), Color(0.95, 0.82, 1.0), 9, 8, 2))
		elif not unlocked_by.is_empty():
			tag_slot.add_child(ThemeFactory.make_chip("✦ TECH: %s" % unlocked_by, Color(0.07, 0.18, 0.26, 0.95), Color(0.38, 0.82, 1.0, 0.85), Color(0.76, 0.96, 1.0), 9, 8, 2))

		var cw := CardWidget.new()
		cw.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cw.setup(-1, card, bool(offer["frozen"]), not bool(offer["sold"]), 99, {}, state.data, state.population.cohort_scale, state.current_age)
		cw.card_inspect_requested.connect(_open_card_inspector)
		cw.card_clicked.connect(func(_idx: int): _open_card_inspector(card, -1))
		box.add_child(cw)

		# Compact Deck Ownership indicator aligned cleanly across all 4 slots so players avoid deck bloat!
		var owned_n := int(owned_counts.get(cid_s, 0))
		var own_row := CenterContainer.new()
		box.add_child(own_row)
		var own_txt := "✦ New to Deck (×0)" if owned_n == 0 else ("In Deck: ×%d" % owned_n)
		var own_bg := Color(0.07, 0.18, 0.20, 0.90) if owned_n == 0 else (Color(0.22, 0.15, 0.08, 0.90) if owned_n >= 2 else Color(0.11, 0.12, 0.15, 0.88))
		var own_bd := Color(0.34, 0.84, 0.82, 0.65) if owned_n == 0 else (Color(0.92, 0.68, 0.32, 0.72) if owned_n >= 2 else Color(0.44, 0.48, 0.56, 0.55))
		var own_fg := Color(0.72, 0.98, 0.94) if owned_n == 0 else (Color(1.0, 0.88, 0.60) if owned_n >= 2 else Color(0.84, 0.86, 0.90))
		var own_chip := ThemeFactory.make_chip(own_txt, own_bg, own_bd, own_fg, 9, 8, 1)
		own_chip.tooltip_text = "You currently have %d cop%s of %s across your Draw, Hand, and Discard piles." % [owned_n, "y" if owned_n == 1 else "ies", String(card.get("name", cid_s))]
		own_row.add_child(own_chip)

		var fcost := int(cost_dict.get("food", 0))
		var post_buy_food := food_now - fcost + food_net_turn
		var upkeep_risk := (not bool(offer["sold"])) and (not food_retired) and fcost > 0 and state.can_afford(cost_dict) and (post_buy_food <= 0)
		if any_upkeep_risk:
			var warn_slot := CenterContainer.new()
			warn_slot.custom_minimum_size = Vector2(206, 20)
			box.add_child(warn_slot)
			if upkeep_risk:
				var warn_chip := ThemeFactory.make_chip(
					"⚠ UPKEEP RISK (Post-Turn: %d Food)" % post_buy_food,
					Color(0.32, 0.11, 0.08, 0.95), Color(1.0, 0.48, 0.28, 0.94), Color(1.0, 0.82, 0.62), 9, 6, 2
				)
				warn_chip.tooltip_text = "STARVATION WARNING: Buying this for %d Food leaves %d Food now and %d Food after this turn's +%d Harvest / -%d Upkeep! Keep enough Food to avoid Starvation Cascade." % [
					fcost, food_now - fcost, post_buy_food, int(shop_proj["food"]), food_upkeep
				]
				warn_slot.add_child(warn_chip)

		var buy := Button.new()
		buy.focus_mode = Control.FOCUS_NONE
		buy.custom_minimum_size = Vector2(206, 34)
		buy.add_theme_font_size_override("font_size", 12)
		var cost_label := DeckManager.format_cost(cost_dict, state.get_era_resource_profile())
		buy.text = "✓ SOLD" if bool(offer["sold"]) else ("[%d] ⚠ Buy · %s" % [i + 1, cost_label] if upkeep_risk else "[%d] Buy · %s" % [i + 1, cost_label])
		buy.disabled = bool(offer["sold"]) or not state.can_afford(cost_dict)
		ThemeFactory.apply_button_style(buy, "danger" if upkeep_risk else "gold")
		if upkeep_risk:
			buy.tooltip_text = "Warning: Drops projected post-upkeep Food to %d! (Hotkey: %d)" % [post_buy_food, i + 1]
		else:
			buy.tooltip_text = "Draft into your Draw pile (Hotkey: %d)" % (i + 1)
		var buy_idx := i
		buy.pressed.connect(func(): try_shop_hotkey_buy(buy_idx))
		box.add_child(buy)

		if can_freeze:
			if not bool(offer["sold"]):
				var frz := Button.new()
				frz.focus_mode = Control.FOCUS_NONE
				frz.custom_minimum_size = Vector2(206, 28)
				frz.add_theme_font_size_override("font_size", 11)
				frz.text = "◆ Unfreeze Slot" if bool(offer["frozen"]) else "◇ Freeze for Next Turn"
				ThemeFactory.apply_button_style(frz, "cyan" if bool(offer["frozen"]) else "stone")
				var frz_idx := i
				frz.pressed.connect(func():
					if state.freeze_shop_slot(frz_idx) and sfx != null:
						sfx.play("click", 0.04)
					_refresh_shop_modal()
				)
				box.add_child(frz)
			else:
				var frz_sp := Control.new()
				frz_sp.custom_minimum_size = Vector2(206, 28)
				box.add_child(frz_sp)

	for ch in shop_prune_box.get_children():
		shop_prune_box.remove_child(ch)
		ch.queue_free()
	var prune_cost := state.deck.get_prune_cost(float(mods["prune_discount"]))
	if shop_prune_cost_lbl != null:
		shop_prune_cost_lbl.text = "Cost: %d %s" % [prune_cost, shop_util_lbl]
	for ent in _get_sorted_prune_entries():
		var cid := String(ent["id"])
		var cnt := int(ent["count"])
		var is_b := bool(ent["is_burden"])
		var is_o := bool(ent["is_outdated"])
		var is_prot := state.is_card_protected_from_prune(cid)
		var cnt_tag := " ×%d" % cnt if cnt > 1 else ""
		var prefix := "🔒 " if is_prot else ("⚠ " if is_b else ("↻ [A%d] " % int(ent["age"]) if is_o else "✕ "))
		var pb := Button.new()
		pb.focus_mode = Control.FOCUS_NONE
		pb.text = "%s%s%s (%d %s)" % [prefix, String(ent["name"]), cnt_tag, prune_cost, shop_util_lbl]
		pb.custom_minimum_size = Vector2(0, 32)
		pb.add_theme_font_size_override("font_size", 11)
		pb.disabled = is_prot or int(state.resources.get(shop_util_key, 0)) < prune_cost
		if is_prot:
			pb.tooltip_text = "PROTECTED WIN CONDITION: %s is your sole copy of an unbuilt Age 12 Transcendence Megaproject!" % String(ent["name"])
		else:
			pb.tooltip_text = "Permanently remove 1 copy of %s from your deck (%d owned)%s." % [
				String(ent["name"]), cnt,
				" — BURDEN CARD (recommended to prune!)" if is_b else (" — OUTDATED Age %d Structure (recommended to prune!)" % int(ent["age"]) if is_o else "")
			]
		ThemeFactory.apply_button_style(pb, "danger" if is_b else ("gold" if is_o else "stone"))
		pb.pressed.connect(func():
			if sfx != null:
				sfx.play("purge", 0.04)
			state.prune_deck_card(cid, false)
			_refresh_shop_modal()
		)
		shop_prune_box.add_child(pb)


func try_shop_hotkey_buy(slot_idx: int) -> bool:
	if state == null or not state.in_shop_phase or not state.run_active:
		return false
	if slot_idx < 0 or slot_idx >= state.deck.shop_offers.size():
		return false
	var res := state.buy_shop_card(slot_idx)
	if bool(res.get("ok", false)):
		if sfx != null:
			sfx.play("buy", 0.03)
		_refresh_shop_modal()
		return true
	return false


func try_shop_hotkey_reroll() -> bool:
	if state == null or not state.in_shop_phase or not state.run_active:
		return false
	var res := state.reroll_shop()
	if bool(res.get("ok", false)):
		if sfx != null:
			sfx.play("card", 0.03)
		_refresh_shop_modal()
		return true
	return false


func finish_shop_from_hud() -> void:
	if state == null or not state.in_shop_phase or not state.run_active:
		return
	shop_peeking = false
	if sfx != null:
		sfx.play("turn_dawn", 0.02)
	state.finish_shop_phase()


func try_dilemma_hotkey(choice_idx: int) -> bool:
	if state == null or state.active_dilemma.is_empty():
		return false
	var choices: Array = state.active_dilemma.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return false
	var res := state.resolve_dilemma(choice_idx)
	if bool(res.get("ok", false)):
		if sfx != null:
			sfx.play("buy", 0.02)
		return true
	return false


func try_reformation_hotkey_modernize() -> bool:
	if state == null or not state.awaiting_reformation or state.reformation_modernized:
		return false
	var res := state.modernize_deck_in_reformation()
	if bool(res.get("ok", false)):
		if sfx != null:
			sfx.play("discover", 0.03)
		_refresh_reformation_modal()
		return true
	return false


func try_reformation_hotkey_relic(idx: int) -> bool:
	if state == null or not state.awaiting_reformation:
		return false
	if idx < 0 or idx >= state.deck.reformation_choices.size():
		return false
	var rid := String(state.deck.reformation_choices[idx])
	if sfx != null:
		sfx.play("era", 0.02)
	state.complete_reformation(rid)
	return true


func _pick_default_tech_id_for_age(age_id: int) -> String:
	if state == null:
		return ""
	var first_in_age := ""
	for t in state.data.techs:
		if int(t.get("age", 1)) == age_id:
			var tid := String(t.get("id", ""))
			if first_in_age.is_empty():
				first_in_age = tid
			if not state.tech_tree.is_discovered(tid):
				return tid
	if not first_in_age.is_empty():
		return first_in_age
	if not state.data.techs.is_empty():
		return String(state.data.techs[0].get("id", ""))
	return ""


func _wire_clickable_pill(ctrl: Control, callback: Callable) -> void:
	if ctrl == null:
		return
	ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	ctrl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ctrl.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				callback.call()
				if get_viewport() != null:
					get_viewport().set_input_as_handled()
	)


func open_tech_modal_for_genius() -> String:
	if tech_modal == null or state == null:
		return ""
	if not state.run_active or state.in_shop_phase:
		return ""
	var best_tid := ""
	var best_score := -1
	for t in state.data.techs:
		var tid := String(t.get("id", ""))
		if state.tech_tree.is_discovered(tid):
			continue
		var ready_now := bool(state.tech_tree.can_spend_genius_on_wall(tid, state.current_age).get("ok", false))
		var upcoming_wall := (not ready_now) and int(t.get("age", 1)) == state.current_age and bool(t.get("requires_genius", false)) and state.tech_tree.get_genius_wall(tid, state.current_age) > 0 and not state.tech_tree.is_inspired(tid, state.current_age)
		if not ready_now and not upcoming_wall:
			continue
		var score := (100 if ready_now else 0) + (10 if int(t.get("age", 1)) == state.current_age else 4)
		if bool(t.get("keystone", false)):
			score += 5
		var t_disc := String(t.get("discipline", ""))
		for g in state.population.geniuses:
			if String(g.get("discipline", "")) == t_disc:
				score += 20
				break
		if score > best_score:
			best_score = score
			best_tid = tid
	if best_tid.is_empty():
		_open_tech_modal(false)
		return _inspected_tech_id
	if menu_popover != null:
		menu_popover.visible = false
	if sfx != null:
		sfx.play("click", 0.04)
	_inspected_tech_id = best_tid
	tech_modal.visible = true
	_refresh_tech_modal()
	var ts := tech_modal.get_node_or_null("Body/TechScroll") as ScrollContainer
	if ts != null and tech_canvas != null:
		ts.set_deferred("scroll_horizontal", tech_canvas.get_scroll_x_for_tech_id(best_tid))
	return best_tid


func _open_tech_modal(toggle: bool = false) -> void:
	if tech_modal == null:
		return
	if menu_popover != null:
		menu_popover.visible = false
	if toggle and tech_modal.visible:
		if sfx != null:
			sfx.play("click", -0.05)
		tech_modal.visible = false
		return
	if sfx != null:
		sfx.play("click", 0.03)
	tech_modal.visible = true
	if state != null:
		var cur_insp := state.data.get_tech(_inspected_tech_id)
		var needs_focus := cur_insp.is_empty()
		if not needs_focus:
			var insp_age := int(cur_insp.get("age", 1))
			if insp_age != state.current_age or state.tech_tree.is_discovered(_inspected_tech_id):
				needs_focus = true
		if needs_focus:
			if not state.tech_tree.active_tech_id.is_empty() and not state.data.get_tech(state.tech_tree.active_tech_id).is_empty():
				_inspected_tech_id = state.tech_tree.active_tech_id
			else:
				_inspected_tech_id = _pick_default_tech_id_for_age(state.current_age)
	_refresh_tech_modal()
	var ts := tech_modal.get_node_or_null("Body/TechScroll") as ScrollContainer
	if ts != null and state != null and tech_canvas != null:
		ts.set_deferred("scroll_horizontal", tech_canvas.get_scroll_x_for_age_id(state.current_age))


func _refresh_tech_modal() -> void:
	if _inspected_tech_id.is_empty() or state.data.get_tech(_inspected_tech_id).is_empty():
		_inspected_tech_id = state.tech_tree.active_tech_id
	if (_inspected_tech_id.is_empty() or state.data.get_tech(_inspected_tech_id).is_empty()) and state != null:
		_inspected_tech_id = _pick_default_tech_id_for_age(state.current_age)

	for ch in genius_strip.get_children():
		genius_strip.remove_child(ch)
		ch.queue_free()

	var insp_t := state.data.get_tech(_inspected_tech_id)
	var insp_disc := String(insp_t.get("discipline", ""))
	var wall_chk := state.tech_tree.can_spend_genius_on_wall(_inspected_tech_id, state.current_age)
	var can_spend_here := bool(wall_chk["ok"])

	var g_info := state.get_genius_emergence_info()
	var g_spark_txt := "Genius Cap Full (3/3)" if bool(g_info["at_cap"]) else "Next Genius: %d%% (+%d%%/t · ~%dt)" % [int(g_info["pct"]), int(g_info["rate_pct"]), int(g_info["turns_est"])]
	var g_pill := PanelContainer.new()
	g_pill.add_theme_stylebox_override("panel", ThemeFactory.pill_box(Color(0.14, 0.10, 0.22, 0.92), Color(0.84, 0.62, 1.0, 0.72), 6, 8, 2))
	g_pill.tooltip_text = "Scholarly & Generational Genius Emergence!\nCharges every turn even at Housing Cap — accelerated by Specialists, Libraries, Academies, Universities, Data Centers, and Golden Ages."
	var g_pl := Label.new()
	g_pl.text = "✦ %s" % g_spark_txt
	g_pl.add_theme_font_size_override("font_size", 11)
	g_pl.add_theme_color_override("font_color", Color(0.95, 0.84, 1.0))
	g_pill.add_child(g_pl)
	genius_strip.add_child(g_pill)

	if state.population.geniuses.is_empty():
		var nl := Label.new()
		nl.text = "Living Geniuses: 0 — Radiate passive empire Auras while alive, or spend on ★ Breakthrough Walls until Inspiration hits!"
		nl.add_theme_font_size_override("font_size", 11)
		nl.add_theme_color_override("font_color", Color(0.86, 0.78, 0.94))
		genius_strip.add_child(nl)
	else:
		var lbl := Label.new()
		lbl.text = ("Spend Genius on %s Wall (sacrifices Living Aura):" % String(insp_t.get("name", ""))) if can_spend_here else "Living Geniuses (radiating passive Auras — select a ★ Breakthrough tech to spend):"
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.48) if can_spend_here else Color(0.90, 0.84, 0.74))
		genius_strip.add_child(lbl)

		var doc_mods := state.soul.get_doctrine_modifiers()
		var eur_ticks := 2 + int(doc_mods["eureka_extra_tick"])
		for g in state.population.geniuses:
			var gid := String(g["id"])
			var gname := String(g["name"])
			var gdisc := String(g["discipline"])
			var is_match := can_spend_here and (not insp_disc.is_empty()) and (gdisc == insp_disc)
			var aura_txt := PopulationManager.get_genius_aura_text(gdisc)
			var quote_txt := CivilizationSoul.get_genius_quote(gname, gdisc)
			var gb := Button.new()
			if can_spend_here:
				gb.text = "Spend ★ %s [%s] (%s)" % [
					gname,
					gdisc,
					("⚡+%d Wall EUREKA!" % eur_ticks) if is_match else "+1 Wall",
				]
			else:
				gb.text = "★ %s [%s]" % [gname, gdisc]
			gb.tooltip_text = "%s (%s)\n%s\n\n%s\n\n%s" % [
				gname, gdisc, quote_txt, aura_txt,
				"Spending this Genius sacrifices their active Living Aura to strike %s's Breakthrough Wall!" % String(insp_t.get("name", "")) if can_spend_here else "Currently radiating their passive Aura across your civilization."
			]
			gb.disabled = not can_spend_here
			ThemeFactory.apply_button_style(gb, "gold" if is_match else ("emerald" if can_spend_here else "stone"))
			gb.pressed.connect(func():
				if sfx != null:
					sfx.play("breakthrough", 0.03)
				state.spend_genius_on_tech(gid, _inspected_tech_id)
				_refresh_tech_modal()
			)
			genius_strip.add_child(gb)

	var q_txt := tech_search_input.text.strip_edges() if tech_search_input != null else ""
	tech_canvas.rebuild(state, _inspected_tech_id, q_txt)
	if tech_search_count_lbl != null:
		if q_txt.is_empty():
			tech_search_count_lbl.visible = false
		else:
			tech_search_count_lbl.visible = true
			var mcnt := tech_canvas.matched_tech_ids.size()
			tech_search_count_lbl.text = "%d match%s (Enter = next)" % [mcnt, "" if mcnt == 1 else "es"]
			tech_search_count_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44) if mcnt > 0 else Color(1.0, 0.52, 0.48))
	if tech_search_clear_btn != null:
		tech_search_clear_btn.visible = not q_txt.is_empty()
	if tech_age_bar != null:
		for ch in tech_age_bar.get_children():
			tech_age_bar.remove_child(ch)
			ch.queue_free()
		var short_names := {
			1: "A1 Dawn", 2: "A2 Farm", 3: "A3 Bronze", 4: "A4 Classic",
			5: "A5 Medvl", 6: "A6 Renais", 7: "A7 Indust", 8: "A8 Atomic",
			9: "A9 Global", 10: "A10 AI", 11: "A11 Space", 12: "A12 Post",
		}
		var insp_age := int(insp_t.get("age", 0))
		for age_dict in state.data.ages:
			var aid := int(age_dict["id"])
			var is_cur := state.current_age == aid
			var is_insp := insp_age == aid
			var unlocked := state.current_age >= aid
			var ab := Button.new()
			ab.text = String(short_names.get(aid, "A%d" % aid))
			ab.tooltip_text = "Jump to Age %d: %s (%s)" % [aid, String(age_dict["name"]), String(age_dict.get("subtitle", ""))]
			ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ab.custom_minimum_size = Vector2(0, 24)
			ab.add_theme_font_size_override("font_size", 10)
			ThemeFactory.apply_button_style(ab, "gold" if is_cur else ("cyan" if is_insp else ("emerald" if unlocked else "stone")))
			ab.pressed.connect(func():
				if sfx != null:
					sfx.play("click", 0.04)
				var def_tid := _pick_default_tech_id_for_age(aid)
				if not def_tid.is_empty():
					_inspected_tech_id = def_tid
					_refresh_tech_modal()
				var ts := tech_modal.get_node_or_null("Body/TechScroll") as ScrollContainer
				if ts != null and tech_canvas != null:
					ts.set_deferred("scroll_horizontal", tech_canvas.get_scroll_x_for_age_id(aid))
			)
			tech_age_bar.add_child(ab)
	_refresh_tech_detail_footer()


func _pick_best_genius_for_tech(tech_id: String) -> Dictionary:
	if state.population.geniuses.is_empty():
		return {}
	var t := state.data.get_tech(tech_id)
	var disc := String(t.get("discipline", ""))
	for g in state.population.geniuses:
		if String(g.get("discipline", "")) == disc:
			return g
	return state.population.geniuses[0]


func _refresh_tech_detail_footer() -> void:
	var t := state.data.get_tech(_inspected_tech_id)
	if t.is_empty():
		tech_detail_lbl.text = "Click any node on the Tech Tree to inspect or set as Active Research. Spend Living Geniuses on ★ Breakthrough Walls until Inspiration hits!"
		tech_action_btn.visible = false
		return

	var tid := String(t["id"])
	var done := state.tech_tree.is_discovered(tid)
	var status := state.tech_tree.can_research_status(tid, state.current_age)
	var avail := bool(status["ok"])
	var needs_genius := bool(status["needs_genius"])
	var req_genius := bool(t.get("requires_genius", false))
	var wall_total := state.tech_tree.get_genius_wall(tid, state.current_age)
	var wall_prog := state.tech_tree.get_wall_progress(tid)
	var inspired := state.tech_tree.is_inspired(tid, state.current_age)
	var is_active := state.tech_tree.active_tech_id == tid
	var cost := int(t.get("insight_cost", 10))
	var prog := int(floor(float(state.tech_tree.progress.get(tid, 0.0))))

	var prereq_names: Array[String] = []
	for p in t.get("prereqs", []):
		prereq_names.append(String(state.data.get_tech(String(p)).get("name", p)))
	var pre_txt := "None" if prereq_names.is_empty() else ", ".join(prereq_names)

	var genius_note := ""
	if req_genius and not done:
		if wall_total <= 0:
			genius_note = "\n✦ HISTORICAL DIFFUSION — Past-era breakthrough now common knowledge; open for normal Insight research!"
		else:
			var pips := ""
			for pi in range(wall_total):
				pips += "■" if pi < wall_prog else "□"
			var contribs: Array = state.tech_tree.wall_contributors.get(tid, [])
			var c_parts: Array[String] = []
			for cname in contribs:
				c_parts.append(String(cname))
			var contrib_txt := (" · Chipped by: " + ", ".join(c_parts)) if not c_parts.is_empty() else ""
			if needs_genius:
				genius_note = "\n[BREAKTHROUGH WALL %s %d/%d]%s — Spend Geniuses (+1 Wall, or ⚡+2 EUREKA on %s match) until Inspiration hits!" % [
					pips, wall_prog, wall_total, contrib_txt, String(t["discipline"])
				]
			elif inspired:
				genius_note = "\n★ INSPIRATION HIT! (%s %d/%d)%s — Breakthrough Wall shattered; open for normal Insight research!" % [
					pips, wall_prog, wall_total, contrib_txt
				]
			else:
				genius_note = "\n★ Breakthrough Wall (%s %d/%d) — Unlock prerequisites first, then spend Geniuses to hit Inspiration." % [pips, wall_prog, wall_total]

	if tech_unlocks_row != null:
		for ch in tech_unlocks_row.get_children():
			ch.queue_free()
		var ucards: Array = t.get("unlocks_cards", [])
		tech_unlocks_row.visible = not ucards.is_empty()
		if not ucards.is_empty():
			var ulbl := Label.new()
			ulbl.text = "Unlocks Cards (click to inspect):"
			ulbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			ulbl.add_theme_font_size_override("font_size", 11)
			ulbl.add_theme_color_override("font_color", Color(0.72, 0.88, 0.98))
			tech_unlocks_row.add_child(ulbl)
			for cid_u in ucards:
				var uc := state.data.get_card(String(cid_u))
				if uc.is_empty():
					continue
				var r_u := String(uc.get("rarity", "common")).to_lower()
				var ubtn := Button.new()
				ubtn.text = "%s %s ⊕" % ["◆" if r_u == "rare" else "✦", String(uc["name"])]
				ubtn.tooltip_text = "Click to open full Card Inspector for %s" % String(uc["name"])
				ubtn.custom_minimum_size = Vector2(0, 26)
				ubtn.add_theme_font_size_override("font_size", 11)
				ThemeFactory.apply_button_style(ubtn, "gold" if r_u == "rare" else "cyan")
				var uc_copy := uc
				ubtn.pressed.connect(func(): _open_card_inspector(uc_copy, -1))
				tech_unlocks_row.add_child(ubtn)

	tech_detail_lbl.text = "%s [%s · Age %d]  (%d / %d Insight)\n%s\nPrerequisites: %s%s" % [
		String(t["name"]), String(t["discipline"]), int(t["age"]),
		cost if done else prog, cost,
		String(t["description"]),
		pre_txt,
		genius_note,
	]
	if avail and not is_active:
		tech_action_btn.visible = true
		tech_action_btn.disabled = false
		tech_action_btn.text = "Research %s" % String(t["name"])
		ThemeFactory.apply_button_style(tech_action_btn, "gold")
	elif needs_genius:
		tech_action_btn.visible = true
		var best_g := _pick_best_genius_for_tech(tid)
		if best_g.is_empty():
			tech_action_btn.disabled = true
			tech_action_btn.text = "★ Wall %d/%d (Need Genius)" % [wall_prog, wall_total]
			ThemeFactory.apply_button_style(tech_action_btn, "stone")
		else:
			var is_m := String(best_g.get("discipline", "")) == String(t.get("discipline", ""))
			tech_action_btn.disabled = false
			tech_action_btn.text = "⚡ Spend %s (+2 Wall)" % String(best_g["name"]) if is_m else "★ Spend %s (+1 Wall)" % String(best_g["name"])
			ThemeFactory.apply_button_style(tech_action_btn, "gold" if is_m else "emerald")
	else:
		tech_action_btn.visible = false


func _refresh_reformation_modal() -> void:
	var next_age := state.current_age + 1
	var next_age_data := state.data.get_age(next_age)
	var next_scale := int(next_age_data.get("cohort_scale", state.population.cohort_scale))
	if reform_preview_title_lbl != null:
		reform_preview_title_lbl.text = "NEXT ERA: AGE %d — %s  (%s)" % [
			next_age,
			String(next_age_data.get("name", "Next Age")).to_upper(),
			String(next_age_data.get("subtitle", "")),
		]
	if reform_preview_box != null:
		for ch in reform_preview_box.get_children():
			reform_preview_box.remove_child(ch)
			ch.queue_free()
		var cur_scale_str := PopulationManager.format_pop(state.population.cohort_scale)
		var next_scale_str := PopulationManager.format_pop(next_scale)
		reform_preview_box.add_child(ThemeFactory.make_chip(
			"Pop Scale: %s → %s/unit" % [cur_scale_str, next_scale_str],
			Color(0.10, 0.20, 0.14, 0.94), Color(0.42, 0.90, 0.62, 0.82), Color(0.80, 1.0, 0.88), 11, 8, 2
		))
		var wants_globe := bool(next_age_data.get("planet_globe", false))
		var next_rad := int(next_age_data.get("map_radius", state.hex_map.radius))
		var map_txt := ""
		var map_bg := Color(0.08, 0.16, 0.26, 0.94)
		var map_bd := Color(0.42, 0.82, 1.0, 0.85)
		var map_fg := Color(0.78, 0.96, 1.0)
		if wants_globe and not state.hex_map.is_globe:
			map_txt = "★ UNLOCKS FULL 3D PLANET EARTH GLOBE!"
			map_bg = Color(0.08, 0.22, 0.30, 0.96)
			map_bd = Color(0.46, 0.94, 1.0, 0.96)
			map_fg = Color(0.86, 1.0, 1.0)
		elif wants_globe:
			map_txt = "◆ 3D Planet Earth (92 Regions · New Age Nodes)"
		elif next_rad > state.hex_map.radius:
			var n_hex := 1 + 3 * next_rad * (next_rad + 1)
			map_txt = "Map Zoom-Out: %d → %d Hexes" % [state.hex_map.tiles.size(), n_hex]
		else:
			map_txt = "Map: Consolidates & Seeds Age %d Resources" % next_age
		reform_preview_box.add_child(ThemeFactory.make_chip(map_txt, map_bg, map_bd, map_fg, 11, 8, 2))
		var dawn_mat := 4 * next_age
		var dawn_food := 3 * next_age
		var food_ret := bool(state.tech_tree.get_aggregate_effects().get("no_food_upkeep", false))
		var prov_txt := "Dawn Provisions: +%d Mat · +35%% Research Spark" % dawn_mat if food_ret else "Dawn Provisions: +%d Mat · +%d Food · +35%% Spark" % [dawn_mat, dawn_food]
		reform_preview_box.add_child(ThemeFactory.make_chip(
			prov_txt,
			Color(0.24, 0.17, 0.06, 0.94), Color(0.96, 0.80, 0.36, 0.85), Color(1.0, 0.94, 0.68), 11, 8, 2
		))
	if reform_modernize_btn != null:
		var mod_targets := state.deck.get_modernizable_cards(next_age)
		if next_age >= 3 and (not mod_targets.is_empty() or state.reformation_modernized):
			reform_modernize_btn.visible = true
			if state.reformation_modernized:
				reform_modernize_btn.disabled = true
				reform_modernize_btn.text = "✓ Ancient Cards Modernized for Age %d!" % next_age
				ThemeFactory.apply_button_style(reform_modernize_btn, "stone")
			else:
				var up_cnt := mini(3, mod_targets.size())
				reform_modernize_btn.disabled = false
				reform_modernize_btn.text = "[M] ★ Modernize %d Ancient Card%s → Age %d Cards (FREE)" % [up_cnt, "" if up_cnt == 1 else "s", next_age]
				ThemeFactory.apply_button_style(reform_modernize_btn, "emerald")
		else:
			reform_modernize_btn.visible = false
	reform_purge_lbl.text = "Optional: Free-Purge up to %d Burdens or outdated cards before entering Age %d:" % [
		state.deck.free_purges_remaining, next_age
	]
	for ch in reform_purge_box.get_children():
		reform_purge_box.remove_child(ch)
		ch.queue_free()
	for ent in _get_sorted_prune_entries():
		var cid := String(ent["id"])
		var cnt := int(ent["count"])
		var is_b := bool(ent["is_burden"])
		var is_o := bool(ent["is_outdated"]) or (int(ent["age"]) <= next_age - 2)
		var is_prot := state.is_card_protected_from_prune(cid)
		var cnt_tag := " ×%d" % cnt if cnt > 1 else ""
		var prefix := "🔒 " if is_prot else ("⚠ " if is_b else ("↻ [A%d] " % int(ent["age"]) if is_o else "✕ "))
		var pb := Button.new()
		pb.focus_mode = Control.FOCUS_NONE
		pb.text = "%s%s%s" % [prefix, String(ent["name"]), cnt_tag]
		pb.disabled = is_prot or state.deck.free_purges_remaining <= 0
		if is_prot:
			pb.tooltip_text = "PROTECTED WIN CONDITION: %s is your sole copy of an unbuilt Age 12 Transcendence Megaproject!" % String(ent["name"])
		ThemeFactory.apply_button_style(pb, "danger" if is_b else ("gold" if is_o else "stone"))
		pb.pressed.connect(func():
			if sfx != null:
				sfx.play("purge", 0.04)
			state.prune_deck_card(cid, true)
			_refresh_reformation_modal()
		)
		reform_purge_box.add_child(pb)

	for ch in reform_relic_box.get_children():
		reform_relic_box.remove_child(ch)
		ch.queue_free()
	for r_i in range(state.deck.reformation_choices.size()):
		var rid := String(state.deck.reformation_choices[r_i])
		var card := state.data.get_card(rid)
		var vb := VBoxContainer.new()
		vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 6)
		reform_relic_box.add_child(vb)
		var cw := CardWidget.new()
		cw.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cw.setup(-1, card, false, true, 99, {}, state.data, next_scale, next_age)
		cw.card_inspect_requested.connect(_open_card_inspector)
		cw.card_clicked.connect(func(_idx: int): _open_card_inspector(card, -1))
		vb.add_child(cw)
		var pick := Button.new()
		pick.name = "ReformationPick_%d" % r_i
		pick.focus_mode = Control.FOCUS_NONE
		pick.text = "[%d] Draft & Enter Age %d ▶" % [r_i + 1, next_age]
		pick.tooltip_text = "Shortcut: Press %d to draft %s and advance to Age %d" % [r_i + 1, String(card.get("name", rid)), next_age]
		pick.custom_minimum_size = Vector2(206, 36)
		ThemeFactory.apply_button_style(pick, "gold")
		var relic_idx := r_i
		pick.pressed.connect(func(): try_reformation_hotkey_relic(relic_idx))
		vb.add_child(pick)


func _get_era_council_title(age_id: int) -> String:
	const TITLES := {
		1: "TRIBAL COUNCIL DILEMMA",
		2: "VILLAGE ELDERS COUNCIL",
		3: "BRONZE COURT DILEMMA",
		4: "SENATE & POLIS ASSEMBLY",
		5: "ROYAL COUNCIL DILEMMA",
		6: "RENAISSANCE ACADEMY COUNCIL",
		7: "INDUSTRIAL PARLIAMENT",
		8: "ATOMIC SECURITY COUNCIL",
		9: "GLOBAL SUMMIT DILEMMA",
		10: "SINGULARITY ETHICS TRIBUNAL",
		11: "SOLAR FEDERATION ASSEMBLY",
		12: "POST-HUMAN CONCLAVE",
	}
	return String(TITLES.get(age_id, "CIVILIZATION COUNCIL DILEMMA"))


func _refresh_dilemma_modal() -> void:
	if dilemma_modal == null or state == null or state.active_dilemma.is_empty():
		return
	var d := state.active_dilemma
	var hdr_lbl := dilemma_modal.get_node_or_null("Body/Header/TitleLabel") as Label
	if hdr_lbl != null:
		hdr_lbl.text = _get_era_council_title(state.current_age)
	var choices_n := (d.get("choices", []) as Array).size()
	var modal_h := 495.0 if choices_n >= 3 else 415.0
	dilemma_modal.offset_top = -modal_h * 0.5
	dilemma_modal.offset_bottom = modal_h * 0.5
	dilemma_sub_lbl.text = String(d.get("subtitle", "ERA DILEMMA")).to_upper()
	dilemma_title_lbl.text = String(d.get("title", "Historical Dilemma"))
	dilemma_body_lbl.text = String(d.get("body", ""))
	for ch in dilemma_choices_box.get_children():
		dilemma_choices_box.remove_child(ch)
		ch.queue_free()
	var choices: Array = d.get("choices", [])
	var prof := state.get_era_resource_profile()
	for i in range(choices.size()):
		var c: Dictionary = choices[i]
		var cost: Dictionary = c.get("cost", {})
		var eff: Dictionary = c.get("effects", {})
		var ap_need := int(eff.get("ap_cost", 0))
		var affordable := state.can_afford(cost) and state.ap >= ap_need
		var cost_parts: Array[String] = []
		var missing_parts: Array[String] = []
		if ap_need > 0:
			cost_parts.append("%d AP" % ap_need)
			if state.ap < ap_need:
				missing_parts.append("%d AP" % ap_need)
		for rk in cost:
			var need := int(cost[rk])
			if need <= 0:
				continue
			var rname := String(prof["food_short"]) if String(rk) == "food" else (String(prof["mat_short"]) if String(rk) == "materials" else String(rk).capitalize())
			cost_parts.append("%d %s" % [need, rname])
			if int(state.resources.get(rk, 0)) < need:
				missing_parts.append("%d %s" % [need, rname])

		var ethos_deltas := CivilizationSoul.preview_dilemma_ethos(c)
		var ethos_tags := CivilizationSoul.format_ethos_tags(ethos_deltas)

		# Layered Choice Card: native full-rect Button beneath a mouse-ignoring rich VBox layout
		var card_wrap := PanelContainer.new()
		card_wrap.name = "DilemmaChoiceCard_%d" % i
		card_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var empty_sb := StyleBoxEmpty.new()
		card_wrap.add_theme_stylebox_override("panel", empty_sb)

		var btn := Button.new()
		btn.name = "DilemmaChoice_%d" % i
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = ""
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.disabled = not affordable
		btn.tooltip_text = "Shortcut: Press %d to enact this choice" % (i + 1) if affordable else "Cannot afford required resources"
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if affordable else Control.CURSOR_FORBIDDEN
		var accent_k := String(c.get("accent", "stone"))
		ThemeFactory.apply_button_style(btn, accent_k)
		var idx := i
		btn.pressed.connect(func(): try_dilemma_hotkey(idx))
		card_wrap.add_child(btn)

		var mc := MarginContainer.new()
		mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mc.add_theme_constant_override("margin_left", 14)
		mc.add_theme_constant_override("margin_right", 14)
		mc.add_theme_constant_override("margin_top", 10)
		mc.add_theme_constant_override("margin_bottom", 10)
		card_wrap.add_child(mc)

		var cv := VBoxContainer.new()
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_theme_constant_override("separation", 5)
		mc.add_child(cv)

		# Top row: Keycap [1-3] + Choice Title + Cost / Free / Missing Pill
		var top_row := HBoxContainer.new()
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_theme_constant_override("separation", 8)
		cv.add_child(top_row)

		var key_chip := ThemeFactory.make_chip(
			"[%d]" % (i + 1),
			Color(0.11, 0.12, 0.16, 0.94) if affordable else Color(0.08, 0.08, 0.10, 0.72),
			Color(0.86, 0.72, 0.36, 0.85) if affordable else Color(0.36, 0.36, 0.40, 0.55),
			Color(1.0, 0.92, 0.64) if affordable else Color(0.54, 0.54, 0.56),
			10, 6, 2
		)
		key_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(key_chip)

		var title_col := Color(0.62, 0.56, 0.54) if not affordable else (Color(1.0, 0.94, 0.68) if accent_k == "gold" else (Color(0.76, 1.0, 0.86) if accent_k == "emerald" else (Color(1.0, 0.82, 0.78) if accent_k == "danger" else Color(0.96, 0.94, 0.88))))
		var t_lbl := Label.new()
		t_lbl.text = String(c.get("label", "Choose"))
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ThemeFactory.apply_bold_font(t_lbl, 14, title_col)
		top_row.add_child(t_lbl)

		if not missing_parts.is_empty():
			var miss_chip := ThemeFactory.make_chip("⚠ NEED %s" % ", ".join(missing_parts), Color(0.36, 0.09, 0.10, 0.95), Color(0.98, 0.42, 0.36, 0.92), Color(1.0, 0.78, 0.74), 10, 8, 2)
			miss_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top_row.add_child(miss_chip)
		elif not cost_parts.is_empty():
			var cost_chip := ThemeFactory.make_chip("Cost: %s" % " · ".join(cost_parts), Color(0.24, 0.17, 0.07, 0.94), Color(0.96, 0.78, 0.36, 0.88), Color(1.0, 0.92, 0.64), 10, 8, 2)
			cost_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top_row.add_child(cost_chip)
		else:
			var free_chip := ThemeFactory.make_chip("FREE · 0 AP", Color(0.08, 0.22, 0.14, 0.94), Color(0.40, 0.92, 0.62, 0.86), Color(0.78, 1.0, 0.86), 10, 8, 2)
			free_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			top_row.add_child(free_chip)

		# Middle row: Clean wrapped consequence summary
		var sum_lbl := Label.new()
		sum_lbl.text = String(c.get("summary", ""))
		sum_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sum_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sum_lbl.add_theme_font_size_override("font_size", 12)
		sum_lbl.add_theme_color_override("font_color", Color(0.58, 0.56, 0.54) if not affordable else Color(0.90, 0.88, 0.82))
		cv.add_child(sum_lbl)

		# Bottom row: Color-coded Civilization Soul Ethos shift chips
		if not ethos_tags.is_empty():
			var eth_row := HFlowContainer.new()
			eth_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			eth_row.add_theme_constant_override("h_separation", 6)
			eth_row.add_theme_constant_override("v_separation", 4)
			cv.add_child(eth_row)
			for etag in ethos_tags:
				var e_bg := Color(0.08, 0.17, 0.24, 0.92)
				var e_bd := Color(0.44, 0.82, 1.0, 0.76)
				var e_fg := Color(0.80, 0.96, 1.0)
				if "Steward" in etag:
					e_bg = Color(0.07, 0.21, 0.14, 0.92)
					e_bd = Color(0.38, 0.92, 0.62, 0.80)
					e_fg = Color(0.76, 1.0, 0.86)
				elif "Extractor" in etag:
					e_bg = Color(0.24, 0.13, 0.06, 0.92)
					e_bd = Color(0.98, 0.62, 0.30, 0.80)
					e_fg = Color(1.0, 0.86, 0.64)
				elif "Vanguard" in etag:
					e_bg = Color(0.22, 0.10, 0.20, 0.92)
					e_bd = Color(0.94, 0.54, 0.82, 0.80)
					e_fg = Color(1.0, 0.84, 0.94)
				elif "Memory" in etag:
					e_bg = Color(0.22, 0.17, 0.06, 0.92)
					e_bd = Color(0.98, 0.82, 0.38, 0.80)
					e_fg = Color(1.0, 0.94, 0.68)
				var echip := ThemeFactory.make_chip("◆ " + etag, e_bg, e_bd, e_fg, 10, 7, 1)
				echip.mouse_filter = Control.MOUSE_FILTER_IGNORE
				eth_row.add_child(echip)

		dilemma_choices_box.add_child(card_wrap)


func _on_harvest_popup(coord: Vector2i, text: String, col: Color) -> void:
	if popups_layer == null or diorama == null or diorama.camera == null or not visible:
		return
	var wp := Vector3.ZERO
	if state != null and state.hex_map.has_tile(coord):
		wp = state.hex_map.get_tile_surface_pos(coord) + state.hex_map.get_tile_surface_normal(coord) * 1.15
	else:
		wp = HexMap.axial_to_world(coord) + Vector3(0.0, 1.4, 0.0)
	if diorama.camera.is_position_behind(wp):
		return
	var sp := diorama.camera.unproject_position(wp)
	var pill := ThemeFactory.make_chip(text, Color(0.08, 0.08, 0.10, 0.90), col, col, 12, 9, 3)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popups_layer.add_child(pill)
	pill.position = sp - Vector2(pill.get_combined_minimum_size().x * 0.5, 16.0) + Vector2(randf_range(-18.0, 18.0), randf_range(-8.0, 8.0))
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(pill, "position:y", pill.position.y - 54.0, 1.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(pill, "modulate:a", 0.0, 1.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func():
		if is_instance_valid(pill):
			pill.queue_free()
	)


func _on_milestone_unlocked(title: String, ep: int) -> void:
	if toast_panel == null or toast_lbl == null:
		return
	toast_lbl.text = "★ RUN MILESTONE UNLOCKED: %s (+%d EP at Run End!) ★" % [title.to_upper(), ep]
	toast_panel.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.24, 0.17, 0.06, 0.97), Color(1.0, 0.86, 0.36, 1.0), 10))
	toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.64))
	toast_panel.visible = true
	_toast_timer = 4.2


func _on_dramatic_event(kind: String, title: String, subtitle: String) -> void:
	if event_banner_panel == null or event_banner_title_lbl == null or event_banner_sub_lbl == null:
		return
	var bg := Color(0.14, 0.11, 0.05, 0.96)
	var border := Color(1.0, 0.86, 0.34, 0.98)
	var title_col := Color(1.0, 0.95, 0.66)
	var sub_col := Color(0.95, 0.90, 0.78)
	var flash_col := Color(1.0, 0.86, 0.34)
	var dur := 4.4
	match kind:
		"golden_age":
			bg = Color(0.18, 0.13, 0.04, 0.96)
			border = Color(1.0, 0.88, 0.30, 1.0)
			title_col = Color(1.0, 0.96, 0.62)
			flash_col = Color(1.0, 0.86, 0.30)
			dur = 4.6
		"filter_averted":
			bg = Color(0.05, 0.15, 0.11, 0.96)
			border = Color(0.42, 0.96, 0.66, 0.98)
			title_col = Color(0.76, 1.0, 0.86)
			flash_col = Color(0.36, 0.94, 0.62)
			dur = 4.2
		"cataclysm_erupted":
			bg = Color(0.19, 0.05, 0.06, 0.97)
			border = Color(1.0, 0.36, 0.28, 1.0)
			title_col = Color(1.0, 0.78, 0.72)
			sub_col = Color(1.0, 0.88, 0.84)
			flash_col = Color(1.0, 0.28, 0.22)
			dur = 5.0
		"age_advanced":
			bg = Color(0.06, 0.12, 0.20, 0.96)
			border = Color(0.48, 0.88, 1.0, 0.98)
			title_col = Color(0.76, 0.96, 1.0)
			flash_col = Color(0.42, 0.86, 1.0)
			dur = 4.4
		"transcendence":
			bg = Color(0.05, 0.14, 0.20, 0.97)
			border = Color(0.46, 0.96, 1.0, 1.0)
			title_col = Color(1.0, 0.95, 0.62)
			sub_col = Color(0.76, 0.98, 1.0)
			flash_col = Color(0.48, 0.94, 1.0)
			dur = 6.0
	var sb := ThemeFactory.accent_card(bg, border, true, 12, 22, 10)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.76)
	sb.shadow_size = 24
	event_banner_panel.add_theme_stylebox_override("panel", sb)
	event_banner_title_lbl.text = title
	event_banner_title_lbl.add_theme_color_override("font_color", title_col)
	event_banner_sub_lbl.text = subtitle
	event_banner_sub_lbl.add_theme_color_override("font_color", sub_col)
	event_banner_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	event_banner_panel.visible = true
	_event_banner_duration = dur
	_event_banner_timer = dur
	if screen_flash_rect != null:
		_screen_flash_color = flash_col
		_screen_flash_duration = 1.15 if kind == "transcendence" else (0.75 if kind == "cataclysm_erupted" else 0.60)
		_screen_flash_timer = _screen_flash_duration
		screen_flash_rect.color = Color(flash_col.r, flash_col.g, flash_col.b, 0.30 if kind == "transcendence" else 0.24)
		screen_flash_rect.visible = true


func _refresh_onboarding_strip() -> void:
	if onboarding_strip == null or onboarding_steps_box == null or state == null:
		return
	var is_first_run := state.save != null and state.save.total_runs == 0
	var built_ok := state.hex_map.get_built_tiles().size() >= 1
	var staffed_ok := (state.population.get_assigned_normals(state.hex_map) + state.population.get_assigned_specialists(state.hex_map)) >= 1
	var turn_ok := state.turn_number >= 2
	var all_done := built_ok and staffed_ok and turn_ok
	var should_show := is_first_run and (not all_done) and state.run_active and state.current_age == 1 and state.turn_number <= 3 and (not state.in_shop_phase) and (not state.awaiting_reformation) and (not _onboarding_dismissed)
	onboarding_strip.visible = should_show
	_sync_hint_panel_layout()
	if not should_show:
		return

	for ch in onboarding_steps_box.get_children():
		ch.queue_free()

	var hdr := Label.new()
	hdr.text = "FIRST DAWN:"
	ThemeFactory.apply_bold_font(hdr, 10, Color(0.98, 0.86, 0.50))
	onboarding_steps_box.add_child(hdr)

	var steps := [
		{"done": built_ok, "active": not built_ok, "txt": "1. Build Card on Hex", "tip": "Click a Structure card in your Hand (e.g. Forager Camp) and click a glowing green hex to build it. Avoid amber hexes that destroy incompatible resources!"},
		{"done": staffed_ok, "active": built_ok and not staffed_ok, "txt": "2. Staff Worker (▶ / F)", "tip": "Click the ▶ arrow above your built structure (or press F / Auto-Staff in the top bar) to put humans to work!"},
		{"done": turn_ok, "active": built_ok and staffed_ok and not turn_ok, "txt": "3. Watch Horizon & End Turn", "tip": "Check approaching threats in the Extinction Horizon (top-right), then press END TURN (Space) to harvest & advance!"},
	]
	for st in steps:
		var done := bool(st["done"])
		var act := bool(st["active"])
		var prefix := "✓ " if done else ("▶ " if act else "○ ")
		var bg := Color(0.08, 0.24, 0.15, 0.94) if done else (Color(0.24, 0.18, 0.06, 0.94) if act else Color(0.10, 0.11, 0.14, 0.84))
		var bd := Color(0.42, 0.94, 0.66, 0.88) if done else (Color(1.0, 0.86, 0.36, 0.92) if act else Color(0.36, 0.40, 0.48, 0.55))
		var fg := Color(0.76, 1.0, 0.86) if done else (Color(1.0, 0.95, 0.68) if act else Color(0.72, 0.76, 0.82))
		var chip := ThemeFactory.make_chip(prefix + String(st["txt"]), bg, bd, fg, 10, 7, 2)
		chip.tooltip_text = String(st["tip"])
		onboarding_steps_box.add_child(chip)


static func resolve_run_summary_art_key(summary: Dictionary) -> String:
	if bool(summary.get("victory", false)):
		return "art_posthuman_dyson"
	var tid := String(summary.get("fatal_threat_id", "")).to_lower()
	var tname := String(summary.get("fatal_threat_name", "")).to_lower()
	var combined := tid + " " + tname
	if "ai" in combined or "singularity" in combined or "alignment" in combined or "misalign" in combined:
		return "art_singularity_ai_safety"
	if "plague" in combined or "bioweapon" in combined or "pandemic" in combined or "zoonotic" in combined or "virus" in combined:
		return "art_counter_bio"
	if "nuclear" in combined or "atomic" in combined or "fallout" in combined or "mutually" in combined or "war" in combined:
		return "art_atomic_reactor"
	if "cyber" in combined or "grey_goo" in combined or "grey goo" in combined or "nanite" in combined or "kessler" in combined:
		return "art_counter_cyber"
	if "ice" in combined or "glacial" in combined or "climate" in combined or "volcan" in combined or "drought" in combined or "wildfire" in combined or "smog" in combined or "heat" in combined:
		return "art_counter_climate"
	if "asteroid" in combined or "impactor" in combined or "solar" in combined or "gamma" in combined or "meteor" in combined:
		return "art_atomic_satellite"
	if "starv" in combined or "famine" in combined or "collapse" in combined or "hunger" in combined:
		return "burden_famine_panic"
	if "predator" in combined or "beast" in combined or "fauna" in combined or "raid" in combined:
		return "spear_defense"
	return "art_countermeasure_shield"


func _on_run_ended(summary: Dictionary) -> void:
	_last_ended_summary = summary.duplicate(true)
	if event_banner_panel != null:
		event_banner_panel.visible = false
		_event_banner_timer = 0.0
	summary_modal.visible = true
	var is_win := bool(summary.get("victory", false))
	var sum_title := summary_modal.get_node_or_null("Body/Header/TitleLabel") as Label
	var hero_accent := Color(0.44, 0.94, 1.0, 0.96) if is_win else Color(0.92, 0.36, 0.30, 0.90)
	if is_win:
		summary_modal.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.04, 0.08, 0.14, 0.97), hero_accent, true, 12, 18, 16))
		if sum_title != null:
			sum_title.text = "★★★ POST-HUMAN TRANSCENDENCE LEDGER ★★★"
			sum_title.add_theme_color_override("font_color", Color(0.68, 0.96, 1.0))
	else:
		summary_modal.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.09, 0.05, 0.06, 0.97), hero_accent, true, 12, 18, 16))
		if sum_title != null:
			sum_title.text = "CIVILIZATION CHRONICLE & EXTINCTION LEDGER"
			sum_title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.72))
	if summary_hero_frame != null and summary_hero_art != null:
		var hs := StyleBoxFlat.new()
		hs.bg_color = Color(0.04, 0.05, 0.07, 1.0)
		hs.border_color = hero_accent
		hs.set_border_width_all(2)
		hs.set_corner_radius_all(8)
		hs.content_margin_left = 2
		hs.content_margin_right = 2
		hs.content_margin_top = 2
		hs.content_margin_bottom = 2
		summary_hero_frame.add_theme_stylebox_override("panel", hs)
		summary_hero_art.setup_hero_banner(resolve_run_summary_art_key(summary), hero_accent, 118.0)
	var civ_t := String(summary.get("civ_title", "Humanity"))
	var doc_arr: Array = summary.get("active_doctrines", [])
	var doc_line := ""
	if not doc_arr.is_empty():
		var ds_list: Array[String] = []
		for dn in doc_arr:
			ds_list.append(String(dn))
		doc_line = "[color=#93c5fd]Ethos Doctrines: %s[/color]\n" % "  ·  ".join(ds_list)
	var r_seed := int(summary.get("run_seed", state.run_seed if state != null else 0))
	var r_slabel := String(summary.get("run_seed_label", "#%d" % r_seed if r_seed > 0 else ""))
	var is_daily := bool(summary.get("is_daily_run", false))
	var seed_line := ""
	if r_seed > 0:
		var seed_disp := ("★ %s (#%d)" % [r_slabel, r_seed]) if is_daily else (("%s (#%d)" % [r_slabel, r_seed]) if (not r_slabel.is_empty() and r_slabel != ("#%d" % r_seed)) else "#%d" % r_seed)
		seed_line = "[color=#67e8f9]Seed: %s  ·  Cradle: %s[/color]\n" % [seed_disp, String(summary.get("region_name", "Earth"))]
	var txt := ""
	if is_win:
		txt = "[center][font_size=26][color=#5ce1ff]★★★ POST-HUMAN TRANSCENDENCE VICTORY! ★★★[/color][/font_size]\n"
		txt += "[font_size=18][color=#fde047]%s[/color][/font_size]\n" % civ_t.to_upper()
		txt += seed_line
		txt += doc_line
		txt += "[i]%s[/i]\n\n" % String(summary.get("epitaph", "Humanity stepped beyond the horizon."))
		var ts_n := int(summary.get("turns_survived", 0))
		txt += "Ascended in [b]%d Turn%s[/b]  ·  Reached [b]Age %d[/b]  ·  Peak Pop: [b]%s[/b]  ·  Techs: [b]%d[/b]\n\n" % [
			ts_n, "" if ts_n == 1 else "s", int(summary.get("age_reached", 12)), PopulationManager.format_pop(int(summary.get("peak_pop", 0))), int(summary.get("techs_discovered", 0))
		]
		txt += "Score: [b]%d[/b]  (Victory: +%d | Ages: %d | Techs: %d | Threats: %d | Pop: %d)\n" % [
			int(summary.get("total_score", 0)), int(summary.get("victory_score", 2500)), int(summary.get("age_score", 0)), int(summary.get("tech_score", 0)), int(summary.get("threat_score", 0)), int(summary.get("pop_score", 0))
		]
		txt += "Base EP: +%d  ·  [color=#5ce1ff]Transcendence Victory Bonus: +%d EP![/color]\n" % [int(summary.get("base_ep", 0)), int(summary.get("victory_ep", 200))]
	else:
		var new_ext := "  [color=#fde047]NEW EXTINCTION ARCHIVED! (+%d EP)[/color]" % int(summary.get("new_archive_ep", 0)) if bool(summary.get("is_new_extinction", false)) else ""
		txt = "[center][font_size=26][color=#ff6b57]HUMANITY EXTINCT[/color][/font_size]\n"
		txt += "[font_size=18][color=#ffe5a3]%s  —  %s[/color][/font_size]\n" % [civ_t, String(summary.get("fatal_threat_name", "The Great Filter"))]
		txt += seed_line
		txt += doc_line
		txt += "[i]%s[/i]\n\n" % String(summary.get("epitaph", "The silence of the cosmos closed in."))
		var ts_n2 := int(summary.get("turns_survived", 0))
		txt += "Survived [b]%d Turn%s[/b]  ·  Reached [b]Age %d[/b]  ·  Peak Pop: [b]%s[/b]  ·  Techs: [b]%d[/b]\n\n" % [
			ts_n2, "" if ts_n2 == 1 else "s", int(summary.get("age_reached", 1)), PopulationManager.format_pop(int(summary.get("peak_pop", 0))), int(summary.get("techs_discovered", 0))
		]
		txt += "Score: [b]%d[/b]  (Ages: %d | Techs: %d | Threats: %d | Pop: %d)\n" % [
			int(summary.get("total_score", 0)), int(summary.get("age_score", 0)), int(summary.get("tech_score", 0)), int(summary.get("threat_score", 0)), int(summary.get("pop_score", 0))
		]
		txt += "Base EP: +%d%s\n" % [int(summary.get("base_ep", 0)), new_ext]

	var asc_tier := int(summary.get("ascension_tier", 0))
	var asc_mult := float(summary.get("ascension_ep_mult", 1.0))
	var new_asc := int(summary.get("newly_unlocked_ascension", -1))
	var surv_cnt := int(summary.get("threats_survived_count", 0))
	if surv_cnt > 0:
		txt += "Horizon Threats Survived: [b]%d[/b] (Logged in Extinction Archive!)\n" % surv_cnt
	if asc_tier > 0:
		var ainfo := GameState.get_ascension_info(asc_tier)
		txt += "[color=#fb923c]Difficulty Bonus (%s): %.2fx Evolution Points![/color]\n" % [String(ainfo["short"]), asc_mult]
	if int(summary.get("milestone_ep", 0)) > 0:
		txt += "Run Legacy Milestones (%d): +%d EP\n" % [int(summary.get("milestone_count", 0)), int(summary.get("milestone_ep", 0))]
	if int(summary.get("new_chronicle_count", 0)) > 0:
		txt += "New Chronicle Discoveries (%d): +%d EP\n" % [int(summary.get("new_chronicle_count", 0)), int(summary.get("new_chronicle_ep", 0))]
	if int(summary.get("ach_ep", 0)) > 0:
		var ach_names: Array[String] = []
		var raw_achs: Array = summary.get("newly_unlocked_achs", [])
		for aid_v in raw_achs:
			var aid_s := String(aid_v)
			var title_s := aid_s
			for acat in RunScorer.ACHIEVEMENT_CATALOG:
				if String(acat.get("id", "")) == aid_s:
					title_s = String(acat.get("title", aid_s))
					break
			ach_names.append(title_s)
		var ach_detail := (" (%s)" % " · ".join(ach_names)) if not ach_names.is_empty() else ""
		txt += "[color=#a7f3d0]★ Steam Achievements Unlocked%s: +%d EP[/color]\n" % [ach_detail, int(summary.get("ach_ep", 0))]
	if state != null and state.save != null and int(summary.get("total_score", 0)) > 0 and int(summary.get("total_score", 0)) >= state.save.best_score:
		txt += "[color=#fde047]★ NEW HIGH SCORE RECORD! ★[/color]\n"
	if new_asc > 0:
		var uinfo := GameState.get_ascension_info(new_asc)
		txt += "\n[color=#38bdf8]★ NEW DIFFICULTY UNLOCKED: %s! ★[/color]" % String(uinfo["name"]).to_upper()
	txt += "\n[font_size=22][color=#fde047]TOTAL EARNED: +%d EVOLUTION POINTS[/color][/font_size]" % int(summary["total_ep_earned"])
	if state != null and state.genome != null:
		var all_aff := state.genome.get_affordable_unlocks(0)
		var ep_now := state.save.evolution_points if state.save != null else 0
		if not all_aff.is_empty():
			var top_aff := all_aff.slice(0, mini(3, all_aff.size()))
			var aff_parts: Array[String] = []
			for u in top_aff:
				var r_tag := "NEW" if bool(u["is_new"]) else ("R%d" % int(u["next_rank"]))
				aff_parts.append("[color=#a7f3d0]◆ %s[/color] (%d EP · %s)" % [String(u["name"]), int(u["cost"]), r_tag])
			var more_str := ("  ·  +%d more" % (all_aff.size() - top_aff.size())) if all_aff.size() > top_aff.size() else ""
			txt += "\n\n[color=#67e8f9]★ READY TO SEQUENCE IN 3D GENOME (%d Available · Bank: %d EP):[/color]\n%s%s" % [
				all_aff.size(), ep_now, "   ".join(aff_parts), more_str
			]
	txt += "[/center]"
	summary_text.text = txt


func _build_ui() -> void:
	# 0. Floating Over-Hex Staffing Pills Layer (rendered behind HUD panels & modals)
	hex_overlays_layer = Control.new()
	hex_overlays_layer.name = "HexOverlaysLayer"
	hex_overlays_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hex_overlays_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hex_overlays_layer)

	# 0b. Live Floating 3D Hex Placement / Biome Tooltip
	hover_tooltip_panel = PanelContainer.new()
	hover_tooltip_panel.name = "HoverTooltipPanel"
	hover_tooltip_panel.visible = false
	hover_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_tooltip_panel.z_index = 45
	add_child(hover_tooltip_panel)
	hover_tooltip_lbl = Label.new()
	hover_tooltip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_tooltip_lbl.add_theme_font_size_override("font_size", 12)
	hover_tooltip_panel.add_child(hover_tooltip_lbl)

	# 1. Flush 44px Obsidian Glass Top Ribbon (Era · Unified Resources · Workforce · EP · AP · Soul · DNA · Menu)
	top_panel = PanelContainer.new()
	top_panel.name = "TopBar"
	top_panel.anchor_left = 0.0
	top_panel.anchor_right = 1.0
	top_panel.offset_left = 0
	top_panel.offset_right = 0
	top_panel.offset_top = 0
	top_panel.offset_bottom = 44
	top_panel.add_theme_stylebox_override("panel", ThemeFactory.top_ribbon_panel())
	add_child(top_panel)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 7)
	top_panel.add_child(row1)

	age_pill = ThemeFactory.make_chip("AGE 1 · T1", Color(0.16, 0.13, 0.08, 0.90), Color(0.82, 0.66, 0.34, 0.56), Color(0.98, 0.91, 0.68), 12, 10, 3)
	age_badge_lbl = age_pill.get_node("Label") as Label
	ThemeFactory.apply_display_font(age_badge_lbl, 12, Color(0.98, 0.91, 0.68))
	row1.add_child(age_pill)

	season_pill = ThemeFactory.make_icon_chip("season_spring", "SPRING", Color(0.08, 0.16, 0.12, 0.85), Color(0.36, 0.72, 0.50, 0.48), Color(0.72, 0.96, 0.78), 11, 14, 7, 2)
	season_pill.name = "SeasonPill"
	season_pill.visible = false
	season_lbl = season_pill.get_node("Row/Label") as Label
	row1.add_child(season_pill)

	golden_age_pill = ThemeFactory.make_chip("✦ GA 0%", Color(0.14, 0.12, 0.08, 0.86), Color(0.68, 0.54, 0.26, 0.45), Color(0.92, 0.82, 0.54), 11, 7, 2)
	golden_age_pill.name = "GoldenAgePill"
	golden_age_lbl = golden_age_pill.get_node("Label") as Label
	row1.add_child(golden_age_pill)

	row1.add_child(ThemeFactory.make_hairline_vsep(18))

	top_stats_row = HBoxContainer.new()
	top_stats_row.add_theme_constant_override("separation", 6)
	row1.add_child(top_stats_row)

	auto_staff_btn = Button.new()
	auto_staff_btn.name = "AutoStaffBtn"
	auto_staff_btn.text = ""
	auto_staff_btn.tooltip_text = "Auto-Staff: Automatically assign idle Normals & Specialists to open building slots."
	auto_staff_btn.custom_minimum_size = Vector2(30, 26)
	auto_staff_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeFactory.apply_button_style(auto_staff_btn, "ghost")
	ThemeFactory.apply_icon_to_button(auto_staff_btn, "auto_staff", 16)
	auto_staff_btn.pressed.connect(func():
		_trigger_smart_auto_staff(Input.is_key_pressed(KEY_SHIFT))
	)
	row1.add_child(auto_staff_btn)

	var top_sp := Control.new()
	top_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(top_sp)

	milestone_pill = ThemeFactory.make_stat_cell("ep", "+0 (0/12)", Color(0.96, 0.86, 0.52), Color(0, 0, 0, 0), Color(0, 0, 0, 0), 11, 15)
	milestone_pill.name = "MilestonePill"
	milestone_lbl = milestone_pill.get_node("Row/Label") as Label
	_wire_clickable_pill(milestone_pill, func():
		if menu_popover != null:
			menu_popover.visible = false
		open_soul_chronicle()
	)
	row1.add_child(milestone_pill)

	row1.add_child(ThemeFactory.make_hairline_vsep(16))

	var ap_pill := ThemeFactory.make_icon_chip("ap", "3/3 ●●●", Color(0.07, 0.14, 0.20, 0.88), Color(0.38, 0.78, 0.94, 0.52), Color(0.76, 0.95, 1.0), 12, 15, 8, 2)
	ap_pill.tooltip_text = "Action Points (AP): Spend AP to play cards or perform Era Actions each turn."
	ap_label = ap_pill.get_node("Row/Label") as Label
	row1.add_child(ap_pill)

	soul_btn = Button.new()
	soul_btn.name = "SoulChronicleBtn"
	soul_btn.focus_mode = Control.FOCUS_NONE
	soul_btn.text = "Soul"
	soul_btn.tooltip_text = "Open Civilization Soul, Ethos Doctrines, Living Genius Auras & Living Chronicle (Hotkey: K)"
	soul_btn.custom_minimum_size = Vector2(72, 28)
	soul_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(soul_btn, "ghost")
	ThemeFactory.apply_icon_to_button(soul_btn, "log", 15)
	soul_btn.pressed.connect(func():
		if menu_popover != null:
			menu_popover.visible = false
		open_soul_chronicle()
	)
	row1.add_child(soul_btn)

	var genome_btn := Button.new()
	genome_btn.name = "GenomeBtn"
	genome_btn.focus_mode = Control.FOCUS_NONE
	genome_btn.text = "DNA"
	genome_btn.tooltip_text = "Inspect 3D Human Genome Helix (Hotkey: G — view-only during a run, purchase upgrades between runs)."
	genome_btn.custom_minimum_size = Vector2(64, 28)
	genome_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(genome_btn, "ghost")
	ThemeFactory.apply_icon_to_button(genome_btn, "dna", 16)
	genome_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.02)
		if menu_popover != null:
			menu_popover.visible = false
		open_genome_requested.emit()
	)
	row1.add_child(genome_btn)

	audio_mute_btn = Button.new()
	audio_mute_btn.name = "AudioMuteBtn"
	audio_mute_btn.focus_mode = Control.FOCUS_NONE
	audio_mute_btn.text = "SFX"
	audio_mute_btn.tooltip_text = "Toggle all Audio (SFX & Era Ambience) On / Muted"
	audio_mute_btn.custom_minimum_size = Vector2(44, 28)
	audio_mute_btn.add_theme_font_size_override("font_size", 10)
	ThemeFactory.apply_button_style(audio_mute_btn, "ghost")
	audio_mute_btn.pressed.connect(func():
		if settings != null:
			settings.sfx_muted = not settings.sfx_muted
			settings.save_settings()
			if not settings.sfx_muted and sfx != null:
				sfx.play("click")
		elif sfx != null:
			sfx.toggle_mute()
			sync_audio_button()
			if not bool(sfx.get("muted")):
				sfx.play("click")
	)
	row1.add_child(audio_mute_btn)
	sync_audio_button()

	menu_btn = Button.new()
	menu_btn.name = "MenuBtn"
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.text = ""
	menu_btn.tooltip_text = "System Menu: Home / Profiles, Settings (F1), Dev Tools (F9), and Clean View presets."
	menu_btn.custom_minimum_size = Vector2(32, 28)
	menu_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeFactory.apply_button_style(menu_btn, "ghost")
	ThemeFactory.apply_icon_to_button(menu_btn, "menu", 15)
	menu_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.02)
		if menu_popover != null:
			menu_popover.visible = not menu_popover.visible
	)
	row1.add_child(menu_btn)

	# 1b. Floating Compact Top-Left Research Pill (leaves upper-center sky completely open!)
	var open_tech_cb := func():
		if state != null and state.run_active and not state.in_shop_phase:
			_open_tech_modal(true)
	var res_tray := PanelContainer.new()
	res_tray.name = "FloatingResearchPill"
	res_tray.anchor_left = 0.0
	res_tray.anchor_right = 0.0
	res_tray.offset_left = 14
	res_tray.offset_right = 446
	res_tray.offset_top = 52
	res_tray.offset_bottom = 88
	var rt_sb := ThemeFactory.stone_panel(Color(0.058, 0.068, 0.088, 0.90), Color(0.36, 0.68, 0.86, 0.44), 9)
	rt_sb.content_margin_left = 10
	rt_sb.content_margin_right = 8
	rt_sb.content_margin_top = 4
	rt_sb.content_margin_bottom = 4
	res_tray.add_theme_stylebox_override("panel", rt_sb)
	res_tray.tooltip_text = "Insight is Science generated each turn by Knowledge buildings. Click anywhere here or press T to open the Historical Tech Tree!"
	_wire_clickable_pill(res_tray, open_tech_cb)
	add_child(res_tray)

	var res_row := HBoxContainer.new()
	res_row.mouse_filter = Control.MOUSE_FILTER_PASS
	res_row.add_theme_constant_override("separation", 7)
	res_tray.add_child(res_row)

	res_row.add_child(GameIconsScript.make_icon_rect("insight", 15))

	research_lbl = Label.new()
	research_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	research_lbl.clip_text = true
	research_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ThemeFactory.apply_bold_font(research_lbl, 11)
	research_lbl.add_theme_color_override("font_color", Color(0.80, 0.94, 1.0))
	_wire_clickable_pill(research_lbl, open_tech_cb)
	res_row.add_child(research_lbl)

	genius_ready_pill = ThemeFactory.make_icon_chip("genius", "1", Color(0.18, 0.12, 0.26, 0.92), Color(0.76, 0.56, 0.96, 0.72), Color(0.96, 0.88, 1.0), 10, 13, 6, 1)
	genius_ready_pill.visible = false
	_wire_clickable_pill(genius_ready_pill, func(): open_tech_modal_for_genius())
	res_row.add_child(genius_ready_pill)

	keystone_pill = ThemeFactory.make_stat_cell("keystone", "0/3", Color(0.96, 0.86, 0.54), Color(0, 0, 0, 0), Color(0, 0, 0, 0), 10, 13)
	_wire_clickable_pill(keystone_pill, open_tech_cb)
	res_row.add_child(keystone_pill)

	research_bar = ProgressBar.new()
	research_bar.show_percentage = false
	research_bar.custom_minimum_size = Vector2(72, 6)
	research_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ThemeFactory.style_progress_bar(research_bar, Color(0.36, 0.84, 0.98, 1.0), Color(0.04, 0.06, 0.09, 0.94), Color(0.26, 0.52, 0.68, 0.45), 3)
	_wire_clickable_pill(research_bar, open_tech_cb)
	res_row.add_child(research_bar)

	tech_open_btn = Button.new()
	tech_open_btn.name = "TechBtn"
	tech_open_btn.focus_mode = Control.FOCUS_NONE
	tech_open_btn.text = "Tech"
	tech_open_btn.tooltip_text = "Open Historical Tech Tree (Hotkey: T — Research & Genius Breakthroughs)"
	tech_open_btn.custom_minimum_size = Vector2(64, 24)
	tech_open_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(tech_open_btn, "stone")
	ThemeFactory.apply_icon_to_button(tech_open_btn, "tech", 14)
	tech_open_btn.pressed.connect(func():
		_open_tech_modal(true)
	)
	res_row.add_child(tech_open_btn)

	# 1c. Floating Compact Top-Right View Toolbar (calm obsidian segmented pill right above Horizon!)
	var toggle_bar := PanelContainer.new()
	toggle_bar.name = "FloatingViewBar"
	toggle_bar.anchor_left = 1.0
	toggle_bar.anchor_right = 1.0
	toggle_bar.offset_left = -256
	toggle_bar.offset_right = -14
	toggle_bar.offset_top = 52
	toggle_bar.offset_bottom = 86
	var tb_sb := ThemeFactory.stone_panel(Color(0.058, 0.065, 0.082, 0.90), Color(0.56, 0.48, 0.34, 0.36), 9)
	tb_sb.content_margin_left = 6
	tb_sb.content_margin_right = 6
	tb_sb.content_margin_top = 4
	tb_sb.content_margin_bottom = 4
	toggle_bar.add_theme_stylebox_override("panel", tb_sb)
	add_child(toggle_bar)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 4)
	toggle_bar.add_child(row2)

	horizon_toggle_btn = Button.new()
	horizon_toggle_btn.name = "HorizonToggleBtn"
	horizon_toggle_btn.text = "2 ▾"
	horizon_toggle_btn.tooltip_text = "Show/Hide Extinction Horizon panel (Hotkey: H)"
	horizon_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	horizon_toggle_btn.custom_minimum_size = Vector2(74, 24)
	horizon_toggle_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_icon_to_button(horizon_toggle_btn, "threats", 15)
	horizon_toggle_btn.pressed.connect(func():
		horizon_visible = not horizon_visible
		_apply_panel_toggles()
	)
	row2.add_child(horizon_toggle_btn)

	tribal_toggle_btn = Button.new()
	tribal_toggle_btn.name = "TribalToggleBtn"
	tribal_toggle_btn.text = "▸"
	tribal_toggle_btn.tooltip_text = "Show/Hide 1 AP Era Actions drawer: Forage, Scout, Observe, Safeguard (Hotkey: X)"
	tribal_toggle_btn.custom_minimum_size = Vector2(44, 24)
	tribal_toggle_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_icon_to_button(tribal_toggle_btn, "actions", 15)
	tribal_toggle_btn.pressed.connect(func():
		tribal_visible = not tribal_visible
		_apply_panel_toggles()
	)
	row2.add_child(tribal_toggle_btn)

	log_toggle_btn = Button.new()
	log_toggle_btn.name = "LogToggleBtn"
	log_toggle_btn.text = ""
	log_toggle_btn.tooltip_text = "Show/Hide Chronicle Event Log (Hotkey: L)"
	log_toggle_btn.custom_minimum_size = Vector2(44, 24)
	log_toggle_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_icon_to_button(log_toggle_btn, "log", 15)
	log_toggle_btn.pressed.connect(func():
		log_visible = not log_visible
		if log_visible and state != null:
			_last_seen_log_count = state.event_log.size()
		_apply_panel_toggles()
	)
	row2.add_child(log_toggle_btn)

	labels_toggle_btn = Button.new()
	labels_toggle_btn.name = "LabelsToggleBtn"
	labels_toggle_btn.text = ""
	labels_toggle_btn.tooltip_text = "Show/Hide floating 3D hex resource, danger, and staffing badges (Hotkey: M)"
	labels_toggle_btn.custom_minimum_size = Vector2(36, 24)
	labels_toggle_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeFactory.apply_icon_to_button(labels_toggle_btn, "labels", 15)
	labels_toggle_btn.pressed.connect(func():
		labels_visible = not labels_visible
		_apply_panel_toggles()
	)
	row2.add_child(labels_toggle_btn)

	# System Menu Popover (anchored cleanly under ☰ MenuBtn)
	menu_popover = PanelContainer.new()
	menu_popover.name = "SystemMenuPopover"
	menu_popover.visible = false
	menu_popover.anchor_left = 1.0
	menu_popover.anchor_right = 1.0
	menu_popover.offset_left = -246
	menu_popover.offset_right = -14
	menu_popover.offset_top = 50
	menu_popover.offset_bottom = 414
	menu_popover.z_index = 48
	menu_popover.add_theme_stylebox_override("panel", ThemeFactory.modal_panel(10))
	add_child(menu_popover)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 6)
	menu_popover.add_child(mv)

	var mhdr := Label.new()
	mhdr.text = "SYSTEM & VIEW"
	mhdr.add_theme_font_size_override("font_size", 11)
	mhdr.add_theme_color_override("font_color", Color(0.96, 0.84, 0.50))
	mv.add_child(mhdr)

	menu_seed_btn = Button.new()
	menu_seed_btn.name = "MenuCopySeedBtn"
	menu_seed_btn.text = "Copy Seed: #0"
	menu_seed_btn.custom_minimum_size = Vector2(0, 26)
	menu_seed_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(menu_seed_btn, "ghost")
	menu_seed_btn.pressed.connect(func():
		if state != null and state.run_seed > 0:
			var copy_val := str(state.run_seed)
			DisplayServer.clipboard_set(copy_val)
			_on_tile_event_triggered("Run Seed Copied", "Seed #%s copied to clipboard — paste on Home Screen to replay!" % copy_val, "info")
		menu_popover.visible = false
	)
	mv.add_child(menu_seed_btn)

	var settings_menu_btn := Button.new()
	settings_menu_btn.name = "MenuSettingsBtn"
	settings_menu_btn.text = "Settings & Controls (F1)"
	settings_menu_btn.custom_minimum_size = Vector2(0, 30)
	settings_menu_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(settings_menu_btn, "cyan")
	settings_menu_btn.pressed.connect(func():
		menu_popover.visible = false
		open_settings_requested.emit()
	)
	mv.add_child(settings_menu_btn)

	var codex_menu_btn := Button.new()
	codex_menu_btn.name = "MenuCodexBtn"
	codex_menu_btn.text = "Archive & Achievements"
	codex_menu_btn.custom_minimum_size = Vector2(0, 30)
	codex_menu_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(codex_menu_btn, "stone")
	codex_menu_btn.pressed.connect(func():
		menu_popover.visible = false
		open_codex_requested.emit("achievements")
	)
	mv.add_child(codex_menu_btn)

	var home_btn := Button.new()
	home_btn.name = "HomeBtn"
	home_btn.text = "Home / Profiles"
	home_btn.custom_minimum_size = Vector2(0, 30)
	home_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(home_btn, "stone")
	home_btn.pressed.connect(func():
		menu_popover.visible = false
		open_home_requested.emit()
	)
	mv.add_child(home_btn)

	var dev_btn := Button.new()
	dev_btn.name = "DevBtn"
	dev_btn.text = "Dev Tools (F9)"
	dev_btn.tooltip_text = "Testing tools: hop between Ages, grant resources, spawn Genius, trigger Dilemma, or cycle Seasons."
	dev_btn.custom_minimum_size = Vector2(0, 30)
	dev_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(dev_btn, "stone")
	dev_btn.pressed.connect(func():
		menu_popover.visible = false
		dev_panel.visible = not dev_panel.visible
		if dev_panel.visible:
			_refresh_dev_panel()
	)
	mv.add_child(dev_btn)

	var msep := HSeparator.new()
	mv.add_child(msep)

	var minimal_btn := Button.new()
	minimal_btn.name = "MinimalViewBtn"
	minimal_btn.text = "Minimal Map View"
	minimal_btn.tooltip_text = "Hide Threats, Log, Tribal Actions, and Cards to inspect the 3D Earth cleanly."
	minimal_btn.custom_minimum_size = Vector2(0, 28)
	minimal_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(minimal_btn, "cyan")
	minimal_btn.pressed.connect(func():
		horizon_visible = false
		tribal_visible = false
		log_visible = false
		hand_visible = false
		menu_popover.visible = false
		_apply_panel_toggles()
	)
	mv.add_child(minimal_btn)

	var restore_btn := Button.new()
	restore_btn.name = "RestoreHudBtn"
	restore_btn.text = "Default HUD Layout"
	restore_btn.custom_minimum_size = Vector2(0, 28)
	restore_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(restore_btn, "stone")
	restore_btn.pressed.connect(func():
		horizon_visible = true
		tribal_visible = false
		log_visible = false
		labels_visible = true
		hand_visible = true
		menu_popover.visible = false
		_apply_panel_toggles()
	)
	mv.add_child(restore_btn)

	var msep2 := HSeparator.new()
	mv.add_child(msep2)

	var ff_ext_btn := Button.new()
	ff_ext_btn.name = "FastForwardExtinctionBtn"
	ff_ext_btn.text = "Advance Until Extinction..."
	ff_ext_btn.tooltip_text = "Run cooked? Auto-simulate turns hands-off until Extinction to score this run, earn EP, and buy DNA upgrades."
	ff_ext_btn.custom_minimum_size = Vector2(0, 28)
	ff_ext_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(ff_ext_btn, "danger")
	ff_ext_btn.pressed.connect(func():
		menu_popover.visible = false
		open_extinction_ff_modal()
	)
	mv.add_child(ff_ext_btn)

	var hotkey_lbl := Label.new()
	hotkey_lbl.text = "Hotkeys: H Threats · X Actions · K Soul · L Log · M Labels · C Cards"
	hotkey_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hotkey_lbl.add_theme_font_size_override("font_size", 9)
	hotkey_lbl.add_theme_color_override("font_color", Color(0.70, 0.66, 0.60))
	mv.add_child(hotkey_lbl)

	# Discovery & Loss/Destruction Alert Toast Banner (strictly above Shop/modals!)
	toast_panel = PanelContainer.new()
	toast_panel.name = "AlertToastPanel"
	toast_panel.visible = false
	toast_panel.z_index = 62
	toast_panel.anchor_left = 0.5
	toast_panel.anchor_right = 0.5
	toast_panel.offset_left = -330
	toast_panel.offset_right = 330
	toast_panel.offset_top = 92
	toast_panel.offset_bottom = 136
	toast_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	toast_panel.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.08, 0.14, 0.10, 0.96), Color(0.94, 0.78, 0.34, 0.92), true, 8, 14, 8))
	add_child(toast_panel)
	var toast_row := HBoxContainer.new()
	toast_row.add_theme_constant_override("separation", 10)
	toast_panel.add_child(toast_row)
	toast_lbl = Label.new()
	toast_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeFactory.apply_bold_font(toast_lbl, 12, Color(1.0, 0.95, 0.76))
	toast_row.add_child(toast_lbl)
	var toast_close := Button.new()
	toast_close.text = "✕"
	toast_close.tooltip_text = "Dismiss alert"
	toast_close.custom_minimum_size = Vector2(24, 24)
	toast_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	toast_close.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(toast_close, "ghost")
	toast_close.pressed.connect(func():
		toast_panel.visible = false
		_toast_timer = 0.0
	)
	toast_row.add_child(toast_close)

	# Full-screen subtle atmospheric pulse & Theatrical Crisis/Golden Age Banner (non-blocking!)
	screen_flash_rect = ColorRect.new()
	screen_flash_rect.name = "DramaticScreenFlash"
	screen_flash_rect.visible = false
	screen_flash_rect.z_index = 84
	screen_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen_flash_rect.color = Color(1.0, 0.86, 0.34, 0.0)
	add_child(screen_flash_rect)

	event_banner_panel = PanelContainer.new()
	event_banner_panel.name = "DramaticEventBanner"
	event_banner_panel.visible = false
	event_banner_panel.z_index = 64
	event_banner_panel.anchor_left = 0.5
	event_banner_panel.anchor_right = 0.5
	event_banner_panel.offset_left = -360
	event_banner_panel.offset_right = 360
	event_banner_panel.offset_top = 144
	event_banner_panel.offset_bottom = 208
	event_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(event_banner_panel)
	var eb_v := VBoxContainer.new()
	eb_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eb_v.add_theme_constant_override("separation", 3)
	event_banner_panel.add_child(eb_v)
	event_banner_title_lbl = Label.new()
	event_banner_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	event_banner_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ThemeFactory.apply_display_font(event_banner_title_lbl, 17, Color(1.0, 0.95, 0.66))
	eb_v.add_child(event_banner_title_lbl)
	event_banner_sub_lbl = Label.new()
	event_banner_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	event_banner_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	event_banner_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	event_banner_sub_lbl.add_theme_font_size_override("font_size", 12)
	event_banner_sub_lbl.add_theme_color_override("font_color", Color(0.94, 0.90, 0.80))
	eb_v.add_child(event_banner_sub_lbl)

	# Compact Non-Intrusive First-Run Guided Checklist Strip (Run 1, Turns 1-3, dismissible!)
	onboarding_strip = PanelContainer.new()
	onboarding_strip.name = "FirstRunGuideStrip"
	onboarding_strip.visible = false
	onboarding_strip.z_index = 42
	onboarding_strip.anchor_left = 0.5
	onboarding_strip.anchor_right = 0.5
	onboarding_strip.offset_left = -295
	onboarding_strip.offset_right = 295
	onboarding_strip.offset_top = 48
	onboarding_strip.offset_bottom = 84
	onboarding_strip.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.08, 0.11, 0.15, 0.92), Color(0.96, 0.80, 0.36, 0.75), true, 8, 10, 5))
	add_child(onboarding_strip)
	var og_row := HBoxContainer.new()
	og_row.add_theme_constant_override("separation", 6)
	onboarding_strip.add_child(og_row)
	onboarding_steps_box = HBoxContainer.new()
	onboarding_steps_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	onboarding_steps_box.add_theme_constant_override("separation", 6)
	og_row.add_child(onboarding_steps_box)
	var og_close := Button.new()
	og_close.text = "✕"
	og_close.tooltip_text = "Hide First Dawn Guide"
	og_close.custom_minimum_size = Vector2(22, 22)
	og_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	og_close.add_theme_font_size_override("font_size", 10)
	ThemeFactory.apply_button_style(og_close, "ghost")
	og_close.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.03)
		_onboarding_dismissed = true
		onboarding_strip.visible = false
		_sync_hint_panel_layout()
	)
	og_row.add_child(og_close)

	# Shop Peek Banner (shown when hiding Beginning-of-Turn Shop to inspect map!)
	peek_banner = PanelContainer.new()
	peek_banner.name = "PeekBanner"
	peek_banner.visible = false
	peek_banner.anchor_left = 0.5
	peek_banner.anchor_right = 0.5
	peek_banner.offset_left = -350
	peek_banner.offset_right = 350
	peek_banner.offset_top = 96
	peek_banner.offset_bottom = 146
	peek_banner.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.22, 0.15, 0.08, 0.96), Color(1.0, 0.82, 0.32, 1.0), 10))
	add_child(peek_banner)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 12)
	peek_banner.add_child(ph)
	var pl := Label.new()
	pl.text = "◇  PEEKING MAP — Actions locked during Turn Shop"
	pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pl.add_theme_font_size_override("font_size", 13)
	pl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55))
	ph.add_child(pl)
	var reopen_btn := Button.new()
	reopen_btn.name = "ReopenShopBtn"
	reopen_btn.focus_mode = Control.FOCUS_NONE
	reopen_btn.text = "Reopen Shop (ESC)"
	ThemeFactory.apply_button_style(reopen_btn, "gold")
	reopen_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.02)
		shop_peeking = false
		refresh()
	)
	ph.add_child(reopen_btn)
	var peek_done_btn := Button.new()
	peek_done_btn.name = "PeekDoneShopBtn"
	peek_done_btn.focus_mode = Control.FOCUS_NONE
	peek_done_btn.text = "Done Shopping ▶"
	ThemeFactory.apply_button_style(peek_done_btn, "emerald")
	peek_done_btn.pressed.connect(finish_shop_from_hud)
	ph.add_child(peek_done_btn)

	# Active Multi-Turn Cataclysm Alert Banner
	cataclysm_banner = PanelContainer.new()
	cataclysm_banner.name = "CataclysmBanner"
	cataclysm_banner.visible = false
	cataclysm_banner.anchor_left = 0.5
	cataclysm_banner.anchor_right = 0.5
	cataclysm_banner.offset_left = -360
	cataclysm_banner.offset_right = 360
	cataclysm_banner.offset_top = 96
	cataclysm_banner.offset_bottom = 148
	cataclysm_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cataclysm_banner.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.28, 0.08, 0.11, 0.96), Color(1.0, 0.36, 0.30, 1.0), 10))
	add_child(cataclysm_banner)
	cataclysm_lbl = Label.new()
	cataclysm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cataclysm_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cataclysm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cataclysm_lbl.add_theme_font_size_override("font_size", 12)
	cataclysm_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.86))
	cataclysm_banner.add_child(cataclysm_lbl)

	# 2. Sleek Collapsible Right-Flank Extinction Horizon Panel (Obsidian Glass + Ember Top Rim)
	horizon_panel = PanelContainer.new()
	horizon_panel.name = "HorizonPanel"
	horizon_panel.anchor_left = 1.0
	horizon_panel.anchor_right = 1.0
	horizon_panel.offset_left = -338
	horizon_panel.offset_right = -14
	horizon_panel.offset_top = 94
	horizon_panel.offset_bottom = 378
	var hor_sb := ThemeFactory.accent_card(Color(0.058, 0.064, 0.082, 0.91), Color(0.84, 0.36, 0.28, 0.72), false, 10, 12, 10)
	hor_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.56)
	hor_sb.shadow_size = 18
	hor_sb.shadow_offset = Vector2(0, 6)
	horizon_panel.add_theme_stylebox_override("panel", hor_sb)
	add_child(horizon_panel)

	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 7)
	horizon_panel.add_child(hv)

	var hh_row := HBoxContainer.new()
	hh_row.add_theme_constant_override("separation", 6)
	hv.add_child(hh_row)

	hh_row.add_child(GameIconsScript.make_icon_rect("threats", 15))

	var htitle := Label.new()
	htitle.text = "EXTINCTION HORIZON"
	htitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	htitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ThemeFactory.apply_display_font(htitle, 12, Color(0.96, 0.84, 0.60))
	hh_row.add_child(htitle)

	horizon_risk_pill = ThemeFactory.make_stat_cell("risks", "0", Color(0.76, 0.74, 0.70), Color(0, 0, 0, 0), Color(0, 0, 0, 0), 10, 13)
	hh_row.add_child(horizon_risk_pill)

	horizon_clarity_pill = ThemeFactory.make_stat_cell("clarity", "0%", Color(0.70, 0.90, 0.98), Color(0, 0, 0, 0), Color(0, 0, 0, 0), 10, 13)
	horizon_clarity_pill.tooltip_text = "Horizon Clarity shrinks ETA uncertainty and reveals hidden geologic threats. Build Watchtowers & discover Solar Calendar!"
	hh_row.add_child(horizon_clarity_pill)

	var hmin_btn := Button.new()
	hmin_btn.name = "HorizonMinBtn"
	hmin_btn.text = "—"
	hmin_btn.tooltip_text = "Collapse Extinction Horizon (Hotkey: H)"
	hmin_btn.custom_minimum_size = Vector2(22, 20)
	hmin_btn.add_theme_font_size_override("font_size", 10)
	ThemeFactory.apply_button_style(hmin_btn, "ghost")
	hmin_btn.pressed.connect(func():
		horizon_visible = false
		_apply_panel_toggles()
	)
	hh_row.add_child(hmin_btn)

	hv.add_child(ThemeFactory.make_hairline_hsep())

	var hscroll := ScrollContainer.new()
	hscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hv.add_child(hscroll)
	threats_box = VBoxContainer.new()
	threats_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	threats_box.add_theme_constant_override("separation", 6)
	hscroll.add_child(threats_box)

	# 3. Left Flank: Dismissible Hex Inspector (only when hex clicked) & Collapsible Chronicle Log (hidden by default!)
	hex_panel = PanelContainer.new()
	hex_panel.name = "HexInspectorPanel"
	hex_panel.offset_left = 14
	hex_panel.offset_top = 96
	hex_panel.offset_right = 316
	hex_panel.offset_bottom = 278
	hex_panel.visible = false
	hex_panel.add_theme_stylebox_override("panel", ThemeFactory.stone_panel())
	add_child(hex_panel)

	var hex_v := VBoxContainer.new()
	hex_v.add_theme_constant_override("separation", 5)
	hex_panel.add_child(hex_v)
	var hex_hdr := HBoxContainer.new()
	hex_v.add_child(hex_hdr)
	hex_title_lbl = Label.new()
	hex_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hex_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hex_title_lbl.add_theme_font_size_override("font_size", 13)
	hex_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	hex_hdr.add_child(hex_title_lbl)
	var hex_close := Button.new()
	hex_close.name = "HexCloseBtn"
	hex_close.text = "✕"
	hex_close.custom_minimum_size = Vector2(24, 22)
	hex_close.add_theme_font_size_override("font_size", 10)
	ThemeFactory.apply_button_style(hex_close, "stone")
	hex_close.pressed.connect(func():
		selected_hex = Vector2i(999, 999)
		_refresh_hex_inspector()
		_apply_panel_toggles()
	)
	hex_hdr.add_child(hex_close)
	hex_info_lbl = Label.new()
	hex_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hex_info_lbl.add_theme_font_size_override("font_size", 11)
	hex_v.add_child(hex_info_lbl)
	hex_staff_box = HFlowContainer.new()
	hex_staff_box.add_theme_constant_override("h_separation", 6)
	hex_staff_box.add_theme_constant_override("v_separation", 5)
	hex_v.add_child(hex_staff_box)

	log_panel = PanelContainer.new()
	log_panel.name = "ChronicleLogPanel"
	log_panel.visible = false
	log_panel.offset_left = 14
	log_panel.offset_top = 96
	log_panel.offset_right = 316
	log_panel.offset_bottom = 264
	log_panel.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.11, 0.10, 0.09, 0.90), Color(0.58, 0.48, 0.30, 0.78)))
	add_child(log_panel)
	var log_v := VBoxContainer.new()
	log_v.add_theme_constant_override("separation", 4)
	log_panel.add_child(log_v)
	var log_hdr := HBoxContainer.new()
	log_v.add_child(log_hdr)
	var log_title := Label.new()
	log_title.text = "CHRONICLE LOG"
	log_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_title.add_theme_font_size_override("font_size", 11)
	log_title.add_theme_color_override("font_color", Color(0.94, 0.82, 0.50))
	log_hdr.add_child(log_title)
	var log_close := Button.new()
	log_close.name = "LogCloseBtn"
	log_close.text = "✕"
	log_close.custom_minimum_size = Vector2(22, 20)
	log_close.add_theme_font_size_override("font_size", 10)
	ThemeFactory.apply_button_style(log_close, "stone")
	log_close.pressed.connect(func():
		log_visible = false
		_apply_panel_toggles()
	)
	log_hdr.add_child(log_close)
	log_box = VBoxContainer.new()
	log_box.add_theme_constant_override("separation", 3)
	log_v.add_child(log_box)

	# Contextual Armed-Card Placement Hint Pill (top-center open sky, clear of hand cards & map!)
	hint_panel = PanelContainer.new()
	hint_panel.name = "ArmedHintPanel"
	hint_panel.visible = false
	hint_panel.anchor_left = 0.5
	hint_panel.anchor_right = 0.5
	hint_panel.anchor_top = 0.0
	hint_panel.anchor_bottom = 0.0
	hint_panel.offset_left = -315
	hint_panel.offset_right = 315
	hint_panel.offset_top = 56
	hint_panel.offset_bottom = 86
	hint_panel.z_index = 25
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.08, 0.10, 0.14, 0.94), Color(0.95, 0.78, 0.36, 0.92), 14))
	add_child(hint_panel)
	hint_lbl = Label.new()
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_lbl.add_theme_font_size_override("font_size", 12)
	hint_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.64))
	hint_panel.add_child(hint_lbl)

	# 4a. Bottom-Left Sleek Obsidian Deck Pile Dock (unified dark glass; crisp icons carry color!)
	var deck_corner := PanelContainer.new()
	deck_corner.name = "DeckCornerPanel"
	deck_corner.anchor_left = 0.0
	deck_corner.anchor_right = 0.0
	deck_corner.anchor_top = 1.0
	deck_corner.anchor_bottom = 1.0
	deck_corner.offset_left = 14
	deck_corner.offset_right = 336
	deck_corner.offset_top = -70
	deck_corner.offset_bottom = -10
	var dc_sb := ThemeFactory.stone_panel(Color(0.058, 0.065, 0.082, 0.90), Color(0.60, 0.50, 0.32, 0.40), 10)
	dc_sb.content_margin_left = 8
	dc_sb.content_margin_right = 8
	dc_sb.content_margin_top = 6
	dc_sb.content_margin_bottom = 5
	deck_corner.add_theme_stylebox_override("panel", dc_sb)
	add_child(deck_corner)

	var dcv := VBoxContainer.new()
	dcv.add_theme_constant_override("separation", 4)
	deck_corner.add_child(dcv)

	var dc_row := HBoxContainer.new()
	dc_row.add_theme_constant_override("separation", 5)
	dcv.add_child(dc_row)

	draw_pile_btn = Button.new()
	draw_pile_btn.name = "DrawPileBtn"
	draw_pile_btn.text = "7"
	draw_pile_btn.tooltip_text = "Draw Pile — View remaining cards to draw (bought cards shuffle randomly in)."
	draw_pile_btn.custom_minimum_size = Vector2(60, 32)
	draw_pile_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(draw_pile_btn, "ghost")
	ThemeFactory.apply_icon_to_button(draw_pile_btn, "draw_pile", 18)
	draw_pile_btn.pressed.connect(func(): _open_deck_viewer("draw"))
	dc_row.add_child(draw_pile_btn)

	discard_pile_btn = Button.new()
	discard_pile_btn.name = "DiscardPileBtn"
	discard_pile_btn.text = "0"
	discard_pile_btn.tooltip_text = "Discard Pile — Unplayed & discarded cards reshuffle into Draw when empty."
	discard_pile_btn.custom_minimum_size = Vector2(58, 32)
	discard_pile_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(discard_pile_btn, "ghost")
	ThemeFactory.apply_icon_to_button(discard_pile_btn, "discard_pile", 18)
	discard_pile_btn.pressed.connect(func(): _open_deck_viewer("discard"))
	dc_row.add_child(discard_pile_btn)

	deck_view_btn = Button.new()
	deck_view_btn.name = "DeckBtn"
	deck_view_btn.text = "10"
	deck_view_btn.tooltip_text = "Full Civilization Deck — Inspect every active card in your deck."
	deck_view_btn.custom_minimum_size = Vector2(58, 32)
	deck_view_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(deck_view_btn, "ghost")
	ThemeFactory.apply_icon_to_button(deck_view_btn, "deck", 18)
	deck_view_btn.pressed.connect(func(): _open_deck_viewer("full"))
	dc_row.add_child(deck_view_btn)

	burned_pile_btn = Button.new()
	burned_pile_btn.name = "BurnedPileBtn"
	burned_pile_btn.text = "0"
	burned_pile_btn.tooltip_text = "Burned Pile — Cards exhausted (burnt) permanently for this run."
	burned_pile_btn.custom_minimum_size = Vector2(56, 32)
	burned_pile_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(burned_pile_btn, "ghost")
	ThemeFactory.apply_icon_to_button(burned_pile_btn, "burned", 18)
	burned_pile_btn.pressed.connect(func(): _open_deck_viewer("burned"))
	dc_row.add_child(burned_pile_btn)

	hand_toggle_btn = Button.new()
	hand_toggle_btn.name = "HandToggleBtn"
	hand_toggle_btn.text = "▾"
	hand_toggle_btn.tooltip_text = "Show/Hide Card Hand for full 3D map view (Hotkey: C)"
	hand_toggle_btn.custom_minimum_size = Vector2(50, 32)
	hand_toggle_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(hand_toggle_btn, "ghost")
	ThemeFactory.apply_icon_to_button(hand_toggle_btn, "hand", 17)
	hand_toggle_btn.pressed.connect(func():
		hand_visible = not hand_visible
		_apply_panel_toggles()
	)
	dc_row.add_child(hand_toggle_btn)

	deck_counts_lbl = Label.new()
	deck_counts_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deck_counts_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	deck_counts_lbl.add_theme_font_size_override("font_size", 10)
	deck_counts_lbl.add_theme_color_override("font_color", Color(0.76, 0.74, 0.68))
	dcv.add_child(deck_counts_lbl)

	# 1-Click Batch Salvage Pill docked cleanly above Deck Corner (only visible when 2+ obsolete cards in hand!)
	salvage_all_btn = Button.new()
	salvage_all_btn.name = "SalvageAllBtn"
	salvage_all_btn.visible = false
	salvage_all_btn.anchor_left = 0.0
	salvage_all_btn.anchor_right = 0.0
	salvage_all_btn.anchor_top = 1.0
	salvage_all_btn.anchor_bottom = 1.0
	salvage_all_btn.offset_left = 14
	salvage_all_btn.offset_right = 336
	salvage_all_btn.offset_top = -104
	salvage_all_btn.offset_bottom = -76
	salvage_all_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(salvage_all_btn, "cyan")
	salvage_all_btn.pressed.connect(func():
		if state == null:
			return
		var res := state.recycle_all_obsolete_in_hand()
		if bool(res.get("ok", false)) and sfx != null:
			sfx.play("salvage", 0.04)
	)
	add_child(salvage_all_btn)

	# 4b. Bottom-Right Action Anchor: Age Advance + Collapsible Tribal Actions Drawer + Sculpted END TURN
	var turn_corner := VBoxContainer.new()
	turn_corner.name = "TurnCornerBox"
	turn_corner.anchor_left = 1.0
	turn_corner.anchor_right = 1.0
	turn_corner.anchor_top = 1.0
	turn_corner.anchor_bottom = 1.0
	turn_corner.offset_left = -254
	turn_corner.offset_right = -14
	turn_corner.offset_top = -300
	turn_corner.offset_bottom = -10
	turn_corner.alignment = BoxContainer.ALIGNMENT_END
	turn_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	turn_corner.add_theme_constant_override("separation", 6)
	add_child(turn_corner)

	advance_age_btn = Button.new()
	advance_age_btn.name = "AdvanceAgeBtn"
	advance_age_btn.visible = false
	advance_age_btn.custom_minimum_size = Vector2(0, 36)
	ThemeFactory.apply_display_font(advance_age_btn, 12, Color(1.0, 0.96, 0.82))
	ThemeFactory.apply_button_style(advance_age_btn, "gold")
	advance_age_btn.pressed.connect(func():
		if state.can_transcend_victory():
			state.trigger_transcendence_victory()
		else:
			state.begin_age_advance()
	)
	turn_corner.add_child(advance_age_btn)

	# Collapsible Tribal AP Actions Drawer (hidden by default!)
	tribal_drawer = PanelContainer.new()
	tribal_drawer.name = "TribalActionsDrawer"
	tribal_drawer.visible = false
	var td_sb := ThemeFactory.stone_panel(Color(0.060, 0.068, 0.086, 0.94), Color(0.56, 0.50, 0.36, 0.44), 10)
	td_sb.content_margin_left = 8
	td_sb.content_margin_right = 8
	td_sb.content_margin_top = 7
	td_sb.content_margin_bottom = 7
	tribal_drawer.add_theme_stylebox_override("panel", td_sb)
	turn_corner.add_child(tribal_drawer)

	var tdv := VBoxContainer.new()
	tdv.add_theme_constant_override("separation", 5)
	tribal_drawer.add_child(tdv)

	tribal_forage_btn = Button.new()
	tribal_forage_btn.name = "TribalForageBtn"
	tribal_forage_btn.text = "Forage (1 AP) · +Food/+Mat"
	tribal_forage_btn.custom_minimum_size = Vector2(0, 28)
	tribal_forage_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(tribal_forage_btn, "stone")
	ThemeFactory.apply_icon_to_button(tribal_forage_btn, "food", 16)
	tribal_forage_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("harvest")
		state.perform_tribal_action("forage")
	)
	tdv.add_child(tribal_forage_btn)

	tribal_scout_btn = Button.new()
	tribal_scout_btn.name = "TribalScoutBtn"
	tribal_scout_btn.text = "Scout (1 AP) · +1 Card"
	tribal_scout_btn.custom_minimum_size = Vector2(0, 28)
	tribal_scout_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(tribal_scout_btn, "stone")
	ThemeFactory.apply_icon_to_button(tribal_scout_btn, "draw_pile", 16)
	tribal_scout_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("card")
		state.perform_tribal_action("scout")
	)
	tdv.add_child(tribal_scout_btn)

	tribal_observe_btn = Button.new()
	tribal_observe_btn.name = "TribalObserveBtn"
	tribal_observe_btn.text = "Observe (1 AP) · +Insight"
	tribal_observe_btn.custom_minimum_size = Vector2(0, 28)
	tribal_observe_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(tribal_observe_btn, "stone")
	ThemeFactory.apply_icon_to_button(tribal_observe_btn, "insight", 16)
	tribal_observe_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click")
		state.perform_tribal_action("observe")
	)
	tdv.add_child(tribal_observe_btn)

	tribal_safeguard_btn = Button.new()
	tribal_safeguard_btn.name = "TribalSafeguardBtn"
	tribal_safeguard_btn.text = "Fortify Camp (1 AP, 2 Mat) · +2 Warm, +1 Def"
	tribal_safeguard_btn.custom_minimum_size = Vector2(0, 28)
	tribal_safeguard_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(tribal_safeguard_btn, "cyan")
	ThemeFactory.apply_icon_to_button(tribal_safeguard_btn, "threats", 15)
	tribal_safeguard_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("discover")
		state.perform_tribal_action("safeguard")
	)
	tdv.add_child(tribal_safeguard_btn)

	tribal_corner_toggle_btn = Button.new()
	tribal_corner_toggle_btn.name = "TribalCornerToggleBtn"
	tribal_corner_toggle_btn.text = "Tribal Actions ▴"
	tribal_corner_toggle_btn.tooltip_text = "Toggle 1 AP Era Actions: Forage, Scout, Observe, Safeguard (Hotkey: X)"
	tribal_corner_toggle_btn.custom_minimum_size = Vector2(0, 28)
	tribal_corner_toggle_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(tribal_corner_toggle_btn, "stone")
	ThemeFactory.apply_icon_to_button(tribal_corner_toggle_btn, "actions", 15)
	tribal_corner_toggle_btn.pressed.connect(func():
		tribal_visible = not tribal_visible
		_apply_panel_toggles()
	)
	turn_corner.add_child(tribal_corner_toggle_btn)

	end_turn_btn = Button.new()
	end_turn_btn.name = "EndTurnBtn"
	end_turn_btn.text = "END TURN  ▶"
	end_turn_btn.custom_minimum_size = Vector2(0, 44)
	ThemeFactory.apply_display_font(end_turn_btn, 14, Color(1.0, 0.96, 0.84))
	ThemeFactory.apply_button_style(end_turn_btn, "gold")
	end_turn_btn.pressed.connect(_request_end_turn)
	turn_corner.add_child(end_turn_btn)

	# 4c. Bottom-Center: Bounded Overlapping Card Hand Rack (strictly between Deck Dock & End Turn!)
	hand_center = Control.new()
	hand_center.name = "HandRackBounds"
	hand_center.anchor_left = 0.0
	hand_center.anchor_right = 1.0
	hand_center.anchor_top = 1.0
	hand_center.anchor_bottom = 1.0
	hand_center.offset_left = 348
	hand_center.offset_right = -272
	hand_center.offset_top = -292
	hand_center.offset_bottom = -10
	hand_center.clip_contents = false
	hand_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hand_center)

	hand_box = Control.new()
	hand_box.name = "HandOverlapRack"
	hand_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hand_box.clip_contents = false
	hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_box.resized.connect(func(): _layout_hand_cards(_hand_hovered_index, false))
	hand_center.add_child(hand_box)

	if menu_popover != null:
		move_child(menu_popover, -1)

	# Full-screen dimmed backdrop behind Shop & full-screen modals (strictly above hand, HUD & 3D diorama!)
	modal_dim_backdrop = ColorRect.new()
	modal_dim_backdrop.name = "ModalDimBackdrop"
	modal_dim_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_dim_backdrop.color = Color(0.02, 0.02, 0.04, 0.72)
	modal_dim_backdrop.visible = false
	modal_dim_backdrop.z_index = 70
	modal_dim_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(modal_dim_backdrop)

	_build_modals()

	# Floating 3D-to-2D Harvest & Action Popups layer
	popups_layer = Control.new()
	popups_layer.name = "PopupsLayer"
	popups_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	popups_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popups_layer.z_index = 35
	add_child(popups_layer)

	# Topmost FX overlay layer for Discard -> Draw reshuffle flying card animations
	shuffle_fx_layer = Control.new()
	shuffle_fx_layer.name = "ShuffleFXLayer"
	shuffle_fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shuffle_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shuffle_fx_layer.z_index = 40
	add_child(shuffle_fx_layer)


func _build_modals() -> void:
	# Beginning-of-Turn Shop Modal (closable = false; use Peek Map or Done Shopping!)
	shop_modal = _make_modal("BEGINNING-OF-TURN CARD SHOP & DECK PRUNING", 1120, 714, false)
	shop_modal.z_index = 74
	var sv: VBoxContainer = shop_modal.get_node("Body")

	# Header Bar: Stockpile & Hand Pills on left + Reroll Shop cleanly on right
	var shop_hdr := PanelContainer.new()
	shop_hdr.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.08, 0.08, 0.09, 0.94), Color(0.62, 0.48, 0.26, 0.65), 7, 10, 7))
	sv.add_child(shop_hdr)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	shop_hdr.add_child(hdr_row)

	shop_stats_row = HBoxContainer.new()
	shop_stats_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_stats_row.add_theme_constant_override("separation", 8)
	hdr_row.add_child(shop_stats_row)

	shop_reroll_btn = Button.new()
	shop_reroll_btn.name = "ShopRerollBtn"
	shop_reroll_btn.focus_mode = Control.FOCUS_NONE
	shop_reroll_btn.custom_minimum_size = Vector2(215, 34)
	shop_reroll_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(shop_reroll_btn, "gold")
	shop_reroll_btn.pressed.connect(func(): try_shop_hotkey_reroll())
	hdr_row.add_child(shop_reroll_btn)

	# Last Turn Dawn Summary Strip (appears Turn 2+ to clearly recap harvest, upkeep, births & spoilage!)
	shop_dawn_panel = PanelContainer.new()
	shop_dawn_panel.name = "ShopDawnPanel"
	shop_dawn_panel.visible = false
	shop_dawn_panel.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.06, 0.08, 0.11, 0.92), Color(0.42, 0.62, 0.82, 0.38), 6, 10, 5))
	sv.add_child(shop_dawn_panel)

	shop_dawn_row = HFlowContainer.new()
	shop_dawn_row.name = "ShopDawnRow"
	shop_dawn_row.add_theme_constant_override("h_separation", 7)
	shop_dawn_row.add_theme_constant_override("v_separation", 4)
	shop_dawn_panel.add_child(shop_dawn_row)

	# Crimson Losses & Destruction Alert Card (ONLY visible when someone died or a structure was destroyed!)
	shop_incidents_panel = PanelContainer.new()
	shop_incidents_panel.name = "ShopIncidentsPanel"
	shop_incidents_panel.visible = false
	shop_incidents_panel.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.15, 0.05, 0.06, 0.94), Color(0.94, 0.32, 0.26, 0.88), true, 7, 12, 7))
	sv.add_child(shop_incidents_panel)

	shop_incidents_box = VBoxContainer.new()
	shop_incidents_box.name = "ShopIncidentsBox"
	shop_incidents_box.add_theme_constant_override("separation", 3)
	shop_incidents_panel.add_child(shop_incidents_box)

	# Rarity Drop Odds Sub-Ribbon
	var odds_panel := PanelContainer.new()
	odds_panel.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.07, 0.07, 0.09, 0.85), Color(0.38, 0.34, 0.32, 0.50), 6, 10, 4))
	sv.add_child(odds_panel)

	shop_odds_row = HBoxContainer.new()
	shop_odds_row.name = "ShopOddsRow"
	shop_odds_row.add_theme_constant_override("separation", 8)
	odds_panel.add_child(shop_odds_row)

	# Centered Recessed Card Draft Vault
	var shelf_panel := PanelContainer.new()
	shelf_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shelf_panel.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.06, 0.06, 0.07, 0.90), Color(0.68, 0.54, 0.28, 0.55), 8, 14, 12))
	sv.add_child(shelf_panel)

	var shelf_center := CenterContainer.new()
	shelf_panel.add_child(shelf_center)

	shop_grid = HBoxContainer.new()
	shop_grid.alignment = BoxContainer.ALIGNMENT_CENTER
	shop_grid.add_theme_constant_override("separation", 16)
	shelf_center.add_child(shop_grid)

	# Recessed Deck Pruning Tray
	var prune_panel := PanelContainer.new()
	prune_panel.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.12, 0.07, 0.07, 0.90), Color(0.76, 0.32, 0.28, 0.60), 7, 10, 7))
	sv.add_child(prune_panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	prune_panel.add_child(pv)

	var phdr := HBoxContainer.new()
	phdr.add_theme_constant_override("separation", 8)
	pv.add_child(phdr)
	var plbl := Label.new()
	plbl.text = "PRUNE / BURN OBSOLETE CARDS FROM YOUR DECK"
	plbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plbl.add_theme_font_size_override("font_size", 11)
	plbl.add_theme_color_override("font_color", Color(1.0, 0.74, 0.62))
	phdr.add_child(plbl)
	var pcost_chip := ThemeFactory.make_chip("Cost: 3 Food", Color(0.28, 0.10, 0.10, 0.94), Color(0.92, 0.42, 0.36, 0.85), Color(1.0, 0.82, 0.76), 10, 8, 2)
	shop_prune_cost_lbl = pcost_chip.get_node("Label") as Label
	phdr.add_child(pcost_chip)

	var pscroll := ScrollContainer.new()
	pscroll.custom_minimum_size = Vector2(0, 62)
	pscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pv.add_child(pscroll)
	shop_prune_box = HFlowContainer.new()
	shop_prune_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_prune_box.add_theme_constant_override("h_separation", 7)
	shop_prune_box.add_theme_constant_override("v_separation", 5)
	pscroll.add_child(shop_prune_box)

	var shop_footer := HBoxContainer.new()
	shop_footer.add_theme_constant_override("separation", 12)
	sv.add_child(shop_footer)

	var ftip := Label.new()
	ftip.text = "Bought cards are shuffled randomly into your Draw pile."
	ftip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ftip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ftip.add_theme_font_size_override("font_size", 11)
	ftip.add_theme_color_override("font_color", Color(0.74, 0.70, 0.64))
	shop_footer.add_child(ftip)

	var peek_btn := Button.new()
	peek_btn.name = "PeekMapBtn"
	peek_btn.focus_mode = Control.FOCUS_NONE
	peek_btn.text = "◇  Hide & Peek Map (ESC)"
	peek_btn.custom_minimum_size = Vector2(224, 42)
	ThemeFactory.apply_button_style(peek_btn, "stone")
	peek_btn.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.02)
		shop_peeking = true
		refresh()
	)
	shop_footer.add_child(peek_btn)

	var done_shop_btn := Button.new()
	done_shop_btn.name = "DoneShopBtn"
	done_shop_btn.focus_mode = Control.FOCUS_NONE
	done_shop_btn.text = "Done Shopping → Start Turn (Space)  ▶"
	done_shop_btn.custom_minimum_size = Vector2(310, 42)
	done_shop_btn.add_theme_font_size_override("font_size", 14)
	ThemeFactory.apply_button_style(done_shop_btn, "emerald")
	done_shop_btn.pressed.connect(finish_shop_from_hud)
	shop_footer.add_child(done_shop_btn)

	# Visual Branching Tech Tree Modal (12 Ages · 96 Techs + 1-Click Age Jump Bar!)
	tech_modal = _make_modal("HISTORICAL TECH TREE  //  12 AGES OF HUMANITY (170 TECHS)", 1140, 700)
	var tv: VBoxContainer = tech_modal.get_node("Body")

	tech_age_bar = HBoxContainer.new()
	tech_age_bar.name = "TechAgeBar"
	tech_age_bar.add_theme_constant_override("separation", 4)
	tv.add_child(tech_age_bar)

	var tech_search_row := HBoxContainer.new()
	tech_search_row.name = "TechSearchRow"
	tech_search_row.add_theme_constant_override("separation", 6)
	tv.add_child(tech_search_row)

	tech_search_input = LineEdit.new()
	tech_search_input.name = "TechSearchInput"
	tech_search_input.placeholder_text = "Search 170 techs, unlocks, or effects (e.g. desert, fusion, granary, keystone)..."
	tech_search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tech_search_input.custom_minimum_size = Vector2(260, 28)
	tech_search_input.add_theme_font_size_override("font_size", 11)
	tech_search_input.text_changed.connect(func(_nt: String):
		_tech_search_idx = 0
		_refresh_tech_modal()
		if tech_canvas != null and not tech_canvas.matched_tech_ids.is_empty():
			var first_id := tech_canvas.matched_tech_ids[0]
			_inspected_tech_id = first_id
			_refresh_tech_modal()
			var ts := tech_modal.get_node_or_null("Body/TechScroll") as ScrollContainer
			if ts != null:
				ts.set_deferred("scroll_horizontal", tech_canvas.get_scroll_x_for_tech_id(first_id))
	)
	tech_search_input.text_submitted.connect(func(_nt: String):
		if tech_canvas == null or tech_canvas.matched_tech_ids.is_empty():
			return
		_tech_search_idx = (_tech_search_idx + 1) % tech_canvas.matched_tech_ids.size()
		var next_id := tech_canvas.matched_tech_ids[_tech_search_idx]
		_inspected_tech_id = next_id
		_refresh_tech_modal()
		var ts := tech_modal.get_node_or_null("Body/TechScroll") as ScrollContainer
		if ts != null:
			ts.set_deferred("scroll_horizontal", tech_canvas.get_scroll_x_for_tech_id(next_id))
	)
	tech_search_row.add_child(tech_search_input)

	tech_search_count_lbl = Label.new()
	tech_search_count_lbl.name = "TechSearchCount"
	tech_search_count_lbl.visible = false
	tech_search_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ThemeFactory.apply_bold_font(tech_search_count_lbl, 11, Color(1.0, 0.90, 0.44))
	tech_search_row.add_child(tech_search_count_lbl)

	tech_search_clear_btn = Button.new()
	tech_search_clear_btn.name = "TechSearchClearBtn"
	tech_search_clear_btn.text = "✕"
	tech_search_clear_btn.tooltip_text = "Clear search filter"
	tech_search_clear_btn.visible = false
	tech_search_clear_btn.custom_minimum_size = Vector2(28, 28)
	ThemeFactory.apply_button_style(tech_search_clear_btn, "ghost")
	tech_search_clear_btn.pressed.connect(func():
		tech_search_input.text = ""
		_tech_search_idx = 0
		_refresh_tech_modal()
	)
	tech_search_row.add_child(tech_search_clear_btn)

	var next_ks_btn := Button.new()
	next_ks_btn.name = "TechNextKeystoneBtn"
	next_ks_btn.text = "◆ Next Keystone"
	next_ks_btn.tooltip_text = "Jump directly to the next unresearched Keystone required to advance this Age!"
	next_ks_btn.custom_minimum_size = Vector2(126, 28)
	next_ks_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(next_ks_btn, "gold")
	next_ks_btn.pressed.connect(func():
		if state == null:
			return
		var target_tid := ""
		for t in state.data.techs:
			if int(t.get("age", 1)) == state.current_age and bool(t.get("keystone", false)) and not state.tech_tree.is_discovered(String(t["id"])):
				target_tid = String(t["id"])
				break
		if target_tid.is_empty():
			target_tid = _pick_default_tech_id_for_age(state.current_age)
		if not target_tid.is_empty():
			_inspected_tech_id = target_tid
			_refresh_tech_modal()
			var ts := tech_modal.get_node_or_null("Body/TechScroll") as ScrollContainer
			if ts != null and tech_canvas != null:
				ts.set_deferred("scroll_horizontal", tech_canvas.get_scroll_x_for_tech_id(target_tid))
	)
	tech_search_row.add_child(next_ks_btn)

	var jump_act_btn := Button.new()
	jump_act_btn.name = "TechActiveJumpBtn"
	jump_act_btn.text = "▶ Active"
	jump_act_btn.tooltip_text = "Jump to your currently active technology being researched"
	jump_act_btn.custom_minimum_size = Vector2(82, 28)
	jump_act_btn.add_theme_font_size_override("font_size", 11)
	ThemeFactory.apply_button_style(jump_act_btn, "cyan")
	jump_act_btn.pressed.connect(func():
		if state == null or state.tech_tree.active_tech_id.is_empty():
			return
		_inspected_tech_id = state.tech_tree.active_tech_id
		_refresh_tech_modal()
		var ts := tech_modal.get_node_or_null("Body/TechScroll") as ScrollContainer
		if ts != null and tech_canvas != null:
			ts.set_deferred("scroll_horizontal", tech_canvas.get_scroll_x_for_tech_id(_inspected_tech_id))
	)
	tech_search_row.add_child(jump_act_btn)

	genius_strip = HBoxContainer.new()
	genius_strip.add_theme_constant_override("separation", 10)
	tv.add_child(genius_strip)

	var tscroll := ScrollContainer.new()
	tscroll.name = "TechScroll"
	tscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tv.add_child(tscroll)

	tech_canvas = TechTreeCanvas.new()
	tech_canvas.tech_selected.connect(func(tid: String):
		_inspected_tech_id = tid
		_refresh_tech_modal()
	)
	tscroll.add_child(tech_canvas)

	# Bottom Selected Tech Inspector Footer
	var detail_panel := PanelContainer.new()
	detail_panel.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.16, 0.14, 0.12, 0.95), Color(0.84, 0.68, 0.34, 0.85), 6))
	tv.add_child(detail_panel)

	var dh := HBoxContainer.new()
	dh.add_theme_constant_override("separation", 14)
	detail_panel.add_child(dh)

	var detail_v := VBoxContainer.new()
	detail_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_v.add_theme_constant_override("separation", 6)
	dh.add_child(detail_v)

	tech_detail_lbl = Label.new()
	tech_detail_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tech_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tech_detail_lbl.add_theme_font_size_override("font_size", 12)
	tech_detail_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.84))
	detail_v.add_child(tech_detail_lbl)

	tech_unlocks_row = HFlowContainer.new()
	tech_unlocks_row.name = "TechUnlocksPreviewRow"
	tech_unlocks_row.visible = false
	tech_unlocks_row.add_theme_constant_override("h_separation", 6)
	tech_unlocks_row.add_theme_constant_override("v_separation", 4)
	detail_v.add_child(tech_unlocks_row)

	tech_action_btn = Button.new()
	tech_action_btn.custom_minimum_size = Vector2(225, 42)
	ThemeFactory.apply_button_style(tech_action_btn, "gold")
	tech_action_btn.pressed.connect(func():
		if _inspected_tech_id.is_empty():
			return
		var wall_chk := state.tech_tree.can_spend_genius_on_wall(_inspected_tech_id, state.current_age)
		if bool(wall_chk["ok"]):
			var best_g := _pick_best_genius_for_tech(_inspected_tech_id)
			if not best_g.is_empty():
				if sfx != null:
					sfx.play("breakthrough", 0.03)
				state.spend_genius_on_tech(String(best_g["id"]), _inspected_tech_id)
		else:
			if sfx != null:
				sfx.play("click", 0.03)
			state.select_active_tech(_inspected_tech_id)
		_refresh_tech_modal()
	)
	dh.add_child(tech_action_btn)

	# Age-Transition Reformation Modal
	reform_modal = _make_modal("AGE TRANSITION REFORMATION — ZOOM OUT ACROSS EARTH!", 920, 624, false)
	var rv: VBoxContainer = reform_modal.get_node("Body")
	rv.add_theme_constant_override("separation", 8)

	var ref_prev_panel := PanelContainer.new()
	ref_prev_panel.name = "ReformNextEraPreview"
	ref_prev_panel.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.08, 0.08, 0.11, 0.94), Color(0.96, 0.78, 0.34, 0.80), true, 8, 12, 8))
	rv.add_child(ref_prev_panel)
	var ref_prev_v := VBoxContainer.new()
	ref_prev_v.add_theme_constant_override("separation", 5)
	ref_prev_panel.add_child(ref_prev_v)
	reform_preview_title_lbl = Label.new()
	ThemeFactory.apply_display_font(reform_preview_title_lbl, 15, Color(1.0, 0.92, 0.62))
	ref_prev_v.add_child(reform_preview_title_lbl)
	reform_preview_box = HFlowContainer.new()
	reform_preview_box.add_theme_constant_override("h_separation", 8)
	reform_preview_box.add_theme_constant_override("v_separation", 4)
	ref_prev_v.add_child(reform_preview_box)

	reform_modernize_btn = Button.new()
	reform_modernize_btn.name = "ReformModernizeBtn"
	reform_modernize_btn.focus_mode = Control.FOCUS_NONE
	reform_modernize_btn.custom_minimum_size = Vector2(0, 34)
	reform_modernize_btn.visible = false
	reform_modernize_btn.pressed.connect(func(): try_reformation_hotkey_modernize())
	rv.add_child(reform_modernize_btn)
	reform_purge_lbl = Label.new()
	rv.add_child(reform_purge_lbl)
	var rps := ScrollContainer.new()
	rps.custom_minimum_size = Vector2(0, 62)
	rps.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(rps)
	reform_purge_box = HFlowContainer.new()
	reform_purge_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reform_purge_box.add_theme_constant_override("h_separation", 7)
	reform_purge_box.add_theme_constant_override("v_separation", 5)
	rps.add_child(reform_purge_box)

	var dlbl := Label.new()
	dlbl.text = "Draft 1 Free Era Relic to Advance & Zoom Out (Hotkeys: 1 · 2 · 3):"
	dlbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	rv.add_child(dlbl)
	var relic_vault := PanelContainer.new()
	relic_vault.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	relic_vault.size_flags_vertical = Control.SIZE_EXPAND_FILL
	relic_vault.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.06, 0.06, 0.08, 0.90), Color(0.72, 0.56, 0.26, 0.55), 8, 12, 10))
	rv.add_child(relic_vault)
	var relic_center := CenterContainer.new()
	relic_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	relic_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	relic_vault.add_child(relic_center)
	reform_relic_box = HBoxContainer.new()
	reform_relic_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reform_relic_box.alignment = BoxContainer.ALIGNMENT_CENTER
	reform_relic_box.add_theme_constant_override("separation", 18)
	relic_center.add_child(reform_relic_box)

	# Extinction / Post-Human Transcendence Run Summary Modal
	summary_modal = _make_modal("CIVILIZATION CHRONICLE & RUN LEDGER", 860, 648, false)
	var sumv: VBoxContainer = summary_modal.get_node("Body")
	sumv.add_theme_constant_override("separation", 10)
	summary_hero_frame = PanelContainer.new()
	summary_hero_frame.name = "SummaryHeroFrame"
	summary_hero_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_hero_frame.custom_minimum_size = Vector2(0, 122)
	sumv.add_child(summary_hero_frame)
	summary_hero_art = CardArt.new()
	summary_hero_art.name = "SummaryHeroArt"
	summary_hero_art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_hero_art.setup_hero_banner("art_countermeasure_shield", Color(0.92, 0.36, 0.30, 0.90), 118.0)
	summary_hero_frame.add_child(summary_hero_art)

	summary_text = RichTextLabel.new()
	summary_text.bbcode_enabled = true
	summary_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sumv.add_child(summary_text)
	var sum_footer := HBoxContainer.new()
	sum_footer.add_theme_constant_override("separation", 10)
	sumv.add_child(sum_footer)

	var go_hall := Button.new()
	go_hall.name = "SummaryHallBtn"
	go_hall.text = "HALL & ARCHIVE"
	go_hall.custom_minimum_size = Vector2(150, 48)
	go_hall.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(go_hall, "cyan")
	go_hall.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.03)
		open_codex_requested.emit("hall")
	)
	sum_footer.add_child(go_hall)

	var copy_seed_btn := Button.new()
	copy_seed_btn.name = "SummaryCopySeedBtn"
	copy_seed_btn.text = "⧉  COPY SEED"
	copy_seed_btn.tooltip_text = "Copy this run's shareable Earth Seed to clipboard!"
	copy_seed_btn.custom_minimum_size = Vector2(138, 48)
	copy_seed_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(copy_seed_btn, "stone")
	copy_seed_btn.pressed.connect(func():
		var s_dict := _last_ended_summary
		var r_seed := int(s_dict.get("run_seed", state.run_seed if state != null else 0))
		var r_slabel := String(s_dict.get("run_seed_label", ""))
		var clip_txt := r_slabel if (not r_slabel.is_empty() and not r_slabel.begins_with("#")) else str(r_seed)
		if not clip_txt.is_empty() and clip_txt != "0":
			DisplayServer.clipboard_set(clip_txt)
			copy_seed_btn.text = "✓ COPIED!"
			if sfx != null:
				sfx.play("click", 0.03)
			get_tree().create_timer(1.8).timeout.connect(func():
				if is_instance_valid(copy_seed_btn):
					copy_seed_btn.text = "⧉  COPY SEED"
			)
	)
	sum_footer.add_child(copy_seed_btn)

	var rematch_btn := Button.new()
	rematch_btn.name = "SummaryRematchBtn"
	rematch_btn.focus_mode = Control.FOCUS_NONE
	rematch_btn.text = "↻  REMATCH SEED [R]"
	rematch_btn.tooltip_text = "Immediately restart on this exact same Earth Seed, Cradle & Filter Tier! (Hotkey: R)"
	rematch_btn.custom_minimum_size = Vector2(186, 48)
	rematch_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(rematch_btn, "emerald")
	rematch_btn.pressed.connect(trigger_summary_rematch)
	sum_footer.add_child(rematch_btn)

	var go_dna := Button.new()
	go_dna.name = "SummaryGenomeBtn"
	go_dna.focus_mode = Control.FOCUS_NONE
	go_dna.text = "ENTER 3D GENOME HELIX (Enter)  ▶"
	go_dna.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go_dna.custom_minimum_size = Vector2(0, 48)
	go_dna.add_theme_font_size_override("font_size", 15)
	ThemeFactory.apply_button_style(go_dna, "gold")
	go_dna.pressed.connect(trigger_summary_genome)
	sum_footer.add_child(go_dna)

	# First Dependent Born Tutorial Modal (fires once when the first Dependent is born)
	dependent_modal = _make_modal("TRIBAL DEMOGRAPHY", 660, 462, false)
	dependent_modal.name = "DependentModal"
	dependent_modal.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.06, 0.06, 0.09, 0.97), Color(0.94, 0.74, 0.34, 0.90), true, 12, 20, 16))
	var depv: VBoxContainer = dependent_modal.get_node("Body")
	depv.add_theme_constant_override("separation", 9)

	var dep_chip := ThemeFactory.make_chip("FIRST DEPENDENT BORN", Color(0.24, 0.16, 0.07, 0.94), Color(0.96, 0.78, 0.34, 0.88), Color(1.0, 0.90, 0.56), 10, 10, 3)
	dep_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	depv.add_child(dep_chip)

	var dep_headline := Label.new()
	dep_headline.text = "A Dependent Has Joined Your Society"
	ThemeFactory.apply_display_font(dep_headline, 21, Color(1.0, 0.94, 0.76))
	depv.add_child(dep_headline)

	var dep_well := PanelContainer.new()
	dep_well.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.08, 0.08, 0.11, 0.92), Color(0.56, 0.44, 0.26, 0.55), 8, 14, 10))
	depv.add_child(dep_well)
	var dep_intro := Label.new()
	dep_intro.text = "Not every soul born to your tribe can gather flint or haul timber — children, elders, the injured, and the disabled cannot directly staff structures, yet must be sheltered and cared for all the same."
	dep_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dep_intro.add_theme_font_size_override("font_size", 13)
	dep_intro.add_theme_color_override("font_color", Color(0.93, 0.90, 0.84))
	dep_well.add_child(dep_intro)

	_add_inspect_block(depv, "Food Upkeep & Workforce", "Dependents consume 1.5 Food/turn just like working humans and cannot be assigned in early Ages. Hover the Dependent pill in the top bar anytime to see your exact breakdown (Children · Elders · Injured · Disabled).", Color(0.98, 0.82, 0.38))
	_add_inspect_block(depv, "Later-Age Accommodations", "Medical & societal breakthroughs (Plant Remedies, Public Hospitals, Universal & Neural Accessibility) reduce mortality, lower Dependent share, and empower Dependents to contribute Insight & Genius inspiration.", Color(0.46, 0.92, 0.98))
	_add_inspect_block(depv, "Early Survival Strategy", "Maintain a Food surplus early, construct an Herb Apothecary, or sequence Sturdy Constitution in the 3D Genome Helix.", Color(0.46, 0.96, 0.64))

	var dep_ok := Button.new()
	dep_ok.name = "DependentOkBtn"
	dep_ok.text = "I UNDERSTAND  ▶"
	dep_ok.custom_minimum_size = Vector2(0, 42)
	dep_ok.add_theme_font_size_override("font_size", 14)
	ThemeFactory.apply_button_style(dep_ok, "emerald")
	dep_ok.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.03)
		dependent_modal.visible = false
		refresh()
	)
	depv.add_child(dep_ok)

	# Bespoke Obsidian-Crimson Specialist Permanent Downgrade Modal (replaces raw OS ConfirmationDialog!)
	downgrade_modal = ColorRect.new()
	downgrade_modal.name = "SpecialistDowngradeModal"
	downgrade_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	downgrade_modal.color = Color(0.01, 0.015, 0.03, 0.76)
	downgrade_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	downgrade_modal.z_index = 92
	downgrade_modal.visible = false
	add_child(downgrade_modal)

	var dg_center := CenterContainer.new()
	dg_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	downgrade_modal.add_child(dg_center)

	var dg_card := PanelContainer.new()
	dg_card.custom_minimum_size = Vector2(468, 0)
	var dg_sb := ThemeFactory.modal_panel(12)
	dg_sb.bg_color = Color(0.068, 0.056, 0.072, 0.97)
	dg_sb.border_color = Color(0.95, 0.62, 0.28, 0.88)
	dg_sb.content_margin_left = 22
	dg_sb.content_margin_right = 22
	dg_sb.content_margin_top = 20
	dg_sb.content_margin_bottom = 20
	dg_card.add_theme_stylebox_override("panel", dg_sb)
	dg_center.add_child(dg_card)

	var dg_v := VBoxContainer.new()
	dg_v.add_theme_constant_override("separation", 12)
	dg_card.add_child(dg_v)

	var dg_chip := ThemeFactory.make_chip(
		"⚠  IRREVERSIBLE REASSIGNMENT",
		Color(0.24, 0.14, 0.06, 0.94), Color(0.96, 0.68, 0.30, 0.82), Color(1.0, 0.90, 0.62), 10, 10, 3
	)
	dg_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	dg_v.add_child(dg_chip)

	var dg_title := Label.new()
	dg_title.text = "PERMANENT SPECIALIST DOWNGRADE?"
	ThemeFactory.apply_display_font(dg_title, 20, Color(1.0, 0.92, 0.78))
	dg_v.add_child(dg_title)

	var dg_well := PanelContainer.new()
	dg_well.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.04, 0.045, 0.07, 0.90), Color(0.56, 0.42, 0.26, 0.42), 8, 14, 12))
	dg_v.add_child(dg_well)

	downgrade_summary_lbl = Label.new()
	downgrade_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	downgrade_summary_lbl.custom_minimum_size = Vector2(400, 0)
	downgrade_summary_lbl.add_theme_font_size_override("font_size", 13)
	downgrade_summary_lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.88))
	dg_well.add_child(downgrade_summary_lbl)

	var dg_btns := HBoxContainer.new()
	dg_btns.alignment = BoxContainer.ALIGNMENT_END
	dg_btns.add_theme_constant_override("separation", 10)
	dg_v.add_child(dg_btns)

	var dg_cancel := Button.new()
	dg_cancel.text = "CANCEL (ESC)"
	dg_cancel.focus_mode = Control.FOCUS_NONE
	dg_cancel.custom_minimum_size = Vector2(132, 40)
	dg_cancel.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(dg_cancel, "ghost")
	dg_cancel.pressed.connect(func(): _close_downgrade_modal(true))
	dg_btns.add_child(dg_cancel)

	var dg_ok := Button.new()
	dg_ok.name = "ConfirmDowngradeBtn"
	dg_ok.text = "⚠  DOWNGRADE TO NORMAL"
	dg_ok.focus_mode = Control.FOCUS_NONE
	dg_ok.custom_minimum_size = Vector2(204, 40)
	ThemeFactory.apply_display_font(dg_ok, 13, Color(1.0, 0.94, 0.88))
	ThemeFactory.apply_button_style(dg_ok, "danger")
	dg_ok.pressed.connect(_confirm_downgrade_modal)
	dg_btns.add_child(dg_ok)

	# Compact Centered Dev / Playtest Drawer (Toggle with Dev button or F9)
	dev_panel = PanelContainer.new()
	dev_panel.name = "DevPanel"
	dev_panel.visible = false
	dev_panel.z_index = 76
	dev_panel.anchor_left = 0.5
	dev_panel.anchor_right = 0.5
	dev_panel.anchor_top = 0.5
	dev_panel.anchor_bottom = 0.5
	dev_panel.offset_left = -325
	dev_panel.offset_right = 325
	dev_panel.offset_top = -215
	dev_panel.offset_bottom = 215
	dev_panel.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.10, 0.11, 0.14, 0.97), Color(0.54, 0.78, 0.98, 0.96), 10))
	add_child(dev_panel)

	var dev_v := VBoxContainer.new()
	dev_v.add_theme_constant_override("separation", 7)
	dev_panel.add_child(dev_v)

	var dev_h := HBoxContainer.new()
	dev_v.add_child(dev_h)
	var dtitle := Label.new()
	dtitle.text = "DEV TOOLS  //  12-AGE HOPPER & SANDBOX"
	dtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dtitle.add_theme_font_size_override("font_size", 15)
	dtitle.add_theme_color_override("font_color", Color(0.58, 0.88, 1.0))
	dev_h.add_child(dtitle)
	var dclose := Button.new()
	dclose.text = "✕"
	ThemeFactory.apply_button_style(dclose, "danger")
	dclose.pressed.connect(func(): dev_panel.visible = false)
	dev_h.add_child(dclose)

	var age_hdr := Label.new()
	age_hdr.text = "Hop to Any of the 12 Ages (Ages 9–12 = Full 3D Rotating Planet Earth!):"
	age_hdr.add_theme_font_size_override("font_size", 11)
	age_hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	dev_v.add_child(age_hdr)

	dev_ages_box = GridContainer.new()
	dev_ages_box.name = "DevAgesBox"
	dev_ages_box.columns = 2
	dev_ages_box.add_theme_constant_override("h_separation", 6)
	dev_ages_box.add_theme_constant_override("v_separation", 5)
	dev_v.add_child(dev_ages_box)

	var help_hdr := Label.new()
	help_hdr.text = "Quick Test Helpers:"
	help_hdr.add_theme_font_size_override("font_size", 11)
	help_hdr.add_theme_color_override("font_color", Color(0.76, 0.88, 0.98))
	dev_v.add_child(help_hdr)

	var help_grid := GridContainer.new()
	help_grid.columns = 2
	help_grid.add_theme_constant_override("h_separation", 6)
	help_grid.add_theme_constant_override("v_separation", 5)
	dev_v.add_child(help_grid)

	var btn_res := Button.new()
	btn_res.text = "+20 Food & Mat  ·  +15 Insight"
	btn_res.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeFactory.apply_button_style(btn_res, "stone")
	btn_res.pressed.connect(func(): state.debug_grant_test_resources())
	help_grid.add_child(btn_res)

	var btn_gen := Button.new()
	btn_gen.text = "★ Spawn Living Genius"
	btn_gen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeFactory.apply_button_style(btn_gen, "stone")
	btn_gen.pressed.connect(func(): state.debug_spawn_genius())
	help_grid.add_child(btn_gen)

	var btn_irr := Button.new()
	btn_irr.text = "Unlock Irrigation (Unlocks Desert)"
	btn_irr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeFactory.apply_button_style(btn_irr, "stone")
	btn_irr.pressed.connect(func(): state.debug_unlock_irrigation())
	help_grid.add_child(btn_irr)

	var btn_season := Button.new()
	btn_season.name = "DevSeasonBtn"
	btn_season.text = "Cycle Season (Spr→Sum→Aut→Win)"
	btn_season.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeFactory.apply_button_style(btn_season, "stone")
	btn_season.pressed.connect(func(): state.debug_cycle_season())
	help_grid.add_child(btn_season)

	var btn_dil := Button.new()
	btn_dil.name = "DevDilemmaBtn"
	btn_dil.text = "Trigger Survival Dilemma"
	btn_dil.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeFactory.apply_button_style(btn_dil, "stone")
	btn_dil.pressed.connect(func():
		dev_panel.visible = false
		state.in_shop_phase = false
		state.debug_trigger_dilemma()
	)
	help_grid.add_child(btn_dil)

	var btn_shop := Button.new()
	btn_shop.text = "Re-Open Current Age Shop"
	btn_shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeFactory.apply_button_style(btn_shop, "stone")
	btn_shop.pressed.connect(func():
		state.in_shop_phase = true
		shop_peeking = false
		dev_panel.visible = false
		state.state_changed.emit()
	)
	help_grid.add_child(btn_shop)

	# Tribal Survival Dilemma Modal (Intentional Genius Mentorship & Frostpunk Crisis Choices!)
	dilemma_modal = _make_modal("TRIBAL COUNCIL DILEMMA", 740, 565, false)
	dilemma_modal.name = "DilemmaModal"
	dilemma_modal.z_index = 78
	var dil_v: VBoxContainer = dilemma_modal.get_node("Body")
	dil_v.add_theme_constant_override("separation", 10)

	var dil_sub_chip := ThemeFactory.make_chip("SURVIVAL DILEMMA", Color(0.24, 0.16, 0.08, 0.94), Color(0.96, 0.78, 0.34, 0.88), Color(1.0, 0.90, 0.56), 10, 10, 3)
	dil_sub_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	dilemma_sub_lbl = dil_sub_chip.get_node("Label") as Label
	dil_v.add_child(dil_sub_chip)

	dilemma_title_lbl = Label.new()
	ThemeFactory.apply_display_font(dilemma_title_lbl, 22, Color(1.0, 0.94, 0.74))
	dil_v.add_child(dilemma_title_lbl)

	var dil_well := PanelContainer.new()
	dil_well.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.08, 0.08, 0.10, 0.92), Color(0.56, 0.44, 0.26, 0.55), 8, 14, 12))
	dil_v.add_child(dil_well)

	dilemma_body_lbl = Label.new()
	dilemma_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dilemma_body_lbl.add_theme_font_size_override("font_size", 14)
	dilemma_body_lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.84))
	dil_well.add_child(dilemma_body_lbl)

	var dil_sc := ScrollContainer.new()
	dil_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dil_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dil_v.add_child(dil_sc)

	dilemma_choices_box = VBoxContainer.new()
	dilemma_choices_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dilemma_choices_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dilemma_choices_box.add_theme_constant_override("separation", 9)
	dil_sc.add_child(dilemma_choices_box)


	# Tabbed Civilization Deck Viewer Modal (Full Deck, Draw Pile, Discard Pile, Burned)
	deck_modal = _make_modal("CIVILIZATION DECK VIEWER", 1040, 660, true)
	deck_modal.name = "DeckModal"
	deck_modal.z_index = 76
	var dkv: VBoxContainer = deck_modal.get_node("Body")

	deck_tabs_box = HBoxContainer.new()
	deck_tabs_box.name = "DeckTabsBox"
	deck_tabs_box.add_theme_constant_override("separation", 8)
	dkv.add_child(deck_tabs_box)

	deck_summary_row = HFlowContainer.new()
	deck_summary_row.name = "DeckSummaryRow"
	deck_summary_row.add_theme_constant_override("h_separation", 6)
	deck_summary_row.add_theme_constant_override("v_separation", 4)
	dkv.add_child(deck_summary_row)

	deck_curve_bar = HBoxContainer.new()
	deck_curve_bar.name = "DeckCurveBar"
	deck_curve_bar.add_theme_constant_override("separation", 8)
	dkv.add_child(deck_curve_bar)

	deck_subtitle_lbl = Label.new()
	deck_subtitle_lbl.add_theme_font_size_override("font_size", 12)
	deck_subtitle_lbl.add_theme_color_override("font_color", Color(0.86, 0.82, 0.72))
	dkv.add_child(deck_subtitle_lbl)

	var dscroll := ScrollContainer.new()
	dscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dkv.add_child(dscroll)

	var dcenter := CenterContainer.new()
	dcenter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dscroll.add_child(dcenter)

	deck_cards_grid = GridContainer.new()
	deck_cards_grid.columns = 4
	deck_cards_grid.add_theme_constant_override("h_separation", 16)
	deck_cards_grid.add_theme_constant_override("v_separation", 14)
	dcenter.add_child(deck_cards_grid)

	# ── Civilization Soul, Ethos Doctrines & Living Chronicle Modal (Hotkey: K) ──
	soul_modal = _make_modal("CIVILIZATION SOUL  //  ETHOS & LIVING CHRONICLE", 940, 628, true)
	soul_modal.name = "SoulChronicleModal"
	soul_modal.z_index = 78
	var smv: VBoxContainer = soul_modal.get_node("Body")
	smv.add_theme_constant_override("separation", 10)

	# Dynamic Cultural Title Banner + Read Era Prologue button
	var sm_hdr_panel := PanelContainer.new()
	sm_hdr_panel.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.08, 0.08, 0.11, 0.94), Color(0.92, 0.76, 0.34, 0.78), true, 8, 14, 10))
	smv.add_child(sm_hdr_panel)

	var sm_hdr_row := HBoxContainer.new()
	sm_hdr_row.add_theme_constant_override("separation", 12)
	sm_hdr_panel.add_child(sm_hdr_row)

	var sm_title_col := VBoxContainer.new()
	sm_title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sm_title_col.add_theme_constant_override("separation", 2)
	sm_hdr_row.add_child(sm_title_col)

	soul_title_lbl = Label.new()
	ThemeFactory.apply_display_font(soul_title_lbl, 22, Color(1.0, 0.92, 0.62))
	sm_title_col.add_child(soul_title_lbl)

	soul_sub_lbl = Label.new()
	soul_sub_lbl.add_theme_font_size_override("font_size", 12)
	soul_sub_lbl.add_theme_color_override("font_color", Color(0.80, 0.78, 0.72))
	sm_title_col.add_child(soul_sub_lbl)

	var prologue_btn := Button.new()
	prologue_btn.name = "ReadEraVignetteBtn"
	prologue_btn.text = "✦ Read Era Prologue"
	prologue_btn.custom_minimum_size = Vector2(168, 34)
	prologue_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prologue_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(prologue_btn, "gold")
	prologue_btn.pressed.connect(func():
		if state != null:
			open_era_vignette(state.get_current_era_vignette())
	)
	sm_hdr_row.add_child(prologue_btn)

	# 12-Era Civilization Journey Timeline Strip (click any reached Age to re-read its poetic Era Prologue!)
	var timeline_panel := PanelContainer.new()
	timeline_panel.name = "SoulEraTimelinePanel"
	timeline_panel.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.045, 0.052, 0.072, 0.94), Color(0.52, 0.46, 0.30, 0.40), 7, 10, 6))
	smv.add_child(timeline_panel)
	soul_timeline_box = HBoxContainer.new()
	soul_timeline_box.add_theme_constant_override("separation", 4)
	timeline_panel.add_child(soul_timeline_box)

	# Upper split: Ethos & Doctrines (left) | Living Named Geniuses & Auras (right)
	var sm_top := HBoxContainer.new()
	sm_top.add_theme_constant_override("separation", 12)
	smv.add_child(sm_top)

	var ethos_card := PanelContainer.new()
	ethos_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ethos_card.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.06, 0.07, 0.09, 0.94), Color(0.60, 0.50, 0.30, 0.52), 8, 12, 10))
	sm_top.add_child(ethos_card)

	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 7)
	ethos_card.add_child(ev)

	var ehdr := Label.new()
	ehdr.text = "ETHOS AXES & ACTIVE DOCTRINES"
	ThemeFactory.apply_bold_font(ehdr, 11, Color(0.96, 0.84, 0.50))
	ev.add_child(ehdr)

	soul_ethos_box = VBoxContainer.new()
	soul_ethos_box.add_theme_constant_override("separation", 7)
	ev.add_child(soul_ethos_box)

	ev.add_child(ThemeFactory.make_hairline_hsep())

	soul_doctrines_box = HFlowContainer.new()
	soul_doctrines_box.add_theme_constant_override("h_separation", 6)
	soul_doctrines_box.add_theme_constant_override("v_separation", 5)
	ev.add_child(soul_doctrines_box)

	var gen_card := PanelContainer.new()
	gen_card.custom_minimum_size = Vector2(360, 0)
	gen_card.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.07, 0.06, 0.10, 0.94), Color(0.68, 0.50, 0.92, 0.55), 8, 12, 10))
	sm_top.add_child(gen_card)

	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 6)
	gen_card.add_child(gv)

	var ghdr := Label.new()
	ghdr.text = "LIVING NAMED GENIUSES  (ACTIVE AURAS)"
	ThemeFactory.apply_bold_font(ghdr, 11, Color(0.86, 0.72, 1.0))
	gv.add_child(ghdr)

	var gscroll := ScrollContainer.new()
	gscroll.custom_minimum_size = Vector2(0, 150)
	gscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gv.add_child(gscroll)

	soul_geniuses_box = VBoxContainer.new()
	soul_geniuses_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	soul_geniuses_box.add_theme_constant_override("separation", 6)
	gscroll.add_child(soul_geniuses_box)

	# Lower full-width Living Chronicle Scrollable Book
	var chron_panel := PanelContainer.new()
	chron_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chron_panel.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.055, 0.058, 0.074, 0.95), Color(0.56, 0.48, 0.34, 0.48), 8, 12, 10))
	smv.add_child(chron_panel)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	chron_panel.add_child(cv)

	var chdr := Label.new()
	chdr.text = "THE LIVING CHRONICLE  —  HISTORY WRITTEN BY YOUR CHOICES"
	ThemeFactory.apply_bold_font(chdr, 11, Color(0.96, 0.86, 0.56))
	cv.add_child(chdr)

	var cscroll := ScrollContainer.new()
	cscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cv.add_child(cscroll)

	soul_chronicle_box = VBoxContainer.new()
	soul_chronicle_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	soul_chronicle_box.add_theme_constant_override("separation", 7)
	cscroll.add_child(soul_chronicle_box)

	# ── Poetic Era Awakening Vignette Modal (fires on Age Zoom-Outs!) ──
	vignette_modal = _make_modal("A NEW EPOCH DAWNS", 740, 538, false)
	vignette_modal.name = "EraVignetteModal"
	vignette_modal.z_index = 84
	var vigv: VBoxContainer = vignette_modal.get_node("Body")
	vigv.add_theme_constant_override("separation", 10)

	var vig_art_frame := PanelContainer.new()
	vig_art_frame.name = "VignetteHeroFrame"
	var vaf_sb := StyleBoxFlat.new()
	vaf_sb.bg_color = Color(0.04, 0.045, 0.06, 1.0)
	vaf_sb.border_color = Color(0.96, 0.80, 0.36, 0.90)
	vaf_sb.set_border_width_all(2)
	vaf_sb.set_corner_radius_all(8)
	vaf_sb.content_margin_left = 2
	vaf_sb.content_margin_right = 2
	vaf_sb.content_margin_top = 2
	vaf_sb.content_margin_bottom = 2
	vig_art_frame.add_theme_stylebox_override("panel", vaf_sb)
	vigv.add_child(vig_art_frame)

	vignette_hero_art = CardArt.new()
	vignette_hero_art.name = "VignetteHeroArt"
	vignette_hero_art.setup_hero_banner("hearth_fire", Color(0.96, 0.80, 0.36), 156.0)
	vig_art_frame.add_child(vignette_hero_art)

	vignette_epoch_lbl = Label.new()
	vignette_epoch_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ThemeFactory.apply_bold_font(vignette_epoch_lbl, 12, Color(0.58, 0.90, 1.0))
	vigv.add_child(vignette_epoch_lbl)

	vignette_headline_lbl = Label.new()
	vignette_headline_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vignette_headline_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeFactory.apply_display_font(vignette_headline_lbl, 24, Color(1.0, 0.92, 0.64))
	vigv.add_child(vignette_headline_lbl)

	var vig_well := PanelContainer.new()
	vig_well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vig_well.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.06, 0.065, 0.085, 0.95), Color(0.80, 0.66, 0.34, 0.56), 8, 18, 16))
	vigv.add_child(vig_well)

	vignette_prose_lbl = Label.new()
	vignette_prose_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vignette_prose_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vignette_prose_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vignette_prose_lbl.add_theme_font_size_override("font_size", 15)
	vignette_prose_lbl.add_theme_color_override("font_color", Color(0.94, 0.91, 0.84))
	vig_well.add_child(vignette_prose_lbl)

	vignette_retired_pill = PanelContainer.new()
	vignette_retired_pill.name = "VignetteRetiredBanner"
	vignette_retired_pill.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.22, 0.09, 0.07, 0.94), Color(1.0, 0.48, 0.28, 0.92), true, 7, 12, 7))
	vignette_retired_lbl = Label.new()
	vignette_retired_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeFactory.apply_bold_font(vignette_retired_lbl, 12, Color(1.0, 0.82, 0.68))
	vignette_retired_pill.add_child(vignette_retired_lbl)
	vigv.add_child(vignette_retired_pill)

	vignette_awakened_pill = PanelContainer.new()
	vignette_awakened_pill.name = "VignetteAwakenedBanner"
	vignette_awakened_pill.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.06, 0.17, 0.16, 0.94), Color(0.38, 0.92, 0.78, 0.92), true, 7, 12, 7))
	vignette_awakened_lbl = Label.new()
	vignette_awakened_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ThemeFactory.apply_bold_font(vignette_awakened_lbl, 12, Color(0.76, 1.0, 0.92))
	vignette_awakened_pill.add_child(vignette_awakened_lbl)
	vigv.add_child(vignette_awakened_pill)

	var vig_go := Button.new()
	vig_go.name = "VignetteContinueBtn"
	vig_go.text = "LEAD HUMANITY FORWARD  ▶"
	vig_go.custom_minimum_size = Vector2(0, 44)
	ThemeFactory.apply_display_font(vig_go, 15, Color(1.0, 0.96, 0.84))
	ThemeFactory.apply_button_style(vig_go, "gold")
	vig_go.pressed.connect(func():
		if sfx != null:
			sfx.play("click", 0.02)
		vignette_modal.visible = false
	)
	vigv.add_child(vig_go)

	# Bespoke Crimson-Obsidian Advance Until Extinction Modal (replaces final raw OS ConfirmationDialog!)
	extinction_ff_modal = ColorRect.new()
	extinction_ff_modal.name = "ExtinctionFastForwardModal"
	extinction_ff_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	extinction_ff_modal.color = Color(0.01, 0.012, 0.025, 0.78)
	extinction_ff_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	extinction_ff_modal.z_index = 92
	extinction_ff_modal.visible = false
	add_child(extinction_ff_modal)

	var ef_center := CenterContainer.new()
	ef_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	extinction_ff_modal.add_child(ef_center)

	var ef_card := PanelContainer.new()
	ef_card.custom_minimum_size = Vector2(486, 0)
	var ef_sb := ThemeFactory.modal_panel(12)
	ef_sb.bg_color = Color(0.068, 0.052, 0.072, 0.97)
	ef_sb.border_color = Color(0.92, 0.36, 0.32, 0.88)
	ef_sb.content_margin_left = 22
	ef_sb.content_margin_right = 22
	ef_sb.content_margin_top = 20
	ef_sb.content_margin_bottom = 20
	ef_card.add_theme_stylebox_override("panel", ef_sb)
	ef_center.add_child(ef_card)

	var ef_v := VBoxContainer.new()
	ef_v.add_theme_constant_override("separation", 12)
	ef_card.add_child(ef_v)

	var ef_chip := ThemeFactory.make_chip(
		"⚠  AUTO-SIMULATE TO EXTINCTION",
		Color(0.24, 0.08, 0.09, 0.94), Color(0.94, 0.40, 0.36, 0.82), Color(1.0, 0.82, 0.78), 10, 10, 3
	)
	ef_chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ef_v.add_child(ef_chip)

	var ef_title := Label.new()
	ef_title.text = "ADVANCE UNTIL EXTINCTION?"
	ThemeFactory.apply_display_font(ef_title, 22, Color(1.0, 0.90, 0.84))
	ef_v.add_child(ef_title)

	var ef_well := PanelContainer.new()
	ef_well.add_theme_stylebox_override("panel", ThemeFactory.inset_panel(Color(0.04, 0.045, 0.07, 0.90), Color(0.56, 0.28, 0.30, 0.42), 8, 14, 12))
	ef_v.add_child(ef_well)

	var ef_body := Label.new()
	ef_body.text = "Auto-simulate turns hands-off until humanity goes extinct?\n\nYou will still receive your full Run Score, Extinction Archive discoveries, and Evolution Points (EP) to sequence DNA upgrades for your next run."
	ef_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ef_body.custom_minimum_size = Vector2(416, 0)
	ef_body.add_theme_font_size_override("font_size", 13)
	ef_body.add_theme_color_override("font_color", Color(0.90, 0.88, 0.88))
	ef_well.add_child(ef_body)

	var ef_btns := HBoxContainer.new()
	ef_btns.alignment = BoxContainer.ALIGNMENT_END
	ef_btns.add_theme_constant_override("separation", 10)
	ef_v.add_child(ef_btns)

	var ef_cancel := Button.new()
	ef_cancel.text = "CANCEL (ESC)"
	ef_cancel.focus_mode = Control.FOCUS_NONE
	ef_cancel.custom_minimum_size = Vector2(132, 42)
	ef_cancel.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(ef_cancel, "ghost")
	ef_cancel.pressed.connect(func(): _close_extinction_ff_modal(true))
	ef_btns.add_child(ef_cancel)

	var ef_ok := Button.new()
	ef_ok.name = "ConfirmExtinctionFFBtn"
	ef_ok.text = "▶  ADVANCE TO EXTINCTION"
	ef_ok.focus_mode = Control.FOCUS_NONE
	ef_ok.custom_minimum_size = Vector2(218, 42)
	ThemeFactory.apply_display_font(ef_ok, 13, Color(1.0, 0.92, 0.90))
	ThemeFactory.apply_button_style(ef_ok, "danger")
	ef_ok.pressed.connect(_confirm_extinction_ff_modal)
	ef_btns.add_child(ef_ok)

	# ── Enlarged Card Inspector Modal (Click ⊕ or Right-Click any Card!) ──
	card_inspect_backdrop = ColorRect.new()
	card_inspect_backdrop.name = "CardInspectBackdrop"
	card_inspect_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card_inspect_backdrop.color = Color(0.03, 0.03, 0.05, 0.72)
	card_inspect_backdrop.visible = false
	card_inspect_backdrop.z_index = 90
	card_inspect_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	card_inspect_backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_close_card_inspector()
	)
	add_child(card_inspect_backdrop)

	card_inspect_modal = PanelContainer.new()
	card_inspect_modal.name = "CardInspectModal"
	card_inspect_modal.anchor_left = 0.5
	card_inspect_modal.anchor_right = 0.5
	card_inspect_modal.anchor_top = 0.5
	card_inspect_modal.anchor_bottom = 0.5
	card_inspect_modal.offset_left = -460
	card_inspect_modal.offset_right = 460
	card_inspect_modal.offset_top = -280
	card_inspect_modal.offset_bottom = 280
	card_inspect_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	var cim_sb := ThemeFactory.modal_panel(12)
	cim_sb.content_margin_left = 20
	cim_sb.content_margin_right = 20
	cim_sb.content_margin_top = 18
	cim_sb.content_margin_bottom = 18
	card_inspect_modal.add_theme_stylebox_override("panel", cim_sb)
	card_inspect_backdrop.add_child(card_inspect_modal)

	var cim_row := HBoxContainer.new()
	cim_row.add_theme_constant_override("separation", 24)
	card_inspect_modal.add_child(cim_row)

	# Left column: 1.18x Enlarged Card Preview (zero right-edge clipping!)
	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 10)
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	cim_row.add_child(left_col)

	card_inspect_preview_slot = Control.new()
	card_inspect_preview_slot.custom_minimum_size = Vector2(344, 372)
	card_inspect_preview_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_child(card_inspect_preview_slot)

	var hint_insp := Label.new()
	hint_insp.text = "Click outside or press ESC to close"
	hint_insp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_insp.add_theme_font_size_override("font_size", 10)
	hint_insp.add_theme_color_override("font_color", Color(0.64, 0.62, 0.56))
	left_col.add_child(hint_insp)

	# Right column: Deep Card Breakdown + Action Footer
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 8)
	cim_row.add_child(right_col)

	var det_scroll := ScrollContainer.new()
	det_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	det_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_col.add_child(det_scroll)

	card_inspect_details_box = VBoxContainer.new()
	card_inspect_details_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_inspect_details_box.add_theme_constant_override("separation", 7)
	det_scroll.add_child(card_inspect_details_box)

	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 10)
	footer_row.alignment = BoxContainer.ALIGNMENT_END
	right_col.add_child(footer_row)

	card_inspect_recycle_btn = Button.new()
	card_inspect_recycle_btn.name = "CardInspectRecycleBtn"
	card_inspect_recycle_btn.text = "↻ RECYCLE (+Mat · 0 AP)"
	card_inspect_recycle_btn.visible = false
	card_inspect_recycle_btn.custom_minimum_size = Vector2(184, 36)
	card_inspect_recycle_btn.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(card_inspect_recycle_btn, "emerald")
	card_inspect_recycle_btn.pressed.connect(func():
		var idx := _inspected_card_hand_idx
		_close_card_inspector()
		if idx >= 0 and state != null and idx < state.deck.hand.size():
			var r := state.recycle_hand_card(idx)
			if bool(r.get("ok", false)) and sfx != null:
				sfx.play("salvage", 0.04)
			if armed_card_index == idx:
				armed_card_index = -1
				card_selected_for_preview.emit(-1)
	)
	footer_row.add_child(card_inspect_recycle_btn)

	card_inspect_play_btn = Button.new()
	card_inspect_play_btn.name = "CardInspectPlayBtn"
	card_inspect_play_btn.text = "PLAY CARD"
	card_inspect_play_btn.custom_minimum_size = Vector2(150, 36)
	card_inspect_play_btn.add_theme_font_size_override("font_size", 13)
	ThemeFactory.apply_button_style(card_inspect_play_btn, "gold")
	card_inspect_play_btn.pressed.connect(func():
		var idx := _inspected_card_hand_idx
		_close_card_inspector()
		if idx >= 0 and state != null and idx < state.deck.hand.size():
			_on_card_clicked(idx)
	)
	footer_row.add_child(card_inspect_play_btn)

	var cim_close := Button.new()
	cim_close.name = "CardInspectCloseBtn"
	cim_close.text = "Close (ESC)"
	cim_close.custom_minimum_size = Vector2(110, 36)
	cim_close.add_theme_font_size_override("font_size", 12)
	ThemeFactory.apply_button_style(cim_close, "ghost")
	cim_close.pressed.connect(_close_card_inspector)
	footer_row.add_child(cim_close)


func open_downgrade_modal(coord: Vector2i, message: String) -> void:
	_pending_downgrade_hex = coord
	if sfx != null:
		sfx.play("warn", 0.02)
	if downgrade_summary_lbl != null:
		downgrade_summary_lbl.text = message
	if downgrade_modal != null:
		downgrade_modal.visible = true


func _close_downgrade_modal(play_sfx: bool = false) -> void:
	_pending_downgrade_hex = Vector2i(999, 999)
	if play_sfx and sfx != null:
		sfx.play("click", 0.03)
	if downgrade_modal != null:
		downgrade_modal.visible = false


func _confirm_downgrade_modal() -> void:
	var target := _pending_downgrade_hex
	_close_downgrade_modal(false)
	if target != Vector2i(999, 999) and state != null:
		var res := state.assign_human(target, "specialist", true)
		if bool(res.get("ok", false)) and sfx != null:
			sfx.play("assign", -0.04)


func open_extinction_ff_modal() -> void:
	if state == null or not state.run_active:
		return
	if sfx != null:
		sfx.play("warn", 0.02)
	if extinction_ff_modal != null:
		extinction_ff_modal.visible = true


func _close_extinction_ff_modal(play_sfx: bool = false) -> void:
	if play_sfx and sfx != null:
		sfx.play("click", 0.03)
	if extinction_ff_modal != null:
		extinction_ff_modal.visible = false


func _confirm_extinction_ff_modal() -> void:
	_close_extinction_ff_modal(false)
	if state == null or not state.run_active:
		return
	armed_card_index = -1
	card_selected_for_preview.emit(-1)
	if tech_modal != null:
		tech_modal.visible = false
	if deck_modal != null:
		deck_modal.visible = false
	if soul_modal != null:
		soul_modal.visible = false
	if vignette_modal != null:
		vignette_modal.visible = false
	if dev_panel != null:
		dev_panel.visible = false
	if dependent_modal != null:
		dependent_modal.visible = false
	if dilemma_modal != null:
		dilemma_modal.visible = false
	if shop_modal != null:
		shop_modal.visible = false
	shop_peeking = false
	state.advance_until_extinction()


func _close_card_inspector() -> void:
	if card_inspect_backdrop != null and card_inspect_backdrop.visible:
		card_inspect_backdrop.visible = false
		if sfx != null:
			sfx.play("click", 0.03)
	_inspected_card_hand_idx = -1


func _add_inspect_block(parent: VBoxContainer, heading: String, body: String, accent: Color = Color(0.86, 0.72, 0.36)) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.055, 0.062, 0.082, 0.88), Color(accent.r, accent.g, accent.b, 0.65), true, 6, 12, 7))
	parent.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)
	var hl := Label.new()
	hl.text = heading.to_upper()
	ThemeFactory.apply_bold_font(hl, 10, accent)
	vb.add_child(hl)
	var bl := Label.new()
	bl.text = body
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bl.add_theme_font_size_override("font_size", 12)
	bl.add_theme_color_override("font_color", Color(0.90, 0.88, 0.84))
	vb.add_child(bl)


func _open_card_inspector(card: Dictionary, hand_idx: int = -1) -> void:
	if card_inspect_backdrop == null or state == null or card.is_empty():
		return
	if sfx != null:
		sfx.play("card", 0.03)
	_inspected_card_hand_idx = hand_idx
	for ch in card_inspect_preview_slot.get_children():
		ch.queue_free()
	for ch in card_inspect_details_box.get_children():
		ch.queue_free()

	# Check live Extinction Horizon threat counters for this card
	var proj_ctx := state.get_projected_threat_context()
	var at_risk_tags := state.get_card_threat_counter_tags(card, proj_ctx)
	var clarity := state.get_horizon_clarity()
	var horizon_lines: Array[String] = []
	for th_raw in state.horizon.active_threats:
		var th: Dictionary = th_raw
		var disp := state.horizon.get_display_window(th, clarity)
		if bool(disp.get("hidden", false)):
			continue
		if state.does_card_counter_threat(card, th):
			var th_name := String(th.get("name", th.get("id", "Threat")))
			var ev: Dictionary = state.horizon.get_threshold_status(th, proj_ctx)
			var is_active_th := bool(th.get("active", false))
			var ready := (not is_active_th) and (not bool(ev.get("has_check", false)) or bool(ev.get("passed", true)))
			var sum_s := String(ev.get("summary", ""))
			if ready:
				horizon_lines.append("✓ Counters active threat: %s (READY%s)" % [th_name, (" — " + sum_s) if not sum_s.is_empty() else ""])
			else:
				horizon_lines.append("★ URGENT COUNTER vs %s (AT RISK%s)" % [th_name, (" — " + sum_s) if not sum_s.is_empty() else ""])

	# 1. Enlarged crisp CardWidget scaled cleanly and vertically centered inside preview slot
	var big := CardWidget.new()
	big.inspect_mode = true
	big.setup(-1, card, false, true, state.ap, state.resources, state.data, state.population.cohort_scale, state.current_age)
	if not at_risk_tags.is_empty():
		big.set_counter_tags(at_risk_tags)
		big.set_threat_highlight(true)
	big.custom_minimum_size = Vector2(272, 290)
	var min_sz := big.get_combined_minimum_size()
	var card_w := maxf(272.0, min_sz.x)
	var card_h := maxf(290.0, min_sz.y)
	var preview_scale := minf(1.18, minf(332.0 / card_w, 368.0 / card_h))
	big.size = Vector2(card_w, card_h)
	big.scale = Vector2(preview_scale, preview_scale)
	var scaled_w := card_w * preview_scale
	var scaled_h := card_h * preview_scale
	big.position = Vector2(maxf(4.0, (344.0 - scaled_w) * 0.5), maxf(4.0, (376.0 - scaled_h) * 0.5))
	card_inspect_preview_slot.add_child(big)

	# 2. Header & Badges
	var cid := String(card.get("id", ""))
	var ctype := String(card.get("type", "STRUCTURE"))
	var cage := int(card.get("age", 1))
	var rarity_key := String(card.get("rarity", "common")).to_lower()
	var rmeta: Dictionary = DeckManager.get_rarity_meta(rarity_key)

	var title_lbl := Label.new()
	title_lbl.text = String(card.get("name", cid))
	ThemeFactory.apply_display_font(title_lbl, 22, Color(0.98, 0.92, 0.72))
	card_inspect_details_box.add_child(title_lbl)

	var badge_row := HFlowContainer.new()
	badge_row.add_theme_constant_override("h_separation", 6)
	badge_row.add_theme_constant_override("v_separation", 4)
	card_inspect_details_box.add_child(badge_row)
	badge_row.add_child(ThemeFactory.make_chip("AGE %d" % cage, Color(0.22, 0.17, 0.08), Color(0.96, 0.78, 0.34), Color(1.0, 0.92, 0.62), 10, 8, 2))
	badge_row.add_child(ThemeFactory.make_chip(ctype, Color(0.14, 0.16, 0.22), Color(0.54, 0.72, 0.92), Color(0.84, 0.92, 1.0), 10, 8, 2))
	badge_row.add_child(ThemeFactory.make_chip("%s %s" % [String(rmeta["gem"]), String(rmeta["label"])], rmeta["bg"] as Color, rmeta["border"] as Color, rmeta["color"] as Color, 10, 8, 2))
	if not at_risk_tags.is_empty():
		badge_row.add_child(ThemeFactory.make_chip("★ COUNTERS AT-RISK THREAT", Color(0.08, 0.24, 0.16), Color(0.42, 0.96, 0.68), Color(0.82, 1.0, 0.88), 10, 8, 2))

	# Full description & cost
	var cost_parts: Array[String] = ["%d AP" % int(card.get("ap_cost", 1))]
	var rcost: Dictionary = card.get("resource_cost", {})
	if rcost.is_empty():
		cost_parts.append("0 Resources")
	else:
		for rk in rcost:
			cost_parts.append("%d %s" % [int(rcost[rk]), String(rk).capitalize()])
	var desc_body := "Play Cost: %s\n%s" % [", ".join(cost_parts), String(card.get("description", ""))]
	_add_inspect_block(card_inspect_details_box, "Overview & Rules", desc_body, Color(0.98, 0.84, 0.44))

	if not horizon_lines.is_empty():
		var hl_col := Color(0.42, 0.96, 0.68) if not at_risk_tags.is_empty() else Color(0.46, 0.88, 0.98)
		_add_inspect_block(card_inspect_details_box, "Active Extinction Horizon Defense", "\n".join(horizon_lines), hl_col)

	# Keywords explained
	var kws: Array = card.get("keywords", [])
	var kw_lines: Array[String] = []
	if "exhaust" in kws:
		kw_lines.append("• BURNS: Permanently removed from your deck after playing.")
	elif ctype == "STRUCTURE":
		kw_lines.append("• REPEATABLE: Cycles to your Discard pile and returns to Draw.")
	if "retain" in kws:
		kw_lines.append("• RETAIN: Stays in your hand across End Turn instead of discarding.")
	if "innate" in kws:
		kw_lines.append("• INNATE: Prioritized into your opening Age hand.")
	if not kw_lines.is_empty():
		_add_inspect_block(card_inspect_details_box, "Card Keywords", "\n".join(kw_lines), Color(0.76, 0.88, 1.0))

	# Structure deep mechanics: Level scaling, Evolution, Compatible Resources, Adjacency Synergies!
	if ctype == "STRUCTURE":
		var built_map := {}
		for hc in state.hex_map.tiles:
			var hbid := String(state.hex_map.tiles[hc].get("building_id", ""))
			if not hbid.is_empty():
				built_map[hbid] = int(built_map.get(hbid, 0)) + 1
		var struct_lines: Array[String] = []
		if bool(card.get("stackable", false)):
			var y: Dictionary = card.get("yields", {})
			if not y.is_empty():
				var lv_parts: Array[String] = []
				for lv in [1, 2, 3]:
					var mult := state.hex_map.get_building_multiplier(lv)
					var yp: Array[String] = []
					for yk in y:
						yp.append("+%d %s" % [int(round(float(y[yk]) * mult)), "Mat" if String(yk) == "materials" else String(yk).capitalize()])
					lv_parts.append("Lv%d: %s" % [lv, ", ".join(yp)])
				struct_lines.append("Stacking (Max Lv 3): " + "  |  ".join(lv_parts))
		var ev_from := String(card.get("evolves_from", ""))
		if not ev_from.is_empty():
			var from_name := String(state.data.get_card(ev_from).get("name", ev_from))
			var ev_on_map := int(built_map.get(ev_from, 0))
			var ev_badge := "  [★ ON MAP ×%d!]" % ev_on_map if ev_on_map > 0 else ""
			struct_lines.append("Evolves From: %s%s (-50%% build cost refund; keeps compatible resource!)" % [from_name, ev_badge])
		var ev_into: Array[String] = []
		for oc_raw in state.data.cards:
			var oc: Dictionary = oc_raw
			if String(oc.get("evolves_from", "")) == cid:
				ev_into.append(String(oc.get("name", oc.get("id", ""))))
		if not ev_into.is_empty():
			struct_lines.append("Evolves Into: %s" % ", ".join(ev_into))
		var hs_b := int(card.get("max_hand_size_bonus", card.get("hand_size_bonus", 0)))
		if hs_b > 0:
			struct_lines.append("Storage Capacity: +%d Max Hand Size per level while built!" % hs_b)
		var fs_b := int(card.get("food_storage_cap", card.get("food_storage", 0)))
		if fs_b > 0:
			struct_lines.append("Food Storage: +%d Food Storage Cap per level (prevents Ages 2–8 spoilage)." % fs_b)
		if not struct_lines.is_empty():
			_add_inspect_block(card_inspect_details_box, "Structure Progression & Capacity", "\n".join(struct_lines), Color(0.48, 0.94, 0.98))

		# Compatible Map Resources across ALL 12 Ages!
		var compat_res: Array[String] = []
		for fid_chk in HexMap.get_all_bountiful_feature_ids():
			if HexMap.is_building_compatible_with_feature(fid_chk, cid):
				var fi := HexMap.get_feature_info(fid_chk)
				compat_res.append("%s (%s)" % [String(fi["name"]), String(fi["short_tag"])])
		if not compat_res.is_empty():
			_add_inspect_block(card_inspect_details_box, "Compatible Map Resources (Preserves & Harnesses)", ", ".join(compat_res) + "\n⚠ Building on unlisted resources destroys them!", Color(0.46, 0.96, 0.62))

		# Adjacency Synergies (both received & granted, prioritizing partners ALREADY ON MAP!)
		var active_syn_lines: Array[String] = []
		var other_syn_lines: Array[String] = []
		for oc_raw in state.data.cards:
			var oc: Dictionary = oc_raw
			var other_id := String(oc.get("id", ""))
			if String(oc.get("type", "")) != "STRUCTURE" or other_id.is_empty():
				continue
			var on_map_n := int(built_map.get(other_id, 0))
			var map_tag := "  [★ ON MAP ×%d]" % on_map_n if on_map_n > 0 else ""
			var s_self := HexMap._evaluate_pair_synergy(cid, other_id)
			if not s_self.is_empty():
				var line := ("★ " if on_map_n > 0 else "• ") + "Adjacent to %s%s → %s" % [String(oc["name"]), map_tag, String(s_self["text"])]
				if on_map_n > 0:
					active_syn_lines.append(line)
				else:
					other_syn_lines.append(line)
			var s_grant := HexMap._evaluate_pair_synergy(other_id, cid)
			if not s_grant.is_empty():
				var line2 := ("★ " if on_map_n > 0 else "• ") + "Boosts adjacent %s%s → %s" % [String(oc["name"]), map_tag, String(s_grant["text"])]
				if on_map_n > 0:
					active_syn_lines.append(line2)
				else:
					other_syn_lines.append(line2)
		var syn_lines: Array[String] = []
		syn_lines.append_array(active_syn_lines)
		syn_lines.append_array(other_syn_lines)
		if not syn_lines.is_empty():
			var syn_hdr := "Hex Adjacency Synergies (%d Active on Map!)" % active_syn_lines.size() if not active_syn_lines.is_empty() else "Hex Adjacency Synergies"
			_add_inspect_block(card_inspect_details_box, syn_hdr, "\n".join(syn_lines), Color(0.46, 0.96, 0.66) if not active_syn_lines.is_empty() else Color(1.0, 0.86, 0.36))

	# Show Play / Arm & Outdated Card Recycle buttons only when inspected from active hand
	var from_hand := hand_idx >= 0 and hand_idx < state.deck.hand.size() and not state.in_shop_phase
	card_inspect_play_btn.visible = from_hand
	if card_inspect_recycle_btn != null:
		card_inspect_recycle_btn.visible = false
	if from_hand:
		var is_struct := ctype == "STRUCTURE"
		var can_use := (state.ap >= int(card.get("ap_cost", 1)) and state.can_afford(rcost)) if is_struct else bool(state.can_play_card(hand_idx)["ok"])
		card_inspect_play_btn.disabled = not can_use
		card_inspect_play_btn.text = "ARM TO BUILD ▶" if is_struct else "PLAY CARD ▶"
		if card_inspect_recycle_btn != null:
			var rinfo := state.get_recycle_info(hand_idx)
			if bool(rinfo.get("can_recycle", false)):
				card_inspect_recycle_btn.visible = true
				card_inspect_recycle_btn.text = String(rinfo["label"])
				card_inspect_recycle_btn.tooltip_text = String(rinfo["reason"])
				card_inspect_recycle_btn.disabled = state.ap < int(rinfo.get("ap_cost", 0))
				ThemeFactory.apply_button_style(card_inspect_recycle_btn, "danger" if bool(rinfo.get("is_burden", false)) else "emerald")

	card_inspect_backdrop.visible = true


func trigger_summary_rematch() -> void:
	if summary_modal == null or not summary_modal.visible:
		return
	if sfx != null:
		sfx.play("click", 0.03)
	summary_modal.visible = false
	var s_dict := _last_ended_summary
	var rid := String(s_dict.get("region_id", String(state.current_region.get("id", "")) if state != null else ""))
	var atier := int(s_dict.get("ascension_tier", state.ascension_tier if state != null else 0))
	var rseed := int(s_dict.get("run_seed", state.run_seed if state != null else 0))
	var slbl := String(s_dict.get("run_seed_label", state.run_seed_label if state != null else ""))
	var is_d := bool(s_dict.get("is_daily_run", state.is_daily_run if state != null else false))
	rematch_run_requested.emit(rid, atier, rseed, slbl, is_d)


func trigger_summary_genome() -> void:
	if summary_modal == null or not summary_modal.visible:
		return
	if sfx != null:
		sfx.play("dna", 0.02)
	summary_modal.visible = false
	open_genome_requested.emit()


func switch_deck_tab(tab_id: String) -> void:
	if deck_modal == null or state == null:
		return
	if _deck_modal_tab == tab_id:
		return
	if sfx != null:
		sfx.play("click", 0.03)
	_deck_modal_tab = tab_id
	_refresh_deck_modal()


func _open_deck_viewer(tab: String = "full") -> void:
	if deck_modal == null or state == null:
		return
	if sfx != null:
		sfx.play("click", 0.03)
	_deck_modal_tab = tab
	_deck_modal_filter = "all"
	deck_modal.visible = true
	_refresh_deck_modal()


func _refresh_deck_modal() -> void:
	if deck_modal == null or state == null:
		return
	for ch in deck_tabs_box.get_children():
		deck_tabs_box.remove_child(ch)
		ch.queue_free()
	for ch in deck_cards_grid.get_children():
		deck_cards_grid.remove_child(ch)
		ch.queue_free()

	var full_count := state.deck.get_all_deck_cards().size()
	var tabs := [
		{"id": "full", "label": "[1] Full Deck (%d)" % full_count},
		{"id": "draw", "label": "[2] Draw Pile (%d)" % state.deck.draw_pile.size()},
		{"id": "discard", "label": "[3] Discard Pile (%d)" % state.deck.discard_pile.size()},
		{"id": "burned", "label": "[4] Burned (%d)" % state.deck.exhaust_pile.size()},
	]
	for tb in tabs:
		var tid := String(tb["id"])
		var btn := Button.new()
		btn.name = "DeckTab_%s" % tid
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = String(tb["label"])
		ThemeFactory.apply_button_style(btn, "gold" if _deck_modal_tab == tid else "stone")
		btn.pressed.connect(func(): switch_deck_tab(tid))
		deck_tabs_box.add_child(btn)

	# Analyze active deck composition, Era Modernity curve & AT-RISK Horizon Threat Counters!
	var all_active := state.deck.get_all_deck_cards()
	var proj_ctx := state.get_projected_threat_context()
	var cnt_struct := 0
	var cnt_policy := 0
	var cnt_counter := 0
	var cnt_relic := 0
	var cnt_burden := 0
	var cnt_outdated := 0
	var cnt_modern := 0
	var cnt_threat_answers := 0
	for cid_all in all_active:
		var c_all := state.data.get_card(cid_all)
		var ct_all := String(c_all.get("type", "STRUCTURE"))
		match ct_all:
			"STRUCTURE": cnt_struct += 1
			"POLICY": cnt_policy += 1
			"COUNTERMEASURE": cnt_counter += 1
			"RELIC": cnt_relic += 1
			"BURDEN": cnt_burden += 1
		if ct_all != "RELIC" and ct_all != "BURDEN" and int(c_all.get("age", 1)) < state.current_age:
			cnt_outdated += 1
		elif ct_all != "BURDEN":
			cnt_modern += 1
		if not state.get_card_threat_counter_tags(c_all, proj_ctx).is_empty():
			cnt_threat_answers += 1

	if deck_summary_row != null:
		for ch in deck_summary_row.get_children():
			deck_summary_row.remove_child(ch)
			ch.queue_free()
		var filters: Array = [
			{"id": "all", "label": "All (%d)" % full_count, "style": "stone"},
			{"id": "structure", "label": "Structures (%d)" % cnt_struct, "style": "stone"},
			{"id": "action", "label": "Policies & Counters (%d)" % (cnt_policy + cnt_counter), "style": "stone"},
		]
		if cnt_threat_answers > 0:
			filters.append({"id": "threat_counter", "label": "★ Counters (%d)" % cnt_threat_answers, "style": "emerald"})
		if cnt_relic > 0:
			filters.append({"id": "relic", "label": "★ Relics (%d)" % cnt_relic, "style": "stone"})
		if cnt_outdated > 0:
			filters.append({"id": "outdated", "label": "↻ Outdated (%d)" % cnt_outdated, "style": "cyan"})
		if cnt_burden > 0:
			filters.append({"id": "burden", "label": "⚠ Burdens (%d)" % cnt_burden, "style": "danger"})
		for flt in filters:
			var fid := String(flt["id"])
			var fbtn := Button.new()
			fbtn.name = "DeckFilter_%s" % fid
			fbtn.focus_mode = Control.FOCUS_NONE
			fbtn.text = String(flt["label"])
			fbtn.custom_minimum_size = Vector2(0, 24)
			fbtn.add_theme_font_size_override("font_size", 11)
			ThemeFactory.apply_button_style(fbtn, "gold" if _deck_modal_filter == fid else String(flt["style"]))
			if fid == "outdated":
				fbtn.tooltip_text = "Filter to cards from earlier Ages — recycle them in Hand for 0 AP (+Materials & +5%% GA)!"
			elif fid == "threat_counter":
				fbtn.tooltip_text = "Filter to cards in your deck that directly counter a currently visible AT-RISK Extinction Horizon threat!"
			fbtn.pressed.connect(func():
				if sfx != null:
					sfx.play("click", 0.03)
				_deck_modal_filter = fid
				_refresh_deck_modal()
			)
			deck_summary_row.add_child(fbtn)

	if deck_curve_bar != null:
		for ch in deck_curve_bar.get_children():
			deck_curve_bar.remove_child(ch)
			ch.queue_free()
		var tot_f := maxf(1.0, float(all_active.size()))
		var mod_pct := int(round(float(cnt_modern) / tot_f * 100.0))
		var out_pct := int(round(float(cnt_outdated) / tot_f * 100.0))
		var curve_lbl := Label.new()
		curve_lbl.text = "ERA HEALTH · Age %d Modern: %d%%" % [state.current_age, mod_pct]
		curve_lbl.add_theme_font_size_override("font_size", 11)
		curve_lbl.add_theme_color_override("font_color", Color(0.56, 0.94, 0.72) if mod_pct >= 65 else (Color(0.98, 0.84, 0.44) if mod_pct >= 40 else Color(1.0, 0.56, 0.46)))
		deck_curve_bar.add_child(curve_lbl)

		var bar_wrap := HBoxContainer.new()
		bar_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar_wrap.custom_minimum_size = Vector2(180, 9)
		bar_wrap.add_theme_constant_override("separation", 2)
		deck_curve_bar.add_child(bar_wrap)

		var segs := [
			{"cnt": cnt_modern, "col": Color(0.32, 0.88, 0.62, 0.95)},
			{"cnt": cnt_outdated, "col": Color(0.92, 0.68, 0.24, 0.92)},
			{"cnt": cnt_burden, "col": Color(0.92, 0.30, 0.48, 0.95)},
		]
		for sg in segs:
			var scnt := int(sg["cnt"])
			if scnt <= 0:
				continue
			var seg_rect := ColorRect.new()
			seg_rect.color = sg["col"]
			seg_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			seg_rect.size_flags_stretch_ratio = float(scnt)
			seg_rect.custom_minimum_size = Vector2(4, 9)
			bar_wrap.add_child(seg_rect)

		var tail_lbl := Label.new()
		var tail_status := "⚠ %d Burden" % cnt_burden if cnt_burden > 0 else ("↻ Recycle in Hand" if cnt_outdated > 0 else "Lean Deck ✓")
		tail_lbl.text = "Outdated: %d%% · %s" % [out_pct, tail_status]
		tail_lbl.add_theme_font_size_override("font_size", 11)
		tail_lbl.add_theme_color_override("font_color", Color(0.98, 0.64, 0.54) if cnt_burden > 0 else (Color(0.96, 0.80, 0.42) if cnt_outdated > 0 else Color(0.56, 0.96, 0.72)))
		deck_curve_bar.add_child(tail_lbl)

	var dfc := state.get_draw_pile_forecast()
	var fc_tail := "  ·  Next Dawn: Draw %d/%d" % [int(dfc["next_draw"]), int(dfc["max_hand"])]
	if int(dfc["counter_cards"]) > 0:
		fc_tail += " (★ %d%% AT-RISK Counter odds)" % int(dfc["counter_draw_pct"])

	var entries: Array = [] # Array of {cid: String, zone: String}
	match _deck_modal_tab:
		"full":
			deck_subtitle_lbl.text = "Full Active Deck (%d cards — excludes %d Burned)%s. Click any card to enlarge." % [
				full_count, state.deck.exhaust_pile.size(), fc_tail
			]
			for cid in state.deck.draw_pile:
				entries.append({"cid": cid, "zone": "DRAW"})
			for cid in state.deck.hand:
				entries.append({"cid": cid, "zone": "HAND"})
			for cid in state.deck.discard_pile:
				entries.append({"cid": cid, "zone": "DISCARD"})
			entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				var na := String(state.data.get_card(String(a["cid"])).get("name", a["cid"]))
				var nb := String(state.data.get_card(String(b["cid"])).get("name", b["cid"]))
				if na == nb:
					return String(a["zone"]) < String(b["zone"])
				return na < nb
			)
		"draw":
			deck_subtitle_lbl.text = "Draw Pile (%d cards, alphabetical)%s. Click any card to enlarge." % [state.deck.draw_pile.size(), fc_tail]
			var sorted_draw: Array[String] = state.deck.draw_pile.duplicate()
			sorted_draw.sort_custom(func(a: String, b: String) -> bool:
				return String(state.data.get_card(a).get("name", a)) < String(state.data.get_card(b).get("name", b))
			)
			for cid in sorted_draw:
				entries.append({"cid": cid, "zone": "DRAW"})
		"discard":
			deck_subtitle_lbl.text = "Discard Pile (%d cards) — Played repeatable cards & cycling policies waiting to shuffle back into your Draw Pile." % state.deck.discard_pile.size()
			for cid in state.deck.discard_pile:
				entries.append({"cid": cid, "zone": "DISCARD"})
		"burned":
			deck_subtitle_lbl.text = "Burned / Exhausted Pile (%d cards) — One-time structures & countermeasures permanently burned for this run." % state.deck.exhaust_pile.size()
			for cid in state.deck.exhaust_pile:
				entries.append({"cid": cid, "zone": "BURNED"})

	# Apply active Quick-Filter!
	if _deck_modal_filter != "all":
		var filtered: Array = []
		for ent in entries:
			var fc := state.data.get_card(String(ent["cid"]))
			var ft := String(fc.get("type", "STRUCTURE"))
			var fage := int(fc.get("age", 1))
			var keep := false
			match _deck_modal_filter:
				"structure": keep = (ft == "STRUCTURE")
				"action": keep = (ft == "POLICY" or ft == "COUNTERMEASURE")
				"threat_counter": keep = not state.get_card_threat_counter_tags(fc, proj_ctx).is_empty()
				"relic": keep = (ft == "RELIC")
				"outdated": keep = (ft != "RELIC" and ft != "BURDEN" and fage < state.current_age)
				"burden": keep = (ft == "BURDEN")
			if keep:
				filtered.append(ent)
		entries = filtered

	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No cards match this pile & filter right now."
		empty_lbl.add_theme_font_size_override("font_size", 15)
		empty_lbl.add_theme_color_override("font_color", Color(0.75, 0.72, 0.66))
		deck_cards_grid.add_child(empty_lbl)
		return

	for entry in entries:
		var cid := String(entry["cid"])
		var zone := String(entry["zone"])
		var card := state.data.get_card(cid)
		var slot := VBoxContainer.new()
		slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(216, 0)
		slot.add_theme_constant_override("separation", 4)
		deck_cards_grid.add_child(slot)

		var c_tags := state.get_card_threat_counter_tags(card, proj_ctx)
		if not c_tags.is_empty():
			var c_pill := ThemeFactory.make_chip("★ COUNTERS: " + c_tags[0], Color(0.08, 0.24, 0.16, 0.94), Color(0.42, 0.96, 0.68, 0.85), Color(0.78, 1.0, 0.86), 9, 6, 2)
			c_pill.custom_minimum_size = Vector2(216, 20)
			var c_lbl := c_pill.get_node_or_null("Label") as Label
			if c_lbl != null:
				c_lbl.clip_text = true
				c_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				c_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slot.add_child(c_pill)
		elif cnt_threat_answers > 0:
			var pad := Control.new()
			pad.custom_minimum_size = Vector2(216, 20)
			slot.add_child(pad)

		var cw := CardWidget.new()
		cw.setup(-1, card, false, true, 99, {}, state.data, state.population.cohort_scale, state.current_age)
		cw.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if not c_tags.is_empty():
			cw.set_counter_tags(c_tags)
		cw.card_inspect_requested.connect(_open_card_inspector)
		cw.card_clicked.connect(func(_idx: int): _open_card_inspector(card, -1))
		slot.add_child(cw)

		var tag := Label.new()
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_font_size_override("font_size", 11)
		var ctype_e := String(card.get("type", "STRUCTURE"))
		var cage_e := int(card.get("age", 1))
		var is_outdated_e := (ctype_e != "RELIC" and ctype_e != "BURDEN" and cage_e < state.current_age)
		var out_suffix := ("  ·  ↻ Age %d" % cage_e) if is_outdated_e else ""
		match zone:
			"DRAW":
				tag.text = "• IN DRAW PILE" + out_suffix
				tag.add_theme_color_override("font_color", Color(1.0, 0.86, 0.44))
			"HAND":
				tag.text = "• IN HAND" + out_suffix
				tag.add_theme_color_override("font_color", Color(0.46, 0.96, 0.68))
			"DISCARD":
				tag.text = "• IN DISCARD" + out_suffix
				tag.add_theme_color_override("font_color", Color(0.62, 0.84, 1.0))
			"BURNED":
				tag.text = "• BURNED"
				tag.add_theme_color_override("font_color", Color(1.0, 0.52, 0.42))
		slot.add_child(tag)


func _on_deck_reshuffled(card_count: int) -> void:
	if shuffle_fx_layer == null or draw_pile_btn == null or discard_pile_btn == null:
		return
	var from_rect := discard_pile_btn.get_global_rect()
	var to_rect := draw_pile_btn.get_global_rect()
	var from_pt := from_rect.get_center() if from_rect.size.x > 1.0 else Vector2(400.0, size.y - 290.0)
	var to_pt := to_rect.get_center() if to_rect.size.x > 1.0 else Vector2(280.0, size.y - 290.0)

	# 1. Floating celebratory Shuffle Banner rising smoothly above the Draw/Discard strip
	var banner := PanelContainer.new()
	banner.name = "ShuffleBannerFX"
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("panel", ThemeFactory.stone_panel(Color(0.14, 0.11, 0.08, 0.96), Color(1.0, 0.82, 0.34, 1.0), 10))
	var blbl := Label.new()
	blbl.text = "SHUFFLED %d CARD%s   (DISCARD → DRAW)" % [card_count, "" if card_count == 1 else "S"]
	blbl.add_theme_font_size_override("font_size", 13)
	blbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56))
	banner.add_child(blbl)
	shuffle_fx_layer.add_child(banner)
	var b_start := Vector2((from_pt.x + to_pt.x) * 0.5 - 155.0, minf(from_pt.y, to_pt.y) - 122.0)
	banner.position = b_start
	var btw := create_tween()
	btw.set_parallel(true)
	btw.tween_property(banner, "position:y", b_start.y - 34.0, 1.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	btw.tween_property(banner, "modulate:a", 0.0, 0.45).set_delay(0.95)
	btw.chain().tween_callback(banner.queue_free)

	# 2. Staggered glowing miniature card-backs arcing from Discard -> Draw with 360-deg spin!
	var fly_count := clampi(card_count, 3, 7)
	for i in range(fly_count):
		var cback := _make_mini_card_back()
		shuffle_fx_layer.add_child(cback)
		var half_sz := cback.size * 0.5
		cback.pivot_offset = half_sz
		var start_pos := from_pt - half_sz + Vector2(float(i - fly_count / 2) * 3.0, 0.0)
		var end_pos := to_pt - half_sz
		var ctrl_pos := (start_pos + end_pos) * 0.5 + Vector2(0.0, -112.0 - float(i) * 14.0)
		cback.position = start_pos
		cback.rotation_degrees = -22.0 + float(i) * 7.5
		cback.scale = Vector2(0.76, 0.76)

		var delay := float(i) * 0.065
		var dur := 0.52
		var tw := create_tween()
		if delay > 0.0:
			tw.tween_interval(delay)
		tw.tween_method(func(t: float):
			if not is_instance_valid(cback):
				return
			var omt := 1.0 - t
			cback.position = omt * omt * start_pos + 2.0 * omt * t * ctrl_pos + t * t * end_pos
			cback.rotation_degrees = lerpf(-22.0 + float(i) * 7.5, 360.0, t)
			var sc := 0.78 + sin(t * PI) * 0.36
			cback.scale = Vector2(sc, sc)
		, 0.0, 1.0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(func():
			if is_instance_valid(cback):
				cback.queue_free()
			if is_instance_valid(draw_pile_btn):
				draw_pile_btn.pivot_offset = draw_pile_btn.size * 0.5
				var ptw := create_tween()
				ptw.tween_property(draw_pile_btn, "scale", Vector2(1.16, 1.16), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				ptw.tween_property(draw_pile_btn, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		)


func _make_mini_card_back() -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(38, 54)
	p.size = Vector2(38, 54)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.13, 0.10, 0.98)
	sb.border_color = Color(1.0, 0.84, 0.36, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(1.0, 0.78, 0.25, 0.38)
	sb.shadow_size = 6
	p.add_theme_stylebox_override("panel", sb)

	var emblem := Label.new()
	emblem.text = "★"
	emblem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	emblem.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	emblem.add_theme_font_size_override("font_size", 18)
	emblem.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
	p.add_child(emblem)
	return p


func _refresh_dev_panel() -> void:
	if dev_ages_box == null or state == null:
		return
	for ch in dev_ages_box.get_children():
		ch.queue_free()
	for age_dict in state.data.ages:
		var aid := int(age_dict["id"])
		var aname := String(age_dict["name"]).replace(" Age", "")
		var clabel := String(age_dict.get("cohort_label", "1x")).split(" ")[0]
		var is_globe_age := bool(age_dict.get("planet_globe", false))
		var impl := bool(age_dict.get("implemented", true))
		var is_cur := state.current_age == aid
		var b := Button.new()
		b.name = "DevAgeBtn_%d" % aid
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 12)
		if impl:
			var g_tag := " [GLOBE]" if is_globe_age else ""
			b.text = "A%d %s (%s)%s%s" % [aid, aname, clabel, g_tag, " ✓" if is_cur else ""]
			ThemeFactory.apply_button_style(b, "gold" if is_cur else "emerald")
			b.pressed.connect(func():
				armed_card_index = -1
				card_selected_for_preview.emit(-1)
				state.debug_jump_to_age(aid)
				_refresh_dev_panel()
			)
		else:
			b.text = "A%d %s (Soon)" % [aid, aname]
			b.disabled = true
			ThemeFactory.apply_button_style(b, "stone")
		dev_ages_box.add_child(b)


func open_soul_chronicle() -> void:
	if soul_modal == null or state == null:
		return
	soul_modal.visible = not soul_modal.visible
	if sfx != null:
		sfx.play("click", 0.03 if soul_modal.visible else -0.05)
	if soul_modal.visible:
		_refresh_soul_modal()


func open_era_vignette(vignette: Dictionary) -> void:
	if vignette_modal == null or vignette.is_empty():
		return
	var v_age := int(vignette.get("age", state.current_age if state != null else 1))
	var art_key := String(vignette.get("art_key", "hearth_fire"))
	var hero_accent := Color(0.46, 0.94, 1.0) if v_age >= 9 else Color(0.96, 0.80, 0.36)
	if vignette_hero_art != null:
		vignette_hero_art.setup_hero_banner(art_key, hero_accent, 156.0)
	vignette_epoch_lbl.text = String(vignette.get("epoch", "A NEW AGE")).to_upper()
	vignette_headline_lbl.text = String(vignette.get("headline", "A New Chapter"))
	vignette_prose_lbl.text = String(vignette.get("prose", ""))
	var ret_txt := String(vignette.get("retired", ""))
	vignette_retired_pill.visible = not ret_txt.is_empty()
	vignette_retired_lbl.text = ret_txt
	var awk_txt := String(vignette.get("awakened", ""))
	vignette_awakened_pill.visible = not awk_txt.is_empty()
	vignette_awakened_lbl.text = awk_txt
	vignette_modal.visible = true


func _add_ethos_axis_row(pos_name: String, neg_name: String, value: int, pos_col: Color, neg_col: Color) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.tooltip_text = "Civilization Ethos Axis (-10 to +10)\nReach -3 for %s Doctrine or +3 for %s Doctrine." % [neg_name, pos_name]
	soul_ethos_box.add_child(row)

	var hdr := HBoxContainer.new()
	row.add_child(hdr)

	var l_neg := Label.new()
	l_neg.text = "%s%s" % [neg_name, " ★" if value <= -3 else ""]
	l_neg.add_theme_font_size_override("font_size", 11)
	l_neg.add_theme_color_override("font_color", neg_col if value < 0 else Color(0.64, 0.62, 0.58))
	hdr.add_child(l_neg)

	var mid := Label.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if value == 0:
		mid.text = "Neutral (0)"
	elif value >= 3:
		mid.text = "+%d · ★ Doctrine" % value
	elif value <= -3:
		mid.text = "%d · ★ Doctrine" % value
	else:
		mid.text = "%+d" % value
	ThemeFactory.apply_bold_font(mid, 11, pos_col if value >= 3 else (neg_col if value <= -3 else Color(0.84, 0.80, 0.72)))
	hdr.add_child(mid)

	var l_pos := Label.new()
	l_pos.text = "%s%s" % ["★ " if value >= 3 else "", pos_name]
	l_pos.add_theme_font_size_override("font_size", 11)
	l_pos.add_theme_color_override("font_color", pos_col if value > 0 else Color(0.64, 0.62, 0.58))
	hdr.add_child(l_pos)

	var meter := HBoxContainer.new()
	meter.add_theme_constant_override("separation", 0)
	meter.custom_minimum_size = Vector2(0, 9)
	row.add_child(meter)

	var bg_col := Color(0.05, 0.055, 0.075, 0.96)
	var bdr_col := Color(0.36, 0.34, 0.32, 0.45)

	var left_bar := ProgressBar.new()
	left_bar.name = "NegBar"
	left_bar.show_percentage = false
	left_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left_bar.custom_minimum_size = Vector2(0, 7)
	left_bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN
	left_bar.min_value = 0.0
	left_bar.max_value = 10.0
	left_bar.value = float(maxi(0, -value))
	var l_bg := StyleBoxFlat.new()
	l_bg.bg_color = bg_col
	l_bg.border_color = bdr_col
	l_bg.set_border_width_all(1)
	l_bg.border_width_right = 0
	l_bg.corner_radius_top_left = 3
	l_bg.corner_radius_bottom_left = 3
	var l_fill := StyleBoxFlat.new()
	l_fill.bg_color = neg_col
	l_fill.corner_radius_top_left = 2
	l_fill.corner_radius_bottom_left = 2
	left_bar.add_theme_stylebox_override("background", l_bg)
	left_bar.add_theme_stylebox_override("fill", l_fill)
	meter.add_child(left_bar)

	var center_tick := ColorRect.new()
	center_tick.name = "NeutralTick"
	center_tick.custom_minimum_size = Vector2(2, 11)
	center_tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center_tick.color = Color(0.92, 0.86, 0.72, 0.85)
	meter.add_child(center_tick)

	var right_bar := ProgressBar.new()
	right_bar.name = "PosBar"
	right_bar.show_percentage = false
	right_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right_bar.custom_minimum_size = Vector2(0, 7)
	right_bar.fill_mode = ProgressBar.FILL_BEGIN_TO_END
	right_bar.min_value = 0.0
	right_bar.max_value = 10.0
	right_bar.value = float(maxi(0, value))
	var r_bg := StyleBoxFlat.new()
	r_bg.bg_color = bg_col
	r_bg.border_color = bdr_col
	r_bg.set_border_width_all(1)
	r_bg.border_width_left = 0
	r_bg.corner_radius_top_right = 3
	r_bg.corner_radius_bottom_right = 3
	var r_fill := StyleBoxFlat.new()
	r_fill.bg_color = pos_col
	r_fill.corner_radius_top_right = 2
	r_fill.corner_radius_bottom_right = 2
	right_bar.add_theme_stylebox_override("background", r_bg)
	right_bar.add_theme_stylebox_override("fill", r_fill)
	meter.add_child(right_bar)


func _refresh_soul_modal() -> void:
	if soul_modal == null or state == null or state.soul == null:
		return
	var age_data := state.data.get_age(state.current_age)
	var prof := state.get_era_resource_profile()
	soul_title_lbl.text = state.get_civilization_title()
	soul_sub_lbl.text = "Age %d — %s  ·  Birthplace: %s  ·  Seed: %s  ·  Turn %d  ·  Resources: %s, %s, %s" % [
		state.current_age,
		String(age_data.get("name", "Dawn Age")),
		String(state.current_region.get("name", "Earth")),
		state.get_seed_display_text(),
		state.turn_number,
		String(prof["food_name"]),
		String(prof["mat_name"]),
		String(prof["ins_name"]),
	]

	if soul_timeline_box != null:
		for ch in soul_timeline_box.get_children():
			ch.queue_free()
		var age_turn_map: Dictionary = {1: 1}
		for ent in state.soul.chronicle:
			var ea := int(ent.get("age", 1))
			var et := int(ent.get("turn", 1))
			if not age_turn_map.has(ea) or et < int(age_turn_map[ea]):
				age_turn_map[ea] = et
		var civ_t_now := state.get_civilization_title()
		for aid in range(1, 13):
			var ad := state.data.get_age(aid)
			var aname := String(ad.get("name", "Age %d" % aid))
			var reached := aid <= state.current_age
			var is_cur := aid == state.current_age
			var eb := Button.new()
			eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			eb.custom_minimum_size = Vector2(0, 26)
			eb.add_theme_font_size_override("font_size", 10)
			if is_cur:
				eb.text = "★ A%d" % aid
				ThemeFactory.apply_button_style(eb, "gold")
			elif reached:
				eb.text = "✓ A%d" % aid
				ThemeFactory.apply_button_style(eb, "emerald")
			else:
				eb.text = "A%d" % aid
				ThemeFactory.apply_button_style(eb, "ghost")
				eb.disabled = true
			var t_str := (" (Entered Turn %d)" % int(age_turn_map[aid])) if age_turn_map.has(aid) else (" (Current Era)" if is_cur else " (Upcoming Era)")
			var earth_tag := " · 3D Planet Earth" if aid >= 9 else ""
			eb.tooltip_text = "Age %d — %s%s%s%s" % [
				aid, aname, t_str, earth_tag,
				"\nClick to re-read this Era's Awakening Prologue!" if reached else ""
			]
			if reached:
				var cap_aid := aid
				var cap_civ := civ_t_now
				eb.pressed.connect(func():
					if sfx != null:
						sfx.play("click", 0.03)
					open_era_vignette(CivilizationSoul.get_era_vignette(cap_aid, cap_civ))
				)
			soul_timeline_box.add_child(eb)

	for ch in soul_ethos_box.get_children():
		ch.queue_free()
	_add_ethos_axis_row("Earth Stewards (+3)", "Titan Extractors (-3)", state.soul.stewardship, Color(0.36, 0.94, 0.64), Color(1.0, 0.62, 0.32))
	_add_ethos_axis_row("Solidarity (+3)", "Vanguard Ambition (-3)", state.soul.solidarity, Color(0.54, 0.90, 1.0), Color(0.96, 0.56, 0.84))
	_add_ethos_axis_row("Keepers of Memory (+3)", "Frontier Pioneers (-3)", state.soul.tradition, Color(1.0, 0.86, 0.44), Color(0.56, 0.82, 1.0))

	for ch in soul_doctrines_box.get_children():
		ch.queue_free()
	var docs := state.soul.get_active_doctrines()
	if docs.is_empty():
		var hint := Label.new()
		hint.text = "No Doctrine awakened yet — build signature structures or make defining dilemma choices to reach ±3 on any Ethos axis."
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size = Vector2(460, 0)
		hint.add_theme_font_size_override("font_size", 11)
		hint.add_theme_color_override("font_color", Color(0.72, 0.70, 0.66))
		soul_doctrines_box.add_child(hint)
	else:
		for d in docs:
			var dc: Color = d["color"] as Color
			var chip := ThemeFactory.make_chip("★ %s: %s" % [String(d["name"]), String(d["effect_short"])], Color(dc.r * 0.20, dc.g * 0.20, dc.b * 0.22, 0.94), Color(dc.r, dc.g, dc.b, 0.86), dc.lightened(0.22), 10, 8, 3)
			soul_doctrines_box.add_child(chip)

	for ch in soul_geniuses_box.get_children():
		ch.queue_free()
	if state.population.geniuses.is_empty():
		var ng := Label.new()
		ng.text = "No Living Named Geniuses currently walk among your people.\nBuild Storyteller Circles, Libraries, Universities, or nurture prodigies in Dilemmas — Living Geniuses radiate powerful passive Auras while alive, or can be sacrificed to shatter Tech Breakthrough Walls!"
		ng.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ng.add_theme_font_size_override("font_size", 11)
		ng.add_theme_color_override("font_color", Color(0.76, 0.72, 0.82))
		soul_geniuses_box.add_child(ng)
	else:
		for g in state.population.geniuses:
			var gn := String(g["name"])
			var gd := String(g["discipline"])
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.10, 0.08, 0.15, 0.94), Color(0.84, 0.64, 1.0, 0.80), true, 6, 10, 7))
			soul_geniuses_box.add_child(card)
			var gcv := VBoxContainer.new()
			gcv.add_theme_constant_override("separation", 2)
			card.add_child(gcv)
			var gl1 := Label.new()
			gl1.text = "★ %s  [%s]" % [gn, gd]
			ThemeFactory.apply_bold_font(gl1, 12, Color(1.0, 0.90, 0.56))
			gcv.add_child(gl1)
			var gl2 := Label.new()
			gl2.text = PopulationManager.get_genius_aura_text(gd)
			gl2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			gl2.add_theme_font_size_override("font_size", 11)
			gl2.add_theme_color_override("font_color", Color(0.62, 0.96, 0.82))
			gcv.add_child(gl2)
			var gl3 := Label.new()
			gl3.text = CivilizationSoul.get_genius_quote(gn, gd)
			gl3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			gl3.add_theme_font_size_override("font_size", 10)
			gl3.add_theme_color_override("font_color", Color(0.84, 0.80, 0.90))
			gcv.add_child(gl3)

	for ch in soul_chronicle_box.get_children():
		ch.queue_free()
	var entries: Array = state.soul.chronicle
	if entries.is_empty():
		var ce := Label.new()
		ce.text = "Your chronicle has only just begun."
		ce.add_theme_color_override("font_color", Color(0.72, 0.70, 0.66))
		soul_chronicle_box.add_child(ce)
	else:
		# Show newest chapters first so the player's latest historic moments shine immediately!
		for idx in range(entries.size() - 1, -1, -1):
			var ent: Dictionary = entries[idx]
			var kind := String(ent.get("kind", "era"))
			var kcol := Color(0.96, 0.82, 0.40)
			var ktag := "CHAPTER"
			match kind:
				"era":
					kcol = Color(1.0, 0.86, 0.42)
					ktag = "EPOCH"
				"genius":
					kcol = Color(0.82, 0.64, 1.0)
					ktag = "GENIUS"
				"ethos":
					kcol = Color(0.42, 0.94, 0.72)
					ktag = "DOCTRINE"
				"golden_age":
					kcol = Color(1.0, 0.92, 0.44)
					ktag = "GOLDEN AGE"
				"filter":
					kcol = Color(0.46, 0.88, 1.0)
					ktag = "FILTER DEFIED"
				"dilemma":
					kcol = Color(1.0, 0.68, 0.40)
					ktag = "CHOICE"

			var entry_card := PanelContainer.new()
			entry_card.add_theme_stylebox_override("panel", ThemeFactory.accent_card(Color(0.075, 0.080, 0.102, 0.92), Color(kcol.r, kcol.g, kcol.b, 0.72), true, 6, 11, 7))
			soul_chronicle_box.add_child(entry_card)

			var evb := VBoxContainer.new()
			evb.add_theme_constant_override("separation", 3)
			entry_card.add_child(evb)

			var eh := HBoxContainer.new()
			eh.add_theme_constant_override("separation", 8)
			evb.add_child(eh)
			eh.add_child(ThemeFactory.make_chip("A%d · T%d · %s" % [int(ent.get("age", 1)), int(ent.get("turn", 1)), ktag], Color(kcol.r * 0.18, kcol.g * 0.18, kcol.b * 0.20, 0.92), Color(kcol.r, kcol.g, kcol.b, 0.65), kcol, 9, 6, 1))
			var tl := Label.new()
			tl.text = String(ent.get("title", ""))
			tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ThemeFactory.apply_bold_font(tl, 12, Color(0.98, 0.94, 0.84))
			eh.add_child(tl)

			var bl := Label.new()
			bl.text = String(ent.get("body", ""))
			bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bl.add_theme_font_size_override("font_size", 11)
			bl.add_theme_color_override("font_color", Color(0.84, 0.82, 0.76))
			evb.add_child(bl)


func _sync_modal_dim_backdrop() -> void:
	if modal_dim_backdrop == null:
		return
	var any_open := (
		(shop_modal != null and shop_modal.visible)
		or (tech_modal != null and tech_modal.visible)
		or (deck_modal != null and deck_modal.visible)
		or (soul_modal != null and soul_modal.visible)
		or (vignette_modal != null and vignette_modal.visible)
		or (dilemma_modal != null and dilemma_modal.visible)
		or (reform_modal != null and reform_modal.visible)
		or (summary_modal != null and summary_modal.visible)
		or (dependent_modal != null and dependent_modal.visible)
	)
	modal_dim_backdrop.visible = any_open
	if any_open and _hand_hovered_index >= 0:
		_hand_hovered_index = -1
		_layout_hand_cards(-1, false)


func _make_modal(title: String, w: int, h: int, closable: bool = true) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.visible = false
	panel.z_index = 74
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -w * 0.5
	panel.offset_right = w * 0.5
	panel.offset_top = -h * 0.5
	panel.offset_bottom = h * 0.5
	panel.add_theme_stylebox_override("panel", ThemeFactory.modal_panel(12))
	panel.visibility_changed.connect(_sync_modal_dim_backdrop)
	add_child(panel)

	var v := VBoxContainer.new()
	v.name = "Body"
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	var header := HBoxContainer.new()
	header.name = "Header"
	header.add_theme_constant_override("separation", 10)
	v.add_child(header)
	var lbl := Label.new()
	lbl.name = "TitleLabel"
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ThemeFactory.apply_display_font(lbl, 18, Color(0.98, 0.90, 0.68))
	header.add_child(lbl)

	if closable:
		var close := Button.new()
		close.text = "✕"
		close.custom_minimum_size = Vector2(30, 28)
		ThemeFactory.apply_button_style(close, "ghost")
		close.pressed.connect(func(): panel.visible = false)
		header.add_child(close)

	v.add_child(ThemeFactory.make_hairline_hsep())
	return panel
