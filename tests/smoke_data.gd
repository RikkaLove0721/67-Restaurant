extends SceneTree

## 数据层冒烟测试: 换装单品表回退规则与档案读写.
## 运行: Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/smoke_data.gd

var _failed := 0


func _init() -> void:
	# 部分 v0.6 测试需要节点在场景树内 (global_position), 延迟到首帧执行.
	call_deferred("_run_all")


func _run_all() -> void:
	await process_frame
	_test_version()
	_test_branding()
	_test_clothing()
	_test_villains()
	_test_restaurant()
	_test_items()
	_test_v06()
	_test_v08()
	_test_v09()
	_test_v091()
	_test_v092()
	_test_v0100()
	_test_v0110()
	_test_v0120()
	_test_v0130()
	_test_v0140()
	_test_profile()
	if _failed == 0:
		print("SMOKE_DATA_OK")
		quit(0)
	else:
		print("SMOKE_DATA_FAILED count=%d" % _failed)
		quit(1)


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok: " + msg)
	else:
		_failed += 1
		print("  FAIL: " + msg)


func _test_version() -> void:
	print("[version]")
	var file_ver := FileAccess.get_file_as_string("res://src/VERSION").strip_edges()
	var project_ver := str(ProjectSettings.get_setting("application/config/version"))
	_check(file_ver == GameVersion.VERSION, "src/VERSION matches GameVersion (%s)" % GameVersion.VERSION)
	_check(project_ver == GameVersion.VERSION, "project.godot version matches GameVersion (%s)" % GameVersion.VERSION)


func _test_branding() -> void:
	print("[branding]")
	_check(FileAccess.file_exists(HomeScreen.TITLE_TEXTURE_PATH), "title logo texture exists")
	_check(FileAccess.file_exists("res://assets/branding/spider_logo.png"), "spider hero logo exists")
	_check(FileAccess.file_exists("res://assets/branding/app_icon.png"), "app icon png exists")
	_check(FileAccess.file_exists("res://icon.png"), "project icon.png exists")
	_check(FileAccess.file_exists("res://icon.ico"), "export icon.ico exists")
	_check(str(ProjectSettings.get_setting("application/config/icon")) == "res://icon.png", "project icon points to icon.png")
	var title_img := Image.load_from_file(ProjectSettings.globalize_path(HomeScreen.TITLE_TEXTURE_PATH))
	_check(title_img != null and title_img.get_width() == 1600 and title_img.get_height() == 605, "title logo is 1600x605")
	_check(title_img != null and title_img.detect_alpha() != Image.ALPHA_NONE, "title logo has transparent background")
	var icon_img := Image.load_from_file(ProjectSettings.globalize_path("res://icon.png"))
	_check(icon_img != null and icon_img.get_width() == 512 and icon_img.get_height() == 512, "icon.png is 512x512")
	_check(icon_img != null and icon_img.detect_alpha() != Image.ALPHA_NONE, "icon.png has rounded transparent corners")


func _test_clothing() -> void:
	print("[clothing]")
	for slot in Clothing.SLOTS:
		_check(Clothing.items(slot).size() >= 4, "slot %s has items" % slot)
	var fallback := Clothing.resolve_look({"head": "nope", "upper": "", "lower": 123, "deco": "missing"})
	_check(fallback == Clothing.DEFAULT_LOOK, "unknown ids fall back to default look")
	var custom := Clothing.resolve_look({"head": "skin_2", "upper": "u_chef_0", "lower": "l_suit_0", "deco": "chefHat"})
	_check(custom["upper"] == "u_chef_0" and custom["deco"] == "chefHat", "valid ids are kept")
	_check(Clothing.describe(custom).contains("厨师帽"), "describe contains item name")


func _test_villains() -> void:
	print("[villains]")
	var guard_look := Clothing.resolve_look(Clothing.GUARD_LOOK)
	_check(guard_look == Clothing.GUARD_LOOK, "guard look keeps hidden items")
	for slot in Clothing.SLOTS:
		var visible_ids: Array = []
		for item in Clothing.visible_items(slot):
			visible_ids.append(str(item["id"]))
		var hidden_ok := true
		for item in Clothing.items(slot):
			if bool(item.get("hidden", false)) and visible_ids.has(str(item["id"])):
				hidden_ok = false
		_check(hidden_ok, "hidden %s items stay out of drawer" % slot)
	var guard_tex := ClothingTexture.build(Clothing.GUARD_LOOK)
	_check(guard_tex != null and guard_tex.get_width() == 512, "guard uniform atlas builds")
	_check(ClothingTexture.hand_rect(Clothing.by_id("upper", "u_guard_0")) == ClothingTexture.GLOVE_RECT, "guard kit uses glove rect")
	_check(ClothingTexture.hand_rect(Clothing.by_id("upper", "u_work_0")) == ClothingTexture.SKIN_RECT, "normal kit keeps skin hands")
	var manager_tex := VillainTexture.build_manager()
	_check(manager_tex != null and manager_tex.get_width() == 512 and manager_tex.get_height() == 512, "manager suit atlas builds")
	var dog_tex := VillainTexture.build_guard_dog()
	_check(dog_tex != null and dog_tex.get_width() == 512 and dog_tex.get_height() == 512, "guard dog atlas builds")
	var manager := ManagerModel.new()
	_check(manager != null, "manager model instantiates")
	manager.free()
	var guard := GuardDogModel.new()
	_check(guard.get_form() == Villains.GUARD_FORM_HUMAN, "guard defaults to human form")
	guard.set_form(Villains.GUARD_FORM_DOG)
	_check(guard.get_form() == Villains.GUARD_FORM_DOG, "guard switches to dog form")
	guard.toggle_form()
	_check(guard.get_form() == Villains.GUARD_FORM_HUMAN, "guard toggles back to human form")
	guard.free()
	_check(Villains.guard_toggle_text(Villains.GUARD_FORM_HUMAN) == "切换为狗形态", "guard toggle label for human form")
	_check(Villains.guard_tag(Villains.GUARD_FORM_DOG).contains("四足德牧"), "guard dog form tag")


func _test_restaurant() -> void:
	print("[restaurant]")
	# 食客隐藏单品与随机外观池
	_check(Clothing.items("upper").size() >= 20, "diner upper items exist beyond player catalog")
	_check(Clothing.resolve_look(Clothing.WAITER_LOOK) == Clothing.WAITER_LOOK, "waiter uniform resolves")
	_check(Clothing.resolve_look(Clothing.HOST_LOOK) == Clothing.HOST_LOOK, "host uniform resolves")
	var waiter_tex := ClothingTexture.build(Clothing.WAITER_LOOK)
	_check(waiter_tex != null and waiter_tex.get_width() == 512, "waiter uniform atlas builds")
	var host_tex := ClothingTexture.build(Clothing.HOST_LOOK)
	_check(host_tex != null and host_tex.get_width() == 512, "host uniform atlas builds")
	var pool := DinerLooks.build_pool(67)
	_check(pool.size() == DinerLooks.POOL_SIZE, "diner look pool has %d combos" % DinerLooks.POOL_SIZE)
	var keys := {}
	var uppers := {}
	var lowers := {}
	var decos := {}
	var heads := {}
	for look in pool:
		keys[DinerLooks.look_key(look)] = true
		uppers[look["upper"]] = true
		lowers[look["lower"]] = true
		decos[look["deco"]] = true
		heads[look["head"]] = true
	_check(keys.size() == pool.size(), "pool combos are unique")
	_check(uppers.size() >= 8 and lowers.size() >= 5 and heads.size() >= 5, "pool covers many tops, bottoms and heads")
	_check(decos.size() >= 5, "pool covers many head accessories")
	var diners := DinerLooks.random_diners(67, 4)
	_check(diners.size() == 4, "4 diners drawn")
	var diner_keys := {}
	var diner_uppers := {}
	for look in diners:
		diner_keys[DinerLooks.look_key(look)] = true
		diner_uppers[look["upper"]] = true
		_check(Clothing.resolve_look(look) == look, "diner look stays valid: %s" % DinerLooks.look_key(look))
	_check(diner_keys.size() == 4, "4 diners have distinct looks")
	_check(diner_uppers.size() == 4, "4 diners do not share the same top")
	# 菜品
	var roast := DishMesh.make("roast")
	_check(roast.display_name == "香烤整鸡" and roast.max_bites == 3, "roast dish name and bites")
	var r1 := roast.eat_bite()
	_check(r1 == 2 and roast.bites == 2, "roast bite count decreases")
	roast.eat_bite()
	roast.eat_bite()
	_check(roast.bites == 0 and roast.is_finished() and not roast.food.visible, "finished dish hides food")
	_check(DishMesh.dish_bites("soup") == 2 and DishMesh.dish_bites("drink") == 1, "dish bite table")
	roast.free()
	# 餐厅数据表
	_check(RestaurantRoom.TABLES.size() == 12, "restaurant has 12 numbered tables")
	var nums := {}
	for t in RestaurantRoom.TABLES:
		nums[str(t["num"])] = true
	_check(nums.size() == 12, "table numbers are unique")
	_check(RestaurantRoom.ZONE_DINING_A.position.y <= -12.9 and RestaurantRoom.ZONE_DINING_B.position.y < -12.5, "two dining zones cover north side")
	_check(RestaurantRoom.ZONE_HALL.position.y > RestaurantRoom.ZONE_RECEPTION.position.y and RestaurantRoom.ZONE_RECEPTION.position.y > RestaurantRoom.ZONE_STAFF.position.y, "hall, reception and staff are arranged south to north")
	var rk := RestaurantRoom.new()
	_check(rk.waiter_stop(0).z < rk.table_pos(0).z, "waiter stops on north side of table")
	_check(rk.route_to_table(0).size() == 5 and rk.route_from_table(0).size() == 5, "waiter route is a 5 point loop")
	_check(rk.pickup_for_table(0) == RestaurantRoom.PICKUP_A and rk.pickup_for_table(6) == RestaurantRoom.PICKUP_B, "dining A and B use separate pickup windows")
	_check(not rk.in_security_hall(Vector3(5.0, 0.0, -3.0)) and rk.in_security_hall(Vector3(5.0, 0.0, 2.0)), "security hall is the hall zone")
	_check(rk.is_beyond_door_alert(Vector3(5.49, 0.0, 8.0)) and not rk.is_beyond_door_alert(Vector3(5.49, 0.0, 3.0)), "door alert triggers outside facade")
	rk.free()
	_check(RestaurantGame.PLAYER_TABLE_CANDIDATES.size() == 4, "player table candidates available")
	_check(RestaurantGame.PLAYER_DISHES.size() == 4, "player is served 4 dishes")
	var total_bites := 0
	for entry in RestaurantGame.PLAYER_DISHES:
		total_bites += DishMesh.dish_bites(str(entry["kind"]))
	_check(total_bites == 10, "4 dishes sum to 10 bites")
	# 通模姿态切换
	var cm := CharacterModel.new()
	cm.set_look(diners[0])
	cm.set_pose("sit")
	_check(cm.pose == "sit", "character model pose switches to sit")
	cm.set_pose("carry_idle")
	_check(cm.pose == "carry_idle", "character model pose switches to carry")
	cm.set_pose("walk")
	cm._process(0.1)
	cm.set_pose("run")
	cm._process(0.1)
	cm.set_pose("reach")
	cm._process(0.1)
	cm.set_pose("raise")
	cm._process(0.1)
	_check(cm.pose == "raise", "character model supports walk, run, reach and raise poses")
	cm.set_pose("idle")
	cm.play_attack(0.3)
	_check(cm.is_playing_action(), "attack action starts")
	cm._process(0.16)
	_check(cm.is_playing_action(), "attack action is mid swing")
	cm._process(0.2)
	_check(not cm.is_playing_action(), "attack action ends after duration")
	cm.play_hit(0.2)
	cm._process(0.1)
	_check(cm.is_playing_action(), "hit reaction is playing")
	_check(ActorTuning.STEAL_TARGET_MOVE_TOLERANCE > 0.0 and ActorTuning.STEAL_TARGET_MAX_DIST >= ActorTuning.STEAL_REACH, "steal breaks when target moves away")
	cm.free()


func _test_items() -> void:
	print("[items]")
	# 背包: 3 格快捷栏 + 9 格背包 = 12 格
	var inv := Inventory.new()
	_check(Inventory.HOTBAR_SIZE == 3 and Inventory.BACKPACK_SIZE == 9 and Inventory.TOTAL_SIZE == 12, "inventory is 3 hotbar + 9 backpack")
	_check(inv.add_instance(Items.make_instance("apple")) == 0, "first item goes to hotbar slot 0")
	_check(inv.add_instance(Items.make_instance("baton")) == 1, "second item goes to hotbar slot 1")
	for i in 10:
		inv.add_instance(Items.make_instance("plate"))
	_check(inv.item_count() == 12 and inv.first_empty() == -1, "inventory fills up to 12 slots")
	_check(inv.add_instance(Items.make_instance("apple")) == -1, "full inventory rejects add")
	inv.swap_slots(0, 11)
	_check(str(inv.get_slot(11)["id"]) == "apple" and str(inv.get_slot(0)["id"]) == "plate", "swap slots swaps two items")
	var removed = inv.remove_at(11)
	_check(removed != null and str(removed["id"]) == "apple" and inv.get_slot(11) == null, "remove_at returns item and clears slot")
	var rng := RandomNumberGenerator.new()
	rng.seed = 67
	var inv2 := Inventory.new()
	inv2.add_instance(Items.make_instance("apple"))
	inv2.add_instance(Items.make_instance("baton"))
	var taken := inv2.take_random(rng)
	_check(not taken.is_empty() and inv2.item_count() == 1, "take_random removes one random item")
	_check(int(taken["slot"]) >= 0 and int(taken["slot"]) < Inventory.HOTBAR_SIZE, "take_random reports source slot")
	# 打包食物: 剩余口数变成使用次数, 带 packed 标记
	var packed := Items.packed_food_from_dish("roast", 2)
	_check(str(packed["id"]) == "food_roast" and int(packed["uses"]) == 2 and Items.is_packed(packed), "packed food keeps remaining bites and packed flag")
	_check(Items.is_food(packed) and not Items.is_food(Items.make_instance("baton")), "food and weapon kinds are distinct")
	_check(not Items.is_packed(Items.make_instance("food_roast")), "fresh food instance is not packed")
	var inv3 := Inventory.new()
	inv3.add_instance(packed)
	inv3.add_instance(Items.make_instance("apple"))
	_check(inv3.count_packed_food() == 1, "count_packed_food counts only packed food")
	inv3.remove_at(0)
	_check(inv3.count_packed_food() == 0, "count_packed_food drops after removing packed food")
	# 桌上菜品全部有对应打包食物, 次数与口数一致
	for dish_kind in DishMesh.DISH_NAMES.keys():
		_check(Items.DISH_TO_FOOD.has(dish_kind), "dish %s maps to packed food" % dish_kind)
		var pk := Items.packed_food_from_dish(str(dish_kind), DishMesh.dish_bites(str(dish_kind)))
		_check(Items.is_food(pk) and int(pk["uses"]) == DishMesh.dish_bites(str(dish_kind)), "packed %s uses equals bites" % dish_kind)
	# 守卫佩装: 普通警卫随机警棍或拳套, 大门警卫电棍, 狗警卫电棍加 30 发手枪
	var guard_ok := true
	var guard_ids := {}
	for i in 30:
		var gl := Items.guard_loadout(Items.ROLE_GUARD, rng)
		if gl.size() != 1:
			guard_ok = false
			continue
		var gid := str(gl[0]["id"])
		guard_ids[gid] = true
		if not Items.GUARD_WEAPON_POOL.has(gid):
			guard_ok = false
	_check(guard_ok and guard_ids.size() == 2, "normal guard randomly carries baton or glove")
	var gate := Items.guard_loadout(Items.ROLE_GATE_GUARD, rng)
	_check(gate.size() == 1 and str(gate[0]["id"]) == "stun_baton", "gate guard carries stun baton")
	var boss := Items.guard_loadout(Items.ROLE_DOG_BOSS, rng)
	var boss_ids := {}
	for b in boss:
		boss_ids[str(b["id"])] = int(b["uses"])
	_check(boss_ids.has("stun_baton") and boss_ids.has("pistol") and int(boss_ids["pistol"]) == 30, "dog boss carries stun baton and 30-round pistol")
	var baton_def := Items.def("baton")
	var glove_def := Items.def("glove")
	var stun_def := Items.def("stun_baton")
	var pistol_def := Items.def("pistol")
	_check(not Items.GUARD_WEAPON_POOL.has("pistol") and not Items.GUARD_WEAPON_POOL.has("stun_baton"), "normal guard never gets pistol or stun baton")
	_check(int(stun_def["damage"]) > int(baton_def["damage"]) and float(stun_def["stun"]) > float(baton_def["stun"]), "stun baton is stronger than normal baton")
	_check(int(glove_def["damage"]) < int(baton_def["damage"]) and float(glove_def["stun"]) < float(baton_def["stun"]), "glove hits lighter than baton")
	_check(int(pistol_def["max_uses"]) == 30 and int(pistol_def["damage"]) > 0, "pistol is a 30-round weapon")
	# 食客随机初始道具
	var diner_items := Items.random_diner_items(rng, 2)
	_check(diner_items.size() == 2 and Items.has(str(diner_items[0]["id"])), "diner starting items are valid")
	# 打包后的菜品实例交给 ItemEntity 也能正常构建网格
	var ent := ItemEntity.spawn(Node3D.new(), packed, Vector3.ZERO)
	_check(ent.item_id() == "food_roast" and ent.glow != null, "item entity builds with glow")
	ent.get_parent().free()


func _test_v06() -> void:
	print("[v06]")
	var rng := RandomNumberGenerator.new()
	rng.seed = 6067
	# 数值表: 移速档位与警戒档位顺序
	_check(ActorTuning.SPEED_CROUCH < ActorTuning.SPEED_WALK and ActorTuning.SPEED_WALK < ActorTuning.SPEED_SPRINT, "crouch < walk < sprint speed")
	_check(ActorTuning.ALERT_TIER1 < ActorTuning.ALERT_TIER2, "alert tiers are ordered")
	_check(ActorTuning.PLAYER_MAX_HP == 100.0 and ActorTuning.GUARD_MAX_HP == 100.0 and ActorTuning.NPC_MAX_HP == 100.0, "player, guard and npc base hp are 100")
	_check(ActorTuning.HATRED_TRIGGER > 0.0 and ActorTuning.HATRED_LEAVE_DIST > ActorTuning.NPC_ATTACK_RANGE, "hatred trigger and leave distance are sane")
	# 大门警卫: 电棍威力与眩晕都比普通警棍强, 初始 100 血
	var g := GuardActor.new()
	g.setup(Items.ROLE_GATE_GUARD, [], rng)
	_check(g.hp == 300.0 and g.inventory != null and g.inventory.item_count() == 2, "gate guard spawns with 300 hp, one weapon and main door key")
	_check(g.has_item_id("key_main"), "gate guard carries main door key")
	_check(g.weapon_damage() > float(Items.def("baton")["damage"]) and g.weapon_stun() > float(Items.def("baton")["stun"]), "gate guard stun baton outranks normal baton")
	_check(is_equal_approx(g.scale.x, ActorTuning.GUARD_GATE_SCALE) and g.scale.x > ActorTuning.GUARD_SCALE, "gate guard is slightly larger than normal guard")
	# 警戒档位切换与滞回
	_check(g.alert_tier == 0, "guard starts calm")
	g.add_alert(ActorTuning.ALERT_TIER1)
	_check(g.alert_tier == 1, "guard turns alert tier 1 at threshold")
	g.add_alert(ActorTuning.ALERT_TIER2)
	_check(g.alert_tier == 2, "guard turns alert tier 2 at threshold")
	g.add_alert(-100.0)  # add_alert 不接受负数, 直接用档位换算验证滞回
	_check(g.alert_tier == 2, "add_alert ignores non-positive amounts")
	_check(g._tier_for(g.tier2_value() - 2.0, 2) == 2 and g._tier_for(ActorTuning.ALERT_TIER1 - 2.0, 1) == 1 and g._tier_for(ActorTuning.ALERT_TIER1 - ActorTuning.ALERT_TIER_EXIT_HYST - 1.0, 1) == 0, "tier downgrade uses hysteresis")
	# 普通警卫: 体型固定, 武器在警棍与拳套之间随机
	var boton_count := 0
	var glove_count := 0
	var guard_scale_ok := true
	for i in 24:
		var n := GuardActor.new()
		n.setup(Items.ROLE_GUARD, [Vector3.ZERO, Vector3(1.0, 0.0, 0.0)], rng)
		if not is_equal_approx(n.scale.x, ActorTuning.GUARD_SCALE):
			guard_scale_ok = false
		var slot = n.inventory.get_slot(0)
		if slot != null:
			var wid := str(slot["id"])
			if wid == "baton":
				boton_count += 1
			elif wid == "glove":
				glove_count += 1
		n.free()
	_check(guard_scale_ok, "normal guard uses fixed scale")
	_check(boton_count > 0 and glove_count > 0 and boton_count + glove_count == 24, "normal guards randomly carry baton or glove")
	_check(not g.inventory.take_random(rng).is_empty() and g.inventory.item_count() == 1, "stolen item can be taken from guard inventory")
	# 受击: 扣血, 眩晕, 致命一击倒地
	var alert_before := g.alert
	var res := g.take_hit(40.0, 1.2, Vector3.ZERO, 0.0, false)
	_check(bool(res["hit"]) and not bool(res["died"]) and is_equal_approx(g.hp, 260.0) and g.is_stunned(), "non-lethal hit reduces hp and stuns")
	_check(is_equal_approx(g.alert, alert_before) and g.hatred >= ActorTuning.HATRED_TRIGGER and g.is_retaliating(), "non-silent hit provokes one-time retaliation instead of raising alert")
	var res2 := g.take_hit(999.0, 0.0, Vector3.ZERO, 0.0, true)
	_check(bool(res2["died"]) and g.dead and g.hp == 0.0, "lethal hit kills an actor")
	g.free()
	# 食客: 同一套外观池建立通模, 初始可带道具
	var looks := DinerLooks.random_diners(6067, 1)
	var d := DinerActor.new()
	root.add_child(d)
	d.setup(looks[0])
	d.give_items(Items.random_diner_items(rng, 2))
	_check(d.model != null and d.is_seated_at_table() and d.inventory.item_count() == 2, "diner spawns seated with shared model and 2 items")
	var target := Node3D.new()
	root.add_child(target)
	d.player_ref = target
	d.add_hatred(ActorTuning.HATRED_TRIGGER)
	d._process(0.016)
	_check(not d.is_seated_at_table(), "diner stands up once hatred reaches trigger")
	# 潜行非致命打击只加少量仇恨, 不直接进入追杀
	var d2 := DinerActor.new()
	root.add_child(d2)
	d2.setup(DinerLooks.random_diners(6068, 1)[0])
	d2.player_ref = target
	d2.take_hit(ActorTuning.ATTACK_UNARMED_DAMAGE, 0.0, Vector3.ZERO, 0.0, true)
	_check(is_equal_approx(d2.hatred, ActorTuning.HATRED_VIOLENCE_SEEN + 8.0) and d2.is_seated_at_table(), "silent non-lethal hit only adds small hatred")
	d2.take_hit(ActorTuning.ATTACK_UNARMED_DAMAGE, 0.0, Vector3.ZERO, 0.0, false)
	_check(d2.hatred >= ActorTuning.HATRED_TRIGGER or d2.hatred >= 30.0, "open attack provokes diner")
	d2._process(0.016)
	_check(not d2.is_seated_at_table(), "provoked diner starts chasing")
	var strike_seen := [0.0, Vector3.ZERO, 0.0]
	d2.connect("strike_player", func(dmg: float, _stun: float, fpos: Vector3, kn: float) -> void:
		strike_seen[0] = dmg
		strike_seen[1] = fpos
		strike_seen[2] = kn
	)
	d2.global_position = Vector3(0.8, 0.0, 0.0)
	d2._atk_cd = 0.0
	d2._process(0.016)
	_check(strike_seen[0] == ActorTuning.NPC_ATTACK_DAMAGE, "diner in range strikes the player")
	_check(strike_seen[1].distance_to(Vector3(0.8, 0.0, 0.0)) < 0.01 and strike_seen[2] == ActorTuning.NPC_ATTACK_KNOCK, "diner strike carries source position and knockback")
	var d3 := DinerActor.new()
	root.add_child(d3)
	d3.setup(DinerLooks.random_diners(6069, 1)[0])
	_check(bool(d3.take_hit(500.0, 0.0, Vector3.ZERO, 0.0, true)["died"]) and d3.dead, "diner can be silently killed")
	d.free()
	d2.free()
	d3.free()
	root.remove_child(target)
	target.free()


func _test_v08() -> void:
	print("[v08]")
	var rng := RandomNumberGenerator.new()
	rng.seed = 8070
	# 前摇缩短: 警卫挥击与扣押, 服务员投掷都比 v0.7 明显更快
	_check(ActorTuning.GUARD_STRIKE_TIME <= 0.25, "guard strike windup is short")
	_check(ActorTuning.GUARD_POUNCE_WINDUP <= 0.4 and ActorTuning.GUARD_POUNCE_RECOVER <= 0.8, "guard pounce has short windup and recover")
	_check(ActorTuning.WAITER_THROW_WINDUP <= 0.6, "waiter throw windup is short")
	_check(ActorTuning.WAITER_THROW_COOLDOWN <= 1.6, "waiter throw cooldown is short")
	_check(ActorTuning.GUARD_CHASE_SPEED_T2 > ActorTuning.GUARD_CHASE_SPEED and ActorTuning.GUARD_CHASE_SPEED > 2.5, "guards chase faster than v0.7")
	_check(ActorTuning.WAITER_THROW_RANGE_MIN < ActorTuning.WAITER_THROW_RANGE_MAX, "waiter throw range is sane")
	# 门锁: 上锁 -> 三次撞击撞破 -> 撞破后不能重新上锁也不再吃伤害
	var rm := RestaurantRoom.new()
	_check(not rm.door_locked and not rm.door_broken and is_equal_approx(rm.door_hp, ActorTuning.DOOR_LOCK_HP), "door starts unlocked with full durability")
	rm.set_door_locked(true)
	_check(rm.door_locked and is_equal_approx(rm.door_hp_ratio(), 1.0), "door can be locked")
	var r1 := rm.damage_door(ActorTuning.DOOR_RAM_DAMAGE)
	_check(bool(r1["hit"]) and not bool(r1["broken"]) and rm.door_hp < ActorTuning.DOOR_LOCK_HP, "first ram damages door lock")
	rm.damage_door(ActorTuning.DOOR_RAM_DAMAGE)
	_check(not rm.door_broken and rm.door_hp > 0.0, "second ram still keeps door locked")
	var r3 := rm.damage_door(ActorTuning.DOOR_RAM_DAMAGE)
	_check(bool(r3["broken"]) and rm.door_broken and not rm.door_locked and rm.door_hp == 0.0, "third ram breaks the door open")
	rm.set_door_locked(true)
	_check(not rm.door_locked and not bool(rm.damage_door(50.0)["hit"]), "broken door ignores relock and further ram")
	rm.set_door_locked(false)
	_check(not rm.door_locked, "door unlock is idempotent")
	rm.free()
	# 玩家击退反馈: 写入击退速度与镜头震动, 物理帧推动身体, 传送后清零
	var fp := FirstPersonPlayer.new()
	root.add_child(fp)
	fp.set_physics_process(false)
	fp.apply_knockback(Vector3(1.0, 0.0, 0.0), 4.0)
	_check(fp.knock_vel.x > 3.5 and fp._shake > 0.0, "player knockback adds velocity and camera shake")
	var x0 := fp.global_position.x
	fp._physics_process(0.1)
	_check(fp.global_position.x > x0 + 0.1, "player knockback pushes body while sliding")
	fp.teleport(Vector3.ZERO, 0.0, 0.0)
	_check(fp.knock_vel == Vector3.ZERO, "teleport clears player knockback")
	root.remove_child(fp)
	fp.free()
	# NPC 击退: apply_knock 叠加击退速度并在下一次 tick 产生位移
	var dummy := GuardActor.new()
	root.add_child(dummy)
	dummy.global_position = Vector3.ZERO
	dummy.apply_knock(Vector3(1.0, 0.0, 0.0), 5.0)
	_check(dummy.knock_vel.x > 4.5, "npc apply_knock sets knockback velocity")
	dummy._tick_common(0.05)
	_check(dummy.global_position.x > 0.1 and dummy.knock_vel.x < 5.0, "npc knockback moves and decays")
	# 预判与拦截: 对快速移动的玩家, 拦截点与卡位点都在其当前位置前方
	var body := CharacterBody3D.new()
	root.add_child(body)
	body.global_position = Vector3(0.0, 0.0, 4.0)
	body.velocity = Vector3(0.0, 0.0, 4.0)
	dummy.player_ref = body
	var ip := dummy.intercept_point(8.0, 2.0)
	_check(ip.z > 5.0 and absf(ip.x) < 0.01, "intercept point leads a moving player")
	var bp := dummy.path_block_point(4.0, 0.5)
	_check(bp.z > 5.5, "path block point cuts ahead of the player's path")
	var pv := dummy.predict_player_pos(0.5)
	_check(is_equal_approx(pv.z, 6.0), "predict_player_pos extrapolates by velocity and time")
	dummy.free()
	root.remove_child(body)
	body.free()
	# 警卫前摇实测: 近身后约 0.22s 挥击并携带击退, 比 v0.7 的 0.55s 快
	var gd := GuardActor.new()
	root.add_child(gd)
	gd.setup(Items.ROLE_GUARD, [], rng)
	var target := CharacterBody3D.new()
	root.add_child(target)
	target.global_position = gd.global_position + Vector3(0.0, 0.0, 1.0)
	gd.player_ref = target
	var g_hits: Array = []
	gd.connect("strike_player", func(dmg: float, stun: float, fpos: Vector3, kn: float) -> void:
		g_hits.append({"dmg": dmg, "stun": stun, "from": fpos, "knock": kn})
	)
	gd.alert = ActorTuning.ALERT_TIER1 + 2.0
	gd.alert_idle = 99.0
	gd.alert_tier = 1
	# v0.9.2: 跳过一档到达警告宽限, 专测短前摇挥击
	gd._warned = true
	var elapsed := 0.0
	for i in 12:
		gd._process(0.05)
		elapsed += 0.05
		if not g_hits.is_empty():
			break
	_check(g_hits.size() == 1 and elapsed <= 0.35, "guard strike lands within short windup")
	if g_hits.size() == 1:
		var gh: Dictionary = g_hits[0]
		_check(is_equal_approx(float(gh["knock"]), ActorTuning.GUARD_STRIKE_KNOCK), "guard strike carries knockback")
		_check((gh["from"] as Vector3).distance_to(gd.global_position) < 0.6, "guard strike carries source position")
	gd.free()
	root.remove_child(target)
	target.free()
	# 服务员二阶段: 站定蓄力后朝玩家预判落点扔出餐盘
	var rm2 := RestaurantRoom.new()
	var player_node := Node3D.new()
	root.add_child(player_node)
	player_node.global_position = Vector3(5.0, 0.0, 4.0)
	var wt := WaiterActor.new()
	root.add_child(wt)
	wt.setup(rm2, Vector3(5.0, 0.0, 0.0))
	wt.player_ref = player_node
	wt.alert = ActorTuning.ALERT_TIER2 + 5.0
	wt.alert_idle = 99.0
	wt.alert_tier = 2
	var throws: Array = []
	wt.connect("throw_plate", func(_thrower: NpcActor, from_pos: Vector3, target_pos: Vector3, flight: float, dmg: float, stun: float, kn: float) -> void:
		throws.append({"from": from_pos, "target": target_pos, "flight": flight, "dmg": dmg, "stun": stun, "knock": kn})
	)
	var prog_mid := 0.0
	for i in 40:
		wt._process(0.033)
		var pr := wt.charge_progress()
		if pr > prog_mid and pr < 1.0:
			prog_mid = pr
		if not throws.is_empty():
			break
	_check(prog_mid > 0.0, "waiter throw exposes windup charge progress")
	_check(throws.size() == 1, "waiter tier 2 throws a plate")
	if throws.size() == 1:
		var th: Dictionary = throws[0]
		_check(is_equal_approx(float(th["dmg"]), ActorTuning.WAITER_THROW_DAMAGE) and is_equal_approx(float(th["knock"]), ActorTuning.WAITER_THROW_KNOCK), "plate carries damage and knockback")
		var tp: Vector3 = th["target"]
		_check(absf(tp.y - 1.05) < 0.01 and Vector2(tp.x - 5.0, tp.z - 4.0).length() < 1.5, "plate targets player area at chest height")
		_check(float(th["flight"]) >= 0.26 and float(th["flight"]) <= ActorTuning.WAITER_THROW_FLIGHT_MAX, "plate flight time is in range")
	wt.free()
	# 餐盘投掷物: 飞向目标命中玩家并发出命中信号, 未命中不触发
	var pj := PlateProjectile.new()
	root.add_child(pj)
	pj.setup(player_node)
	var plate_hits: Array = []
	pj.hit_player.connect(func(dmg: float, stun: float, fpos: Vector3, kn: float) -> void:
		plate_hits.append({"dmg": dmg, "knock": kn, "from": fpos})
	)
	pj.launch(Vector3(5.0, 1.45, 0.0), Vector3(5.0, 1.05, 4.0), 0.5, 9.0, 0.55, 4.8)
	for i in 40:
		if not is_instance_valid(pj):
			break
		pj._process(0.02)
	_check(plate_hits.size() == 1 and is_equal_approx(float(plate_hits[0]["dmg"]), 9.0) and is_equal_approx(float(plate_hits[0]["knock"]), 4.8), "plate hits player and reports damage and knockback")
	var pj2 := PlateProjectile.new()
	root.add_child(pj2)
	pj2.setup(player_node)
	var miss_hits := [0]
	pj2.hit_player.connect(func(_d: float, _s: float, _f: Vector3, _k: float) -> void: miss_hits[0] += 1)
	pj2.launch(Vector3(0.0, 1.45, 0.0), Vector3(0.0, 1.05, 4.0), 0.4, 9.0, 0.55, 4.8)
	for i in 30:
		if not is_instance_valid(pj2):
			break
		pj2._process(0.02)
	_check(miss_hits[0] == 0, "plate that misses the player deals no hit")
	root.remove_child(player_node)
	player_node.free()
	rm2.free()


func _test_v09() -> void:
	print("[v09]")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9070
	_check(ActorTuning.STAMINA_LEAP_COST >= 70.0 and ActorTuning.STAMINA_SPRINT_DRAIN >= 30.0, "leap costs 70 percent stamina and sprint drains fast")
	_check(ActorTuning.BITE_HUNGER >= 30.0 and ActorTuning.EAT_TIME_TABLE > 0.0, "eating is a charge action with big hunger gain")
	_check(ActorTuning.DOOR_RAM_COOLDOWN >= 4.9 and ActorTuning.DOOR_RAM_ALERT >= 35.0, "door ram has 5s cooldown and huge alert")
	_check(ActorTuning.GUARD_GATE_HP == 300.0 and ActorTuning.ALERT_HALL_IMMEDIATE >= ActorTuning.ALERT_TIER1, "gate guard has 300 hp and hall intrusion hits tier 1 instantly")
	# 钥匙与违禁物
	_check(Items.has("key_main") and Items.has("key_west") and Items.has("key_east"), "three keys exist")
	_check(Items.is_contraband(Items.make_instance("baton")) and Items.is_contraband(Items.make_instance("key_west")) and not Items.is_contraband(Items.make_instance("packed_chicken")), "contraband covers weapons and keys but not food")
	var keys_gate := Items.guard_keys(ActorTuning.GUARD_GATE_ROLE, rng)
	_check(not keys_gate.is_empty() and str(keys_gate[0].get("id", "")) == "key_main", "gate guard always carries main key")
	var found_key := false
	for i in 60:
		if not Items.guard_keys(ActorTuning.GUARD_ROLE, rng).is_empty():
			found_key = true
			break
	_check(found_key, "normal guards can carry secret door keys")
	# 暗门与违禁区
	var rm := RestaurantRoom.new()
	_check(rm.secret_door_locked("west") and rm.secret_door_locked("east"), "both secret doors start locked")
	_check(rm.unlock_secret_door("west") and not rm.secret_door_locked("west"), "west secret door unlocks with key")
	var b1 := rm.damage_secret_door("east", ActorTuning.DOOR_RAM_DAMAGE)
	_check(bool(b1["hit"]) and not bool(b1["broken"]), "east secret door takes ram damage")
	rm.damage_secret_door("east", ActorTuning.DOOR_RAM_DAMAGE)
	var b3 := rm.damage_secret_door("east", ActorTuning.DOOR_RAM_DAMAGE)
	_check(bool(b3["broken"]) and rm.secret_door_broken("east"), "east secret door breaks after three rams")
	_check(rm.in_restricted_zone(Vector3(6.0, 0.0, -7.5)) and rm.in_restricted_zone(Vector3(-14.0, 0.0, 2.0)), "staff area and dark zones are restricted")
	_check(not rm.in_restricted_zone(Vector3(5.0, 0.0, 2.0)) and not rm.in_restricted_zone(Vector3(-7.0, 0.0, -7.0)), "hall and dining area are not restricted")
	_check(rm.obstacle_circles().size() == 12, "twelve table obstacle circles")
	_check(rm.stand_point(0, "east").x > rm.stand_point(0, "west").x, "stand points support both seat sides")
	rm.free()
	# NPC 绕桌避让
	var stub := ObstacleStub.new()
	root.add_child(stub)
	var walker := DinerActor.new()
	root.add_child(walker)
	walker.game_ref = stub
	walker.global_position = Vector3(-1.2, 0.0, 0.0)
	walker.move_step(Vector3(0.3, 0.0, 0.0))
	_check(absf(walker.global_position.z) > 0.01 or walker.global_position.x < -1.1, "move_step slides around table obstacle")
	root.remove_child(walker)
	walker.free()
	root.remove_child(stub)
	stub.free()
	# 警卫二档扑倒: 进入 pin 状态并发出 pounce_player
	var pg := GuardActor.new()
	root.add_child(pg)
	pg.setup(ActorTuning.GUARD_ROLE, [], rng)
	pg.global_position = Vector3(0.0, 0.0, 0.0)
	pg.alert = ActorTuning.GUARD_POUNCE_SWARM_ALERT
	pg.alert_tier = 2
	pg.alert_idle = 90.0
	pg._state = "chase"
	var pp := FirstPersonPlayer.new()
	root.add_child(pp)
	pp.teleport(Vector3(0.0, 0.0, 2.6), 0.0, 0.0)
	pg.player_ref = pp
	var pounced := [0]
	pg.pounce_player.connect(func(_g): pounced[0] += 1)
	pg.set_process(true)
	for i in 90:
		pg._process(0.03)
		if pounced[0] > 0:
			break
	_check(pounced[0] == 1 and pg.is_pinning(), "tier 2 guard pounces and pins the player")
	root.remove_child(pg)
	pg.free()
	root.remove_child(pp)
	pp.free()
	# 大门警卫执勤: 走到大门蓄力后发出 door_duty_done
	var dg := GuardActor.new()
	root.add_child(dg)
	dg.setup(ActorTuning.GUARD_GATE_ROLE, [Vector3(8.6, 0.0, 4.8)], rng)
	dg.global_position = Vector3(8.6, 0.0, 4.8)
	var done_actions: Array = []
	dg.door_duty_done.connect(func(act: String) -> void: done_actions.append(act))
	dg.order_door_duty("lock")
	for i in 140:
		dg._process(0.04)
		if not done_actions.is_empty():
			break
	_check(done_actions.has("lock"), "gate guard walks to door and charges lock duty")
	_check(dg.hp == 300.0 and dg.has_item_id("key_main"), "gate guard is 300 hp with main key")
	root.remove_child(dg)
	dg.free()
	# 人数常量
	_check(RestaurantGame.NPC_DINER_COUNT == 8 and RestaurantGame.GUARD_COUNT == 6 and RestaurantGame.WAITER_COUNT == 4, "v0.9 population constants are raised")


func _test_v092() -> void:
	print("[v092]")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9200
	_check(ActorTuning.GUARD_ARRIVE_WARN_TIME >= 1.0 and ActorTuning.GUARD_WARN_DIST > ActorTuning.GUARD_STRIKE_RANGE, "tier 1 guard warns at standoff distance before striking")
	_check(ActorTuning.WAITER_SUPERVISE_NEAR >= 2.8 and ActorTuning.WAITER_SUPERVISE_FAR > ActorTuning.WAITER_SUPERVISE_NEAR, "waiter keeps a supervise band instead of sticking to the player")
	# 警戒一档刚到: 先警告不动手
	var g := GuardActor.new()
	root.add_child(g)
	g.setup(ActorTuning.GUARD_ROLE, [], rng)
	g.global_position = Vector3.ZERO
	var target := Node3D.new()
	root.add_child(target)
	target.global_position = Vector3(0.0, 0.0, 1.5)
	g.player_ref = target
	g.alert = ActorTuning.ALERT_TIER1 + 2.0
	g.alert_idle = 99.0
	g.alert_tier = 1
	var hits := [0]
	g.connect("strike_player", func(_dmg: float, _stun: float, _fpos: Vector3, _kn: float) -> void: hits[0] += 1)
	g._process(0.15)
	_check(g._state == "warn" and g._warn_t > 0.0 and hits[0] == 0, "tier 1 guard warns first instead of striking on arrival")
	_check(g.global_position.z < 0.0, "warning guard backs off out of strike range")
	# 被玩家主动攻击则立刻结束警告
	g.take_hit(10.0, 0.0, Vector3.ZERO, 0.0, false)
	_check(is_zero_approx(g._warn_t), "attacking a warning guard cancels the warning grace")
	root.remove_child(g)
	g.free()
	root.remove_child(target)
	target.free()
	# 服务员一档: 贴近时会后退, 处于监督带内时原地站定
	var rm := RestaurantRoom.new()
	var wt := WaiterActor.new()
	root.add_child(wt)
	wt.setup(rm, Vector3.ZERO)
	var wp := Node3D.new()
	root.add_child(wp)
	wt.player_ref = wp
	wt.alert = ActorTuning.ALERT_TIER1 + 2.0
	wt.alert_idle = 99.0
	wt.alert_tier = 1
	wt.global_position = Vector3.ZERO
	wp.global_position = Vector3(0.0, 0.0, 1.6)
	wt._process(0.2)
	_check(wt.global_position.distance_to(wp.global_position) > 1.75, "tier 1 waiter backs away when the player gets too close")
	wt.global_position = Vector3(0.0, 0.0, 4.2)
	wp.global_position = Vector3.ZERO
	wt._process(0.2)
	_check(absf(wt.global_position.z - 4.2) < 0.05, "tier 1 waiter holds position inside supervise band")
	root.remove_child(wt)
	wt.free()
	root.remove_child(wp)
	wp.free()
	rm.free()


func _test_v091() -> void:
	print("[v091]")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9170
	_check(ActorTuning.HATRED_AFTER_ATTACK_DROP > 0.0 and ActorTuning.PURSUIT_NO_HIT_TIME > 0.0, "post-attack hatred drop and pursuit timeout are configured")
	_check(ActorTuning.DINER_PURSUIT_HATRED_DROP > 0.0 and ActorTuning.GUARD_PURSUIT_ALERT_DROP > 0.0 and ActorTuning.GUARD_PURSUIT_ALERT_DROP_T2 > 0.0, "fruitless pursuit decays diner hatred and guard alert")
	_check(ActorTuning.GUARD_TIER1_POUNCE_CHANCE < ActorTuning.GUARD_TIER2_POUNCE_CHANCE and ActorTuning.GUARD_TIER1_POUNCE_CHANCE > 0.0 and ActorTuning.GUARD_TIER2_POUNCE_CHANCE <= 1.0, "tier 1 pounce chance is lower than tier 2")
	_check(ActorTuning.MANAGER_SLAM_ALERT > 0.0 and ActorTuning.MANAGER_SLAM_HATRED > 0.0, "manager slam raises nearby alert and hatred")
	_check(ActorTuning.HUNGER_OVERFLOW_DAMAGE_PER_POINT > 0.0, "hunger overflow damage configured")
	# 食客攻击命中后仇恨下降一截
	var d := DinerActor.new()
	root.add_child(d)
	d.setup(DinerLooks.random_diners(9171, 1)[0])
	var target := Node3D.new()
	root.add_child(target)
	d.global_position = Vector3.ZERO
	target.global_position = Vector3(0.0, 0.0, 0.9)
	d.player_ref = target
	d.add_hatred(60.0)
	d._process(0.016)
	_check(not d.is_seated_at_table(), "diner enters chase for post-attack test")
	var before_h := d.hatred
	var hits := [0]
	d.connect("strike_player", func(_dmg: float, _stun: float, _fpos: Vector3, _kn: float) -> void: hits[0] += 1)
	d._atk_cd = 0.0
	d._process(0.016)
	_check(hits[0] == 1, "diner strikes target in range")
	_check(is_equal_approx(d.hatred, before_h - ActorTuning.HATRED_AFTER_ATTACK_DROP), "diner drops hatred after landing a hit")
	# 持续追击却打不到目标, 仇恨持续下降
	d.hatred = 60.0
	d._state = "chasing"
	d._pursuit_t = ActorTuning.PURSUIT_NO_HIT_TIME + 0.1
	target.global_position = Vector3(0.0, 0.0, 4.0)
	d._atk_cd = 5.0
	var before_p := d.hatred
	d._process(0.2)
	_check(d.hatred < before_p, "diner loses hatred after fruitless pursuit")
	root.remove_child(d)
	d.free()
	root.remove_child(target)
	target.free()
	# 警卫持续追击却打不到目标, 警戒下降直至退出一档
	var g := GuardActor.new()
	root.add_child(g)
	g.setup(ActorTuning.GUARD_ROLE, [], rng)
	g.global_position = Vector3.ZERO
	var gt := Node3D.new()
	root.add_child(gt)
	gt.global_position = Vector3(0.0, 0.0, 4.0)
	g.player_ref = gt
	g.alert = 45.0
	g.alert_idle = 99.0
	g.alert_tier = 1
	g._warned = true
	g._state = "chase"
	g._struck_once = true
	g._pursuit_t = ActorTuning.PURSUIT_NO_HIT_TIME + 0.1
	var before_a := g.alert
	g._process(0.2)
	_check(g.alert < before_a, "guard alert decays after fruitless pursuit")
	for i in 120:
		g._process(0.05)
		if g.alert_tier == 0:
			break
	_check(g.alert_tier == 0, "guard leaves alert once pursuit decay drops below tier 1")
	# 扑倒概率: 二档必定触发, 一档低概率
	g.rng = rng
	var t1 := 0
	var t2 := 0
	var n := 400
	for i in n:
		g._pounce_roll_cd = 0.0
		if g._roll_pounce(1):
			t1 += 1
		g._pounce_roll_cd = 0.0
		if g._roll_pounce(2):
			t2 += 1
	_check(t2 == n and float(t1) / float(n) < 0.55 and t1 > 0, "tier 2 pounce always triggers while tier 1 is occasional")
	root.remove_child(g)
	g.free()
	root.remove_child(gt)
	gt.free()
	# 安抚降低仇恨
	var d2 := DinerActor.new()
	root.add_child(d2)
	d2.setup(DinerLooks.random_diners(9172, 1)[0])
	d2.hatred = 80.0
	d2.reduce_hatred(24.0)
	_check(is_equal_approx(d2.hatred, 56.0), "reduce_hatred calms a diner by fixed amount")
	root.remove_child(d2)
	d2.free()


func _test_v0100() -> void:
	print("[v0100]")
	var rng := RandomNumberGenerator.new()
	rng.seed = 10060
	# 饱食溢出线性扣血: 差 30 满时吃 +40 扣 10 血; 当前每口 +38 则扣 8 血
	_check(is_equal_approx(RestaurantGame.hunger_overflow_damage(70.0, 40.0), 10.0), "overflow converts excess 10 hunger to 10 hp damage")
	_check(is_equal_approx(RestaurantGame.hunger_overflow_damage(70.0, ActorTuning.BITE_HUNGER), 8.0), "overflow with bite gain 38 at hunger 70 is 8 hp")
	_check(is_equal_approx(RestaurantGame.hunger_overflow_damage(30.0, 40.0), 0.0), "no overflow damage when hunger fits")
	_check(is_equal_approx(RestaurantGame.hunger_overflow_damage(100.0, 40.0), 40.0), "full hunger turns whole gain into damage")
	# 狗警卫: 300 血, 30 发手枪, 近距离开枪, 低血或高警戒切狗形态
	var dog := BossGuardActor.new()
	root.add_child(dog)
	dog.setup(rng)
	_check(is_equal_approx(dog.max_hp, ActorTuning.DOG_BOSS_HP) and is_equal_approx(dog.hp, 300.0), "dog boss starts with 300 hp")
	_check(dog.inventory != null and dog.debug_ammo() == Items.DOG_BOSS_AMMO, "dog boss spawns with 30 pistol rounds")
	_check(dog.form == Villains.GUARD_FORM_HUMAN, "dog boss starts in human form")
	var target := Node3D.new()
	root.add_child(target)
	target.global_position = Vector3(0.0, 0.0, 5.0)
	dog.player_ref = target
	dog.global_position = Vector3.ZERO
	var dog_hits := [0]
	dog.strike_player.connect(func(_dmg: float, _st: float, _fp: Vector3, _kn: float) -> void: dog_hits[0] += 1)
	dog.provoke_boss(ActorTuning.DOG_BOSS_ENGAGE_ALERT, "")
	dog.set_player_target()
	dog._process(0.05)
	_check(dog.charge_kind == "shoot", "dog boss begins pistol aim when player in range")
	dog._process(0.5)
	_check(dog_hits[0] == 1 and dog.debug_ammo() == Items.DOG_BOSS_AMMO - 1, "dog boss fires pistol and consumes one round")
	dog.debug_set_hp(199.0)
	dog._process(0.02)
	_check(dog.form == Villains.GUARD_FORM_DOG, "dog boss shifts to dog form below 200 hp")
	dog.global_position = Vector3.ZERO
	target.global_position = Vector3(0.0, 0.0, 10.0)
	dog._process(0.1)
	_check(dog.global_position.z > 0.2, "dog form locks on and chases target in sight")
	# 无视野时仍向目标嗅探靠近 (速度更慢)
	dog.global_position = Vector3.ZERO
	dog.rotation.y = PI
	target.global_position = Vector3(0.0, 0.0, 12.0)
	dog._state = "chase"
	dog._bite_cd = 1.0
	dog._process(0.1)
	_check(dog.charge_kind == "" and dog.global_position.z > 0.05 and dog.global_position.z < 0.5, "dog form sniffs toward target without sight at slower speed")
	root.remove_child(dog)
	dog.free()
	root.remove_child(target)
	target.free()
	# 店长艾慕杰: 500 血, 一阶段闲逛并定时随机加餐, 二阶段锁定目标瞬移头顶压击并被眩晕打断
	var mgr := ManagerActor.new()
	root.add_child(mgr)
	mgr.setup()
	_check(is_equal_approx(mgr.max_hp, ActorTuning.MANAGER_BOSS_HP) and is_equal_approx(mgr.hp, 500.0), "manager boss starts with 500 hp")
	var mt := Node3D.new()
	root.add_child(mt)
	mt.global_position = Vector3(0.0, 0.0, 5.0)
	mgr.player_ref = mt
	var feeds := [0]
	var random_feeds := [0]
	var slams := [0]
	mgr.force_feed.connect(func(count: int) -> void: feeds[0] += count)
	mgr.feed_random_requested.connect(func() -> void: random_feeds[0] += 1)
	mgr.slam_attack.connect(func(_pos: Vector3, _r: float, _d: float, _s: float, _k: float) -> void: slams[0] += 1)
	mgr.engage_phase(1)
	mgr.global_position = Vector3(0.0, 0.0, 2.4)
	mgr._feed_cd = 0.0
	mgr._wander_pause = 0.0
	mgr._wander_i = 1
	mgr._process(0.05)
	_check(random_feeds[0] == 1 and mgr.phase == 1 and feeds[0] == 0, "manager phase 1 wanders and requests random extra dish on cooldown")
	mgr.engage_phase(2)
	mgr.lock_to_player()
	mgr._slam_cd = 0.0
	mgr._slam_active = false
	mgr._process(0.02)
	_check(mgr.debug_slam_active() and mgr.charge_kind == "manager_slam" and mgr.model.position.y >= ActorTuning.MANAGER_SLAM_HEIGHT - 0.05, "manager phase 2 hovers above locked target and telegraphs slam")
	for i in 60:
		mgr._process(0.05)
		if not mgr.debug_slam_active():
			break
	_check(slams[0] == 1 and not mgr.debug_slam_active() and absf(mgr.model.position.y) < 0.05, "manager slam lands and resets height")
	mgr._slam_cd = 0.0
	mgr._slam_active = false
	mgr._process(0.02)
	var had_slam: bool = mgr.debug_slam_active()
	mgr.stun_timer = 0.5
	mgr._process(0.05)
	_check(had_slam and not mgr.debug_slam_active() and absf(mgr.model.position.y) < 0.05, "stunning manager interrupts the slam windup")
	root.remove_child(mgr)
	mgr.free()
	root.remove_child(mt)
	mt.free()


func _test_v0110() -> void:
	print("[v0110]")
	# 用餐倒计时与 NPC 连锁冲突数值
	_check(ActorTuning.MEAL_LIMIT_MIN >= 120.0 and ActorTuning.MEAL_LIMIT_MAX <= 240.0 and ActorTuning.MEAL_LIMIT_MIN < ActorTuning.MEAL_LIMIT_MAX, "meal countdown range is around 3 minutes")
	_check(ActorTuning.NPC_CONFLICT_CHAIN_RADIUS > 0.0 and ActorTuning.NPC_CONFLICT_CHAIN_CHANCE > 0.0 and ActorTuning.NPC_CONFLICT_CHAIN_CHANCE < 1.0, "npc conflict chain reaction configured")
	_check(ActorTuning.NPC_BODY_SEPARATION_ITER >= 1 and ActorTuning.NPC_BODY_SEPARATION_PAD >= 0.0, "npc body separation configured")
	_check(ActorTuning.MANAGER_NO_EAT_PHASE2_GRACE > 0.0 and ActorTuning.MANAGER_SLAM_ALERT > 0.0, "manager no-eat phase 2 and slam alert configured")
	# NPC 圆形脚底会被墙体推出
	var rm := RestaurantRoom.new()
	rm._npc_blockers.append(Rect2(0.0, 0.0, 2.0, 2.0))
	var pushed := rm.resolve_npc_circle(Vector3(1.0, 0.0, 1.0), 0.30)
	_check(pushed.x <= -0.29 or pushed.x >= 2.29 or pushed.z <= -0.29 or pushed.z >= 2.29, "npc circle is pushed out of wall blocker")
	# 上锁的大门同样阻挡 NPC
	rm.set_door_locked(true)
	var dc := RestaurantRoom.DOOR_CENTER
	var dp := rm.resolve_npc_circle(Vector3(dc.x, 0.0, dc.z), 0.31)
	_check(absf(dp.z - dc.z) > 0.25, "locked main door blocks npc circle")
	# 上锁暗门阻挡 NPC
	rm.set_door_locked(false)
	var info: Dictionary = RestaurantRoom.SECRET_DOORS["west"]
	var sc: Vector3 = info["center"]
	rm.secret_locked["west"] = true
	rm.secret_broken["west"] = false
	var sp := rm.resolve_npc_circle(Vector3(sc.x, 0.0, sc.z), 0.31)
	_check(absf(sp.z - sc.z) > 0.25, "locked secret door blocks npc circle")
	rm.free()
	# 冲突状态启动: 被袭击的食客可进入反抗/逃跑
	var d := DinerActor.new()
	root.add_child(d)
	d.setup(DinerLooks.random_diners(1101, 1)[0])
	var other := DinerActor.new()
	root.add_child(other)
	other.setup(DinerLooks.random_diners(1102, 1)[0])
	d.start_conflict(other, false, 9.0)
	_check(d.conflict_active and d.conflict_target == other and not d.conflict_fleeing, "npc conflict starts with attacker target")
	d._die()
	_check(not d.conflict_active, "npc death clears conflict state")
	root.remove_child(d)
	d.free()
	root.remove_child(other)
	other.free()
	# 狗警卫人形态更壮且带重装细节
	var dog_model := GuardDogModel.new()
	_check(dog_model.HUMAN_SCALE.x > 1.22 and dog_model.HUMAN_SCALE.z > 1.22, "dog guard human form is bulkier than v0.10")
	dog_model.free()


func _test_v0120() -> void:
	print("[v0120]")
	# v0.12.0: 用餐时限缩短到三分钟左右, 店长正常积累变慢且吃东西会缓解警戒
	_check(ActorTuning.MEAL_LIMIT_MIN == 150.0 and ActorTuning.MEAL_LIMIT_MAX == 210.0, "meal countdown is centered on three minutes")
	_check(ActorTuning.MANAGER_NO_EAT_ALERT_RATE <= 1.2, "manager normal alert accumulation is slowed down")
	_check(ActorTuning.MANAGER_EAT_ALERT_RELIEF > 0.0, "eating relieves part of manager alert")
	_check(ActorTuning.DINER_FULL_AT > 0.0 and ActorTuning.DINER_WASTE_ALERT_RATE > 0.0, "diner hunger and waste alert configured")
	# 食客吃饭: 一口后很快吃饱并留下剩菜, 产生个人反派警戒
	var d := DinerActor.new()
	root.add_child(d)
	d.setup(DinerLooks.random_diners(1201, 1)[0])
	var dish := DishMesh.make("roast", false)
	root.add_child(dish)
	d.assign_meal(dish)
	d.begin_meal(70.0, 0.05)
	d._process(0.6)
	_check(d.hunger >= ActorTuning.DINER_FULL_AT and d.stuffed, "diner gets full after eating a bite")
	_check(d.hp < ActorTuning.NPC_MAX_HP and d.hp > 0.0, "hunger overflow damages overeating diner")
	_check(d.is_wasting() and d.leftover_bites() > 0, "stuffed diner leaves leftover dish")
	d.add_staff_alert(ActorTuning.ALERT_TIER1)
	_check(d.staff_alert_tier == 1, "diner personal staff alert reaches tier 1")
	root.remove_child(d)
	d.free()
	root.remove_child(dish)
	dish.free()
	# 店长警戒正常积累速率比 v0.11 更慢
	_check(ActorTuning.MANAGER_NO_EAT_ALERT_RATE < 2.4, "manager no-eat alert rate is lower than v0.11")


func _test_v0130() -> void:
	print("[v0130]")
	_check(ActorTuning.MANAGER_NO_EAT_GRACE == 20.0 and ActorTuning.MANAGER_EAT_ALERT_RELIEF == 10.0, "manager waits 20s and each bite relieves 10 alert")
	_check(ActorTuning.WAITER_TIER2_ALERT > ActorTuning.ALERT_TIER2 and ActorTuning.GUARD_TIER2_ALERT > ActorTuning.ALERT_TIER2 and ActorTuning.MANAGER_PHASE2_ALERT > 75.0, "waiter, guard and manager tier 2 thresholds are raised")
	_check(ActorTuning.WAITER_ALERT_GAIN_SCALE == 1.0 and ActorTuning.MEAL_TIMEOUT_STAFF_ALERT == 0.0 and ActorTuning.MEAL_TIMEOUT_DOG_ALERT > 0.0, "waiter alert gain restored and timeout now affects dog guard")
	# 寻路绕墙: 中间一堵横墙, 路径需要绕到墙端外侧而不是直接穿墙
	var rm := RestaurantRoom.new()
	rm._npc_blockers.append(Rect2(-3.0, -0.2, 6.0, 0.4))
	rm._npc_blockers.append(Rect2(-18.2, -13.3, 0.2, 19.6))
	rm._npc_blockers.append(Rect2(29.1, -13.3, 0.2, 19.6))
	rm._npc_blockers.append(Rect2(-18.2, -13.3, 47.5, 0.2))
	rm._npc_blockers.append(Rect2(-18.2, 6.0, 47.5, 0.2))
	var path := rm.find_npc_path(Vector3(0.0, 0.0, -2.0), Vector3(0.0, 0.0, 2.0))
	_check(path.size() >= 2, "navigator produces detour waypoints around a wall")
	var detour_ok := path.size() >= 2
	if detour_ok:
		for pt in path:
			if rm._nav_blocked(pt.x, pt.z):
				detour_ok = false
	_check(detour_ok, "navigation path waypoints avoid blocked cells")
	_check(rm.find_npc_path(Vector3(0.0, 0.0, -2.0), Vector3(0.0, 0.0, -1.2)).size() == 1, "clear line of sight uses single direct waypoint")
	rm.free()
	# 服务员警戒增益降低
	var wt := WaiterActor.new()
	root.add_child(wt)
	wt.setup(RestaurantRoom.new(), Vector3.ZERO)
	wt.add_alert(20.0)
	_check(is_equal_approx(wt.alert, 20.0), "waiter uses base alert gain scale")
	root.remove_child(wt)
	wt.free()
	# 狗警卫优先目标切换与食客待吃队列
	var dog := BossGuardActor.new()
	root.add_child(dog)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1301
	dog.setup(rng)
	_check(not dog.has_priority_target(), "dog boss starts with player as default target")
	var d1 := DinerActor.new()
	root.add_child(d1)
	d1.setup(DinerLooks.random_diners(1302, 1)[0])
	var extra := DishMesh.make("cake", false)
	var base_dish := DishMesh.make("soup", false)
	root.add_child(extra)
	root.add_child(base_dish)
	d1.assign_meal(base_dish)
	d1.add_extra_meal(extra)
	_check(d1.pending_dishes.size() == 1, "extra dish is queued behind current dish")
	base_dish.bites = 0
	_check(d1._next_pending_meal() and d1.meal_dish == extra, "queued extra dish becomes active after current dish empties")
	d1.begin_meal(90.0, 0.05)
	d1._process(0.3)
	_check(d1.is_wasting() and d1.leftover_bites() > 0, "diner wastes active dish when full")
	dog.set_priority_target(d1)
	_check(dog.has_priority_target() and dog.target_npc == d1, "dog boss can lock onto overdue diner")
	root.remove_child(dog)
	dog.free()
	root.remove_child(d1)
	d1.free()
	root.remove_child(extra)
	extra.free()
	root.remove_child(base_dish)
	base_dish.free()


func _test_v0140() -> void:
	print("[v0140]")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1401
	_check(ActorTuning.RETALIATE_WINDUP > 0.0 and ActorTuning.RETALIATE_MAX_TIME > 0.0, "one-time retaliation timings configured")
	_check(ActorTuning.MANAGER_FEED_COOLDOWN == 30.0 and ActorTuning.MANAGER_WANDER_PAUSE > 0.0, "manager phase 1 wanders and feeds every 30s")
	_check(ActorTuning.MANAGER_PHASE2_LOCK_GRACE == 30.0 and ActorTuning.MANAGER_SLAM_TARGET_HATRED_RADIUS > 0.0, "manager phase 2 locks no-eat target and spreads hatred")
	_check(ActorTuning.DINER_PANIC_TIME > 0.0 and ActorTuning.DINER_SABOTAGE_CHANCE > 0.0 and ActorTuning.GATE_ESCAPE_OUT_POS.z > ActorTuning.GATE_ESCAPE_WAIT_POS.z, "diner escape and sabotage configured")
	_check(Villains.WAITER_ALERT_RULE.contains("盘子") and Villains.GUARD_ALERT_RULE.contains("禁区") and Villains.DOG_ALERT_RULE.contains("超时") and Villains.MANAGER_ALERT_RULE.contains("仇恨"), "villain page alert rules cover all four roles")
	# 所有角色受击进入一次回击: 警卫被打后回击一次并下降仇恨, 不再靠受击直接涨警戒
	var target := Node3D.new()
	root.add_child(target)
	target.global_position = Vector3(1.1, 0.0, 0.0)
	var g := GuardActor.new()
	root.add_child(g)
	g.setup(ActorTuning.GUARD_ROLE, [], rng)
	g.player_ref = target
	var hits := [0]
	g.connect("strike_player", func(_dmg: float, _st: float, _fp: Vector3, _kn: float) -> void: hits[0] += 1)
	g.take_hit(12.0, 0.0, Vector3.ZERO, 0.0, false)
	_check(g.is_retaliating() and g.hatred >= ActorTuning.HATRED_TRIGGER and g.alert <= 0.001, "guard hit starts retaliation without adding alert")
	var start_h := g.hatred
	for i in 100:
		g._process(0.05)
		if not g.is_retaliating():
			break
	_check(hits[0] == 1 and not g.is_retaliating() and g.hatred < start_h, "guard retaliates once then calms down")
	# 狗警卫锁定食客时瞄准点是食客而非玩家, 清空目标后不再默认追玩家
	var dog := BossGuardActor.new()
	root.add_child(dog)
	dog.setup(rng)
	dog.player_ref = target
	target.global_position = Vector3(0.0, 0.0, 6.0)
	var dn := DinerActor.new()
	root.add_child(dn)
	dn.setup(DinerLooks.random_diners(1402, 1)[0])
	dn.global_position = Vector3(4.0, 0.0, 1.0)
	dog.set_priority_target(dn)
	_check(dog.has_priority_target() and dog._target_pos().distance_to(dn.global_position) < 0.05, "dog boss aims at locked diner instead of player")
	dog.clear_attack_target()
	_check(not dog.has_attack_target() and not dog.has_priority_target(), "dog boss clears target instead of falling back to player")
	# 店长一阶段闲逛移动, 二阶段锁定食客瞄准点跟随食客
	var mgr := ManagerActor.new()
	root.add_child(mgr)
	mgr.setup()
	mgr.player_ref = target
	mgr.engage_phase(1)
	mgr.global_position = ManagerActor.HOME_POS
	mgr._feed_cd = 30.0
	mgr._wander_pause = 0.0
	mgr._wander_i = 1
	mgr._process(0.25)
	_check(mgr.global_position.distance_to(ManagerActor.HOME_POS) > 0.15, "manager phase 1 wanders around the restaurant")
	mgr.engage_phase(2)
	mgr.lock_to_npc(dn)
	_check(mgr.has_lock_target() and mgr._target_pos().distance_to(dn.global_position) < 0.05, "manager phase 2 locks no-eat diner as slam target")
	# 食客吃不完转向逃生
	dn.begin_escape()
	_check(dn.is_trying_to_escape(), "unfinished diner can begin escaping")
	root.remove_child(mgr)
	mgr.free()
	root.remove_child(dog)
	dog.free()
	root.remove_child(dn)
	dn.free()
	root.remove_child(g)
	g.free()
	root.remove_child(target)
	target.free()


class ObstacleStub extends Node:
	func obstacle_circles() -> Array:
		return [{"pos": Vector3.ZERO, "r": 1.04}]


func _test_profile() -> void:
	print("[profile]")
	var path := Profile.PATH
	var backup := ""
	var had_file := FileAccess.file_exists(path)
	if had_file:
		backup = FileAccess.get_file_as_string(path)
	var p := Profile.load_profile()
	p.look = {"head": "skin_0", "upper": "u_hoodie_0", "lower": "l_work_3", "deco": "apron"}
	p.music_on = true
	p.save()
	var q := Profile.load_profile()
	_check(q.look["upper"] == "u_hoodie_0" and q.look["deco"] == "apron", "look roundtrip")
	_check(q.music_on == true, "music flag roundtrip")
	# 恢复现场
	if had_file:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))