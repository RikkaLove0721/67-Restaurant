class_name HelpPage
extends Control

## 游戏帮助: 整幅页面, 可滚动, 版式参照曲率启动帮助页 (分节标题 + 正文 + 按键标签).

signal closed

const COLUMN_WIDTH := 960.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.933, 0.957, 0.973, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var title := Label.new()
	title.text = "游戏帮助"
	title.anchor_left = 0.0
	title.anchor_right = 0.0
	title.anchor_top = 0.0
	title.anchor_bottom = 0.0
	title.offset_left = 40.0
	title.offset_right = 260.0
	title.offset_top = 20.0
	title.offset_bottom = 54.0
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(title, 20, UIStyle.INK, 700, 1)
	add_child(title)

	var back := Button.new()
	back.text = "返回"
	back.focus_mode = Control.FOCUS_NONE
	back.anchor_left = 1.0
	back.anchor_right = 1.0
	back.anchor_top = 0.0
	back.anchor_bottom = 0.0
	back.offset_left = -108.0
	back.offset_right = -40.0
	back.offset_top = 21.0
	back.offset_bottom = 53.0
	UIStyle.style_pill_button(back, 13)
	back.pressed.connect(func() -> void: closed.emit())
	add_child(back)

	var line := UIStyle.hline()
	line.anchor_left = 0.0
	line.anchor_right = 1.0
	line.offset_top = 68.0
	line.offset_bottom = 69.0
	add_child(line)

	var scroll := ScrollContainer.new()
	scroll.anchor_left = 0.0
	scroll.anchor_right = 1.0
	scroll.anchor_top = 0.0
	scroll.anchor_bottom = 1.0
	scroll.offset_left = 0.0
	scroll.offset_right = 0.0
	scroll.offset_top = 69.0
	scroll.offset_bottom = 0.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var outer := MarginContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("margin_left", 40)
	outer.add_theme_constant_override("margin_right", 40)
	outer.add_theme_constant_override("margin_top", 18)
	outer.add_theme_constant_override("margin_bottom", 36)
	scroll.add_child(outer)

	var row := HBoxContainer.new()
	outer.add_child(row)
	row.add_child(UIStyle.spacer(true))

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(COLUMN_WIDTH, 0.0)
	col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	col.add_theme_constant_override("separation", 20)
	row.add_child(col)
	row.add_child(UIStyle.spacer(true))

	_add_section(col, "目标", [
		"你在一家巨大的餐厅里。规则只有一条：离开餐厅就算赢。",
		"把该吃的东西全部吃完，可以走正门体面离场；吃不完想走，就是逃跑，狗警卫会追出来。吃与逃之间的取舍，是每一局的核心。",
	])
	_add_section(col, "当前版本", [
		"v%s 加入两大首领与饱食溢出规则：狗警卫与店长艾慕杰正式接入对局并可被攻击，顶部显示首领血条；吃饱后不再禁止进食，改为每口超出满饱食的部分按 1:1 扣生命；携带打包食物、长时间不吃、破坏店门与偷窃都会拉高店长警戒。" % GameVersion.VERSION,
		"结账必须先把桌上菜清盘（吃掉或打包）；结账后大门不会自动解锁，需要到大堂找大门警卫按 E 请他走到大门处蓄力开门。登记后也由大门警卫亲自走到大门处蓄力上锁。",
	])
	_add_section(col, "基本操作", [
		"%s%s%s%s 移动　%s 视角　%s 交互（吃菜、就座、起身、登记、结账、请开门、用钥匙开暗门）、隐匿偷窃、急迫突击与撞门　%s 拾取地面道具、与当前栏交换或打包桌上菜　%s 使用/攻击/急迫飞扑　%s 隐匿　%s 急迫　%s 或滚轮 切换快捷栏　%s 背包　%s 关闭页面或暂停" % [
			_key("W"), _key("A"), _key("S"), _key("D"),
			_key("鼠标"), _key("E"), _key("F"), _key("左键"),
			_key("Ctrl"), _key("Shift"), _key("1-3"), _key("B"), _key("Esc"),
		],
		"对准桌上的菜按 E 会开始蓄力进食（约 1 秒，进度环走完才吃下一口），期间移动、受击或被扣押都会打断；按 F 可以把整道菜打包进当前快捷栏，剩余口数变成使用次数，拿在手上按左键也要蓄力吃。每桌东西两侧的凳子都能按 E 就座。",
		"菜全部上齐并清盘后才能到前台按 E 确认结账（只吃一部分不能结账）。背包里带着没吃完的食物会被前台检测到：虽然放行，但店长警戒会跳升，并在店内持续上涨；带着打包食物进入安保大厅上涨更快。",
		"到前台登记后才算正式开始：登记后大门警卫会走到大门处蓄力上锁；登记前在店内外自由进出不会触发结算。结账后不会自动解锁，需要到大堂按 E 请大门警卫开门。没结账就想走，可以在急迫状态下对准大门按 E 撞门：每次扣 34% 耐久，三下撞破后门扇倒地，逃出大门同样算胜利（显示为强行逃离）。",
	])
	_add_section(col, "状态与饱食", [
		"生命默认 100，饱食与体力各有一条上限 100 的进度条，显示在屏幕左下角。饱食随时间和活动下降：行走、奔跑与交互消耗更快。",
		"饱食过低或过高都会拖慢移速；饱食在 75 以上时会缓慢回复生命。每吃一口（桌上菜或打包食物）补充 38 点饱食。吃饱后仍可继续吃，但超出 100 的饱食会按 1:1 转化为生命伤害：例如差 30 点满时再吃一份 +40 饱食的食物，会直接扣掉 10 点生命，不能靠高饱食硬塞完成整桌。",
		"体力消耗大幅加快：按住 Shift 奔跑每秒消耗 34 点体力，停下约 1 秒后以每秒 14 点回复。急迫飞扑一次消耗 70% 体力，体力低于 70 时无法飞扑。",
	])
	_add_section(col, "隐匿与急迫", [
		"按住 Ctrl 进入隐匿：脚步更轻，移速变慢，准心对准 NPC 时会出现「E 偷窃」提示。偷窃需要 1.9 秒蓄力，屏幕中央出现圆形进度环；期间移动、目标移动、被击晕或离开隐匿都会中断。",
		"偷窃必须处于对方视野之外：在其背后，或对方已经眩晕、倒地。目标回头、被服务员或警卫看见并喊出来都会导致失败，被发现后对方会警觉并提高仇恨或警戒。成功后从对方身上随机取走一件道具，优先放进空闲快捷栏，其次背包，都满则掉在脚下。",
		"按住 Shift 进入急迫：移动时即为奔跑，对准 NPC 会出现「E 突击」，可将其踢飞并眩晕，有概率击落道具，也会迅速吸引周围人的仇恨与警戒。",
	])
	_add_section(col, "攻击与飞跃", [
		"当前快捷栏是空手或武器时，按左键挥击：空手伤害较低，武器按道具面板的伤害与眩晕结算，使用次数用完消失。",
		"隐匿状态下的攻击若足以打空对方生命，就是无声斩杀，不会引来周围人的警戒；否则按普通攻击结算并惊动旁人。",
		"急迫奔跑中按左键会向前飞跃一小段距离，命中敌人时附带突击效果，落地后有短暂后摇。",
	])
	_add_section(col, "吃", [
		"每道菜有固定口数：对准桌上的菜按 E 蓄力进食，进度环走完吃下一口，吃完自动清盘；也可以按 F 把整道菜打包进背包，剩下几口就是几次使用次数，拿在手上按左键蓄力吃。",
		"吃撑或太饿都会影响移速；溢出饱食会直接扣生命，规划进食节奏、边跑边消化或打包带走很重要。所有菜都清盘（吃掉或打包）后，前台才能确认结账。",
	])
	_add_section(col, "警戒与狗警卫", [
		"餐厅员工分服务员与警卫：偷盗、闹事、没吃完靠近大门、登记前在店里长时间逗留、闯入违禁区（服务员后勤处、领导办公室、警卫后勤处、东西暗区）都会提高警戒；未结账踏入安保大厅会立刻让全体警卫进入一档并持续上涨。撞门会极快拉高全体警戒，除堵门的两名警卫外，其余人会直接进入二档赶来抓人，所有撞门共享 5 秒冷却。",
		"服务员一档会停止上菜并在 3 到 5 米外跟着监督，你靠近会后退拉开距离，二档会在远处停下举臂蓄力，把餐盘朝你将要跑到的位置抛过来（贴近可以逼其收手）；警卫一档赶到后先口头警告约 2 秒并保持约 2.3 米距离，警告结束后才短前摇挥击并打落一件道具，之后只有较低概率转入蓄力扣押，警告期间攻击他会立刻结束宽限；二档有较高概率直接蓄力扣押，没收至多 5 件道具（直接收进警卫自己的背包）并原地禁足 8 秒，同时还会蓄力飞扑，扑倒命中后把你硬控压制 3.2 秒，其他警卫会被立刻拉高警戒一拥而上。扣押得手的瞬间会震慑附近食客，让他们的仇恨瞬间下降一截。警卫或食客长时间追不到你时，警戒与仇恨会逐渐回落；食客打完一下之后也会消气一截。蓄力行为在进度环完成前跑开即可打断。",
		"普通警卫没有枪，随机携带警棍或拳套，并有一定概率带一把西暗区或东暗区钥匙；大门警卫固定电棍并有 300 点生命，身上带着大门钥匙。警卫路过会自动捡走地上的武器和钥匙。",
		"用钥匙对准上锁的暗门按 E 可以解锁（不消耗钥匙），急迫时撞门三次也能撞破暗门。厕所只连通餐区 A 与餐区 B，可从两边穿行绕路。",
		"狗警卫是警卫首领，300 点生命，平时以人形态驻守警卫后勤处，配 30 发手枪与电棍。未结账试图逃出大门、撞破大门或主动攻击他都会出动：人形态会举枪瞄准（短前摇）射击并近身挥击；警戒过高或生命低于 200 时切换狗形态，全图锁定你的位置，有视野时高速贴近并高频撕咬，没视野时放慢速度嗅探靠近。",
		"店长艾慕杰 500 点生命，驻守领导办公室。携带打包食物被前台放行、长时间不吃东西、破坏店门或偷窃都会拉高店长警戒：一阶段会慢步走到你附近警告并强行加两道菜；警戒达到 75 后进入二阶段「67 餐厅展开」，移速很慢但周期性瞬移到你头顶压击，命中造成眩晕并大幅拉高周围食客对你的仇恨，蓄力期间被打断可以取消。",
	])
	_add_section(col, "沙盒与随机", [
		"每局餐厅由若干房间模块拼接：大厅、包间、后厨、仓库、冷库、洗手间、员工通道、垃圾房。菜品、NPC、装备刷新点与突发事件（包场、消防检查、停电、打烊）从池子里随机抽取。",
		"每局使用固定种子，既能复现问题，也方便验证随机出来的局面一定有可行解法。",
	])
	_add_section(col, "装备与状态", [
		"场上的菜、餐具和道具都能拿在手里使用，有次数限制的用完就消失；手持武器时左键挥击，空手也能打。",
		"食客各有自己的生命、仇恨与随机初始道具：偷东西、抢吃的、在面前晃悠或大声喧哗都可能拉高仇恨，达到阈值会起身追打；打完一下后仇恨会下降一截，被反击、被扣押震慑或长时间追不到目标也会消气回座。",
		"后续版本会继续开放：随机地图拼接（房间分布与连通随机）、道具与刷新点随机分布、NPC 之间互相招惹与斗殴、联机模式与更长线的随机玩法。",
	])
	_add_section(col, "皮肤与存档", [
		"人物是低模人形，皮肤分四个栏位：头部、上装、下装、装饰。每个栏位独立选单品，可以直接混搭。",
		"衣服不单独建模，换装时直接换绘有领口、口袋、纽扣等细节的贴图；厨师帽、鸭舌帽、眼镜、口罩这类立体装饰才使用独立模型。",
		"搭配保存在本机，下次打开自动生效；换装界面右侧就是实时预览。",
	])
	_add_section(col, "版本与制作", [
		"v%s · 双首领与饱食溢出版（狗警卫人/狗双形态 300 血手枪与撕咬 / 店长艾慕杰 500 血加餐与 67 餐厅展开 / 首领血条 / 饱食溢出线性扣血）\n%s · %s" % [GameVersion.VERSION, GameVersion.AUTHOR, GameVersion.AUTHOR_URL],
	])


func _key(text: String) -> String:
	return "[bgcolor=#ffffffd0][color=#16212b] %s [/color][/bgcolor]" % text


func _add_section(col: VBoxContainer, heading: String, blocks: Array) -> void:
	var sec := VBoxContainer.new()
	sec.add_theme_constant_override("separation", 6)
	col.add_child(sec)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	sec.add_child(head)
	var bar := ColorRect.new()
	bar.color = UIStyle.BLUE
	bar.custom_minimum_size = Vector2(3, 16)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(bar)
	var h := Label.new()
	h.text = heading
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(h, 15, UIStyle.INK, 700, 1)
	head.add_child(h)

	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.scroll_active = false
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_font_override("normal_font", UIStyle.font(400))
	body.add_theme_font_override("bold_font", UIStyle.font(700))
	body.add_theme_font_size_override("normal_font_size", 13)
	body.add_theme_font_size_override("bold_font_size", 13)
	body.add_theme_color_override("default_color", Color("2a3a47"))
	body.add_theme_constant_override("line_separation", 6)
	body.text = "\n".join(PackedStringArray(blocks))
	sec.add_child(body)