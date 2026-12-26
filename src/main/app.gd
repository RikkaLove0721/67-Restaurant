extends Control

## 应用根节点: 负责组装背景渐变, 3D 预览, 主页, 皮肤抽屉, 帮助页, 反派档案页, 以及进入/退出"67 餐厅"游戏实例.
## 主界面只保留单人游戏入口: 点"单人游戏"直接把整个界面切成第一人称餐厅游戏, 退出游戏后再恢复主页与 3D 预览.
## 调试参数 (写在 -- 之后): --shot-dir=<绝对目录> 会依次截图
## home/skin/skin_chef/help/villain/villain_dog 以及游戏内 outside/hall/reception/sign/table/waiter/seated/pack/bag/checkout/win,
## 重开一局再拍 v0.6 的 stealth/steal/stolen, 然后退出.

const SHOT_DIR_ARG := "--shot-dir="
const GAME_SHOT_SEED := 67

var _profile: Profile
var _background: ColorRect
var _preview: PreviewStage
var _home: HomeScreen
var _skin: SkinDrawer
var _help: HelpPage
var _villains: VillainPage
var _game: RestaurantGame


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 根节点不拦截鼠标, 否则进入游戏后鼠标移动事件到不了第一人称玩家的视角处理
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_profile = Profile.load_profile()
	_build()
	_bind()
	_run_cli_probe()


func _build() -> void:
	_background = ColorRect.new()
	_background.name = "Background"
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/ui/bg_gradient.gdshader")
	_background.material = mat
	add_child(_background)

	_preview = PreviewStage.new()
	_preview.name = "PreviewStage"
	add_child(_preview)
	_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview.set_look(_profile.look)

	_home = HomeScreen.new()
	_home.name = "Home"
	add_child(_home)
	_home.set_music(_profile.music_on)

	_help = HelpPage.new()
	_help.name = "HelpPage"
	add_child(_help)

	_villains = VillainPage.new()
	_villains.name = "VillainPage"
	add_child(_villains)

	_skin = SkinDrawer.new()
	_skin.name = "SkinDrawer"
	add_child(_skin)


func _bind() -> void:
	_home.play_requested.connect(func() -> void: _start_game(-1))
	_home.skin_requested.connect(_toggle_skin)
	_home.villains_requested.connect(_open_villains)
	_home.help_requested.connect(_open_help)
	_home.quit_requested.connect(_quit)
	_home.music_toggled.connect(_on_music_toggled)
	_skin.closed.connect(func() -> void: _set_skin_open(false))
	_skin.look_changed.connect(_on_look_changed)
	_help.closed.connect(_close_pages)
	_villains.closed.connect(_close_pages)


func _start_game(seed_value: int = -1) -> void:
	if _game != null:
		return
	_close_pages()
	_set_skin_open(false)
	_skin.visible = false
	_background.visible = false
	_preview.visible = false
	_preview.set_process(false)
	_home.visible = false
	_game = RestaurantGame.new()
	_game.name = "RestaurantGame"
	add_child(_game)
	_game.exit_requested.connect(_end_game)
	_game.restart_requested.connect(_restart_game)
	_game.start(_profile.look, seed_value)


func _free_game() -> void:
	if _game != null:
		_game.queue_free()
		_game = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _end_game() -> void:
	_free_game()
	_background.visible = true
	_preview.visible = true
	_preview.set_process(true)
	_home.visible = true


func _restart_game() -> void:
	_free_game()
	_start_game(-1)


func _open_help() -> void:
	_set_skin_open(false)
	_villains.visible = false
	_preview.visible = true
	_help.visible = true


func _open_villains() -> void:
	_set_skin_open(false)
	_help.visible = false
	_preview.visible = false
	_background.visible = true
	_villains.visible = true


func _toggle_skin() -> void:
	if _skin.visible:
		_set_skin_open(false)
		return
	_help.visible = false
	_villains.visible = false
	_preview.visible = true
	_set_skin_open(true)


func _set_skin_open(open: bool) -> void:
	_skin.visible = open
	# 换装是看人的场合: 撤掉右重左轻的渐变底, 人物保持真实颜色
	_background.visible = not open
	if open:
		_skin.open(_profile.look)
	else:
		_preview.visible = true


func _close_pages() -> void:
	_help.visible = false
	_villains.visible = false
	_preview.visible = true


func _on_look_changed(look: Dictionary) -> void:
	_profile.look = look
	_profile.save()
	_preview.set_look(look)


func _on_music_toggled(on: bool) -> void:
	_profile.music_on = on
	_profile.save()
	_home.set_music(on)


func _quit() -> void:
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if _game != null:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _skin.visible:
			_set_skin_open(false)
			get_viewport().set_input_as_handled()
		elif _help.visible or _villains.visible:
			_close_pages()
			get_viewport().set_input_as_handled()


func _run_cli_probe() -> void:
	var shot_dir := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(SHOT_DIR_ARG):
			shot_dir = arg.substr(SHOT_DIR_ARG.length())
	if shot_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(shot_dir)
	await _settle(12)
	await _save_shot(shot_dir, "home.png")
	_toggle_skin()
	await _settle(8)
	await _save_shot(shot_dir, "skin.png")
	# 换一套差异最大的搭配, 校验厨师服/西裤/厨师帽等样式与 3D 预览刷新 (不写入存档)
	var alt_look := {"head": "skin_2", "upper": "u_chef_0", "lower": "l_suit_0", "deco": "chefHat"}
	_skin.open(alt_look)
	_preview.set_look(alt_look)
	await _settle(6)
	await _save_shot(shot_dir, "skin_chef.png")
	_skin.open(_profile.look)
	_preview.set_look(_profile.look)
	_set_skin_open(false)
	_open_help()
	await _settle(8)
	await _save_shot(shot_dir, "help.png")
	_close_pages()
	# 反派档案: 先拍狗警卫人形态, 再切到四足狗形态拍第二张
	_open_villains()
	await _settle(10)
	await _save_shot(shot_dir, "villain.png")
	_villains.set_guard_form(Villains.GUARD_FORM_DOG)
	await _settle(8)
	await _save_shot(shot_dir, "villain_dog.png")
	_villains.set_guard_form(Villains.GUARD_FORM_HUMAN)
	_close_pages()
	await _settle(2)

	# 游戏内截图: 固定随机种子, 用调试接口把人放到关键机位, 一步步验证进门, 大厅, 前台, 指示牌, 上菜, 就座开吃与通关
	_start_game(GAME_SHOT_SEED)
	await _settle(14)
	_game.debug_set_zone_rules(false)
	await _save_shot(shot_dir, "game_outside.png")
	var look_delta: float = await _game.debug_mouse_look(120.0, 0.0)
	print("[probe] mouse yaw delta = %.4f" % look_delta)
	_game.debug_face_hall()
	await _settle(6)
	await _save_shot(shot_dir, "game_hall.png")
	# v0.9: 暗门与钥匙 (入店前先看西暗门, 先给钥匙再对准暗门)
	print("[probe] v09 stats leap_cost=%.0f sprint_drain=%.0f bite_hunger=%.0f ram_cd=%.1f" % [ActorTuning.STAMINA_LEAP_COST, ActorTuning.STAMINA_SPRINT_DRAIN, ActorTuning.BITE_HUNGER, ActorTuning.DOOR_RAM_COOLDOWN])
	_game.debug_give_item("key_west")
	_game.debug_face_secret_door("west")
	await _settle(10)
	print("[probe] v09 secret target = %s prompt = %s locked = %s" % [_game.debug_target_kind(), _game.debug_shadow_prompt(), str(_game.debug_secret_locked("west"))])
	await _save_shot(shot_dir, "game_secretdoor.png")
	_game.debug_interact_current()
	await _settle(4)
	print("[probe] v09 west secret unlocked = %s" % str(not _game.debug_secret_locked("west")))
	_game.debug_face_reception()
	await _settle(6)
	print("[probe] reception target = ", _game.debug_target_kind())
	await _save_shot(shot_dir, "game_reception.png")
	_game.debug_do_checkin()
	# v0.9: 登记后大门警卫走向大门蓄力上锁, 等锁真正生效
	var t_lock := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_lock < 6000 and not _game.debug_door_locked():
		await get_tree().process_frame
	await _settle(3)
	print("[probe] v09 door locked = %s hp = %.0f guards=%d diners=%d waiters=%d gate_hp=%.0f" % [str(_game.debug_door_locked()), _game.debug_door_hp(), _game.debug_guard_count(), _game.debug_diner_count(), _game.debug_waiter_count(), _game.debug_gate_hp()])
	_game.debug_face_locked_door()
	await _settle(6)
	print("[probe] v08 locked door target = %s prompt = %s" % [_game.debug_target_kind(), _game.debug_shadow_prompt()])
	await _save_shot(shot_dir, "game_doorlocked.png")
	_game.debug_force_mode("urgent")
	await _settle(3)
	_game.debug_face_locked_door()
	await _settle(4)
	print("[probe] v08 ram target = %s prompt = %s" % [_game.debug_target_kind(), _game.debug_shadow_prompt()])
	await _save_shot(shot_dir, "game_doorram.png")
	_game.debug_ram_door()
	await _settle(4)
	print("[probe] v09 after ram hp = %.0f broken = %s cd = %.1f alerts = %s" % [_game.debug_door_hp(), str(_game.debug_door_broken()), _game.debug_door_ram_cd(), str(_game.debug_guard_alerts())])
	# 撞门后警卫聚集会干扰后续截图, 清空警戒恢复
	_game.debug_reset_alert()
	_game.debug_force_mode("normal")
	await _settle(40)
	# v0.9.1: 餐区 A 西北内墙角机位, 检查墙角立柱是否遮住墙体交接穿模
	_game.debug_face_corner()
	await _settle(8)
	await _save_shot(shot_dir, "game_corner.png")
	_game.debug_face_sign()
	await _settle(6)
	await _save_shot(shot_dir, "game_sign.png")
	_game.debug_face_seat()
	await _settle(6)
	print("[probe] seat target = ", _game.debug_target_kind())
	await _save_shot(shot_dir, "game_table.png")
	_game.debug_sit()
	await _settle(4)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000 and not _game.debug_waiter_ready():
		await get_tree().process_frame
	await _settle(5)
	await _save_shot(shot_dir, "game_waiter.png")
	_game.debug_finish_serving()
	_game.debug_aim_first_dish()
	await _settle(5)
	print("[probe] dish target = ", _game.debug_target_kind())
	await _save_shot(shot_dir, "game_seated.png")
	var seat_delta: float = await _game.debug_mouse_look(200.0, -40.0)
	print("[probe] seated mouse yaw delta = %.4f" % seat_delta)
	# v0.11.0: 食物禁止 F 打包, 调用打包探针只会提示不能打包, 桌面菜品保持不变
	_game.debug_pack_first_dish()
	await _settle(2)
	_game.debug_aim_first_dish()
	await _settle(6)
	print("[probe] v0110 pack forbidden hotbar = %s bag count = %d served = %d eaten = %d" % [_game.debug_hotbar_item_id(), _game.debug_inventory_count(), _game.debug_served_count(), _game.debug_eaten_count()])
	await _save_shot(shot_dir, "game_pack.png")
	_game.debug_open_bag(true)
	await _settle(6)
	await _save_shot(shot_dir, "game_bag.png")
	_game.debug_open_bag(false)
	await _settle(3)
	# v0.9: 进食为蓄力行为, 对准第一道菜按 E 后拍进度环, 保持不动直到完成
	var hunger_before: float = _game.debug_hunger()
	var eat_began: bool = _game.debug_begin_eat_first()
	var t_eat := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_eat < 1500 and _game.debug_eat_active() and _game.debug_eat_progress() < 0.38:
		await get_tree().process_frame
	print("[probe] v09 eat began = %s progress = %.2f" % [str(eat_began), _game.debug_eat_progress()])
	await _save_shot(shot_dir, "game_eat.png")
	var t_eat_done := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_eat_done < 2500 and _game.debug_eat_active():
		await get_tree().process_frame
	await _settle(4)
	print("[probe] v09 eat done active = %s hunger %.0f -> %.0f" % [str(_game.debug_eat_active()), hunger_before, _game.debug_hunger()])
	# v0.10.0: 饱食溢出扣血 (差 30 满时吃一口 +38 饱食, 溢出 8 点扣 8 生命, 不再禁止进食)
	_game.debug_set_hunger(ActorTuning.HUNGER_MAX - 30.0)
	var hp_before_stuff: float = _game.debug_hp()
	var stuffed_began: bool = _game.debug_begin_eat_first()
	var t_stuff := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_stuff < 2500 and _game.debug_eat_active():
		await get_tree().process_frame
	await _settle(4)
	print("[probe] v0100 overfill began = %s hp %.0f -> %.0f hunger %.0f" % [str(stuffed_began), hp_before_stuff, _game.debug_hp(), _game.debug_hunger()])
	await _save_shot(shot_dir, "game_stuffed.png")
	_game.debug_set_hunger(hunger_before + ActorTuning.BITE_HUNGER)
	# 吃光桌上剩下的菜 -> 起身 -> 前台确认结账 (携带打包食物会触发店长警戒) -> 找大门警卫开门 -> 离店胜利
	_game.debug_eat_all()
	await _settle(40)
	_game.debug_stand()
	_game.debug_face_reception()
	await _settle(6)
	print("[probe] checkout target = ", _game.debug_target_kind(), " stage = ", _game.debug_stage())
	_game.debug_do_checkout()
	await _settle(8)
	print("[probe] manager alert = %.1f detected = %s door_locked_after_checkout = %s" % [_game.debug_manager_alert(), str(_game.debug_packed_detected()), str(_game.debug_door_locked())])
	await _save_shot(shot_dir, "game_checkout.png")
	# v0.9: 结账后到安保区请大门警卫开门
	_game.debug_face_gate_guard()
	await _settle(8)
	print("[probe] v09 gate ask target = %s prompt = %s" % [_game.debug_target_kind(), _game.debug_shadow_prompt()])
	await _save_shot(shot_dir, "game_gateask.png")
	_game.debug_ask_open()
	await _settle(4)
	await _save_shot(shot_dir, "game_bubble.png")
	var t_open := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_open < 6000 and _game.debug_door_locked():
		await get_tree().process_frame
	await _settle(6)
	print("[probe] v09 door opened = %s duty_active = %s" % [str(not _game.debug_door_locked()), str(_game.debug_gate_duty_active())])
	await _save_shot(shot_dir, "game_dooropen.png")
	_game.debug_exit()
	await _settle(10)
	await _save_shot(shot_dir, "game_win.png")

	# ---- v0.8: 服务员二阶段投掷餐盘 (重开一局, 冻结其他 NPC, 只让二档服务员 A 蓄力扔盘) ----
	_restart_game()
	await _settle(14)
	_game.debug_freeze_actors(true)
	_game.debug_prepare_throw_shot()
	var t_plate := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_plate < 3500 and not _game.debug_plate_active():
		await get_tree().process_frame
	# 飞出一段后再截图, 避免只拍到刚出手的那一帧
	var t_mid := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_mid < 170 and _game.debug_hp() >= ActorTuning.PLAYER_MAX_HP:
		await get_tree().process_frame
	print("[probe] v08 plate active = %s hp = %.0f" % [str(_game.debug_plate_active()), _game.debug_hp()])
	await _save_shot(shot_dir, "game_plate.png")
	var t_imp := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_imp < 2600 and _game.debug_hp() >= ActorTuning.PLAYER_MAX_HP:
		await get_tree().process_frame
	await _settle(6)
	print("[probe] v08 plate impact hp = %.0f projectiles = %d" % [_game.debug_hp(), _game.debug_plate_count()])

	# ---- v0.9: 二档警卫扑倒 (重开一局, 冻结其他 NPC, 只让巡逻警卫扑向玩家) ----
	_restart_game()
	await _settle(14)
	_game.debug_freeze_actors(true)
	var pounce_ready: bool = _game.debug_prepare_pounce_shot()
	var t_pin := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_pin < 4000 and not _game.debug_pinned():
		await get_tree().process_frame
	await _settle(3)
	print("[probe] v09 pounce ready = %s pinned = %s hp = %.0f guard_alerts = %s" % [str(pounce_ready), str(_game.debug_pinned()), _game.debug_hp(), str(_game.debug_guard_alerts())])
	await _save_shot(shot_dir, "game_pounce.png")

	# ---- v0.6/v0.9: 再重开一局, 冻结所有 NPC 并隔离其他员工, 站到大门警卫背后演示隐匿 / 偷窃蓄力 / 偷窃成功 ----
	_restart_game()
	await _settle(14)
	_game.debug_freeze_actors(true)
	_game.debug_isolate_gate_for_steal()
	var faced: bool = _game.debug_face_guard_behind()
	_game.debug_force_mode("crouch")
	await _settle(10)
	print("[probe] v06 actors = %d faced = %s target = %s prompt = %s" % [_game.debug_actor_count(), str(faced), _game.debug_target_kind(), _game.debug_shadow_prompt()])
	await _save_shot(shot_dir, "game_stealth.png")
	var began: bool = _game.debug_begin_steal_current()
	var t_hold := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_hold < 4000 and _game.debug_steal_progress() >= 0.0 and _game.debug_steal_progress() < 0.38:
		await get_tree().process_frame
	print("[probe] v06 steal began = %s progress = %.2f" % [str(began), _game.debug_steal_progress()])
	await _save_shot(shot_dir, "game_steal.png")
	var inv_before: int = _game.debug_inventory_count()
	var t_done := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_done < 6000 and _game.debug_steal_progress() >= 0.0:
		await get_tree().process_frame
	await _settle(3)
	print("[probe] v06 steal done progress = %.2f items %d -> %d" % [_game.debug_steal_progress(), inv_before, _game.debug_inventory_count()])
	await _save_shot(shot_dir, "game_stolen.png")

	# ---- v0.10.0 狗警卫: 人形态举枪瞄准与开枪; 低血/高警戒切狗形态高速追击 ----
	_restart_game()
	await _settle(14)
	_game.debug_set_zone_rules(false)
	_game.debug_freeze_actors(true)
	var dog_ready: bool = _game.debug_prepare_boss_dog_shot(false)
	var t_dog := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_dog < 2200 and not _game.debug_boss_dog_charging():
		await get_tree().process_frame
	await _settle(2)
	print("[probe] v0100 dog boss ready = %s form = %s ammo = %d hp = %.0f charging = %s" % [str(dog_ready), _game.debug_boss_dog_form(), _game.debug_boss_dog_ammo(), _game.debug_boss_dog_hp(), str(_game.debug_boss_dog_charging())])
	await _save_shot(shot_dir, "game_boss_dog.png")
	var t_shot := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_shot < 1800 and _game.debug_boss_dog_ammo() >= Items.DOG_BOSS_AMMO:
		await get_tree().process_frame
	await _settle(3)
	print("[probe] v0100 dog boss fired ammo = %d hp = %.0f" % [_game.debug_boss_dog_ammo(), _game.debug_hp()])
	_game.debug_prepare_boss_dog_shot(true)
	await _settle(12)
	var dog_pos: Vector3 = _game.debug_boss_dog_pos()
	print("[probe] v0100 dog boss form = %s pos = (%.1f, %.1f) hp = %.0f" % [_game.debug_boss_dog_form(), dog_pos.x, dog_pos.z, _game.debug_boss_dog_hp()])
	await _save_shot(shot_dir, "game_boss_dog_form.png")

	# ---- v0.10.0 店长艾慕杰: 二阶段 67餐厅展开天降压击, 命中造成眩晕与周围仇恨 ----
	_restart_game()
	await _settle(14)
	_game.debug_set_zone_rules(false)
	_game.debug_freeze_actors(true)
	var mgr_ready: bool = _game.debug_prepare_manager_shot()
	await _settle(18)
	print("[probe] v0100 manager ready = %s phase = %d hp = %.0f slam_active = %s" % [str(mgr_ready), _game.debug_manager_phase(), _game.debug_manager_hp(), str(_game.debug_manager_slam_active())])
	await _save_shot(shot_dir, "game_boss_manager.png")
	var slam_pt: Vector3 = _game.debug_slam_point()
	_game.debug_teleport(Vector3(slam_pt.x, 0.0, slam_pt.z), -90.0, -2.0)
	var t_slam := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_slam < 2200 and _game.debug_hp() >= ActorTuning.PLAYER_MAX_HP:
		await get_tree().process_frame
	await _settle(2)
	_game.debug_teleport(Vector3(4.8, 0.0, 2.8), -90.0, 2.0)
	await _settle(2)
	print("[probe] v0100 manager slam hp = %.0f stun = %.2f" % [_game.debug_hp(), _game.debug_player_stun()])
	await _save_shot(shot_dir, "game_boss_slam.png")
	_end_game()
	await _settle(3)
	get_tree().quit()


func _settle(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame


func _save_shot(dir: String, file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(dir.path_join(file_name))