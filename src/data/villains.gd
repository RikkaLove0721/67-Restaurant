class_name Villains
extends RefCounted

## 反派设定数据. 纯文本与标识, 不依赖渲染, 供反派档案页与后续玩法逻辑共用.

const MANAGER_ID := "aimujie"
const MANAGER_NAME := "艾慕杰"
const MANAGER_ROLE := "店长"
const MANAGER_TAG := "浅红密闭蛛网皮衣 · 独立胖体独模"
const MANAGER_DESC := "全身被浅红色蛛网皮衣封死，连头和手都不露一寸皮肤，只戴一副黑墨镜，胸前别着金色名牌。"

const GUARD_ID := "guard_dog"
const GUARD_NAME := "狗警卫"
const GUARD_ROLE := "助手"
const GUARD_FORM_HUMAN := "human"
const GUARD_FORM_DOG := "dog"
const GUARD_HUMAN_TAG := "人形态 · 与玩家同一通模放大 1.22 倍"
const GUARD_HUMAN_DESC := "和玩家共用同一套低模人形，只是更高更壮；藏青保安制服、黄肩章、金盾徽和狗耳大檐帽。"
const GUARD_DOG_TAG := "狗形态 · 四足德牧"
const GUARD_DOG_DESC := "四足德牧形态，制服、肩章、金徽、装备腰带和狗耳帽整套保留，只改变外形。"


static func guard_tag(form: String) -> String:
	return GUARD_DOG_TAG if form == GUARD_FORM_DOG else GUARD_HUMAN_TAG


static func guard_desc(form: String) -> String:
	return GUARD_DOG_DESC if form == GUARD_FORM_DOG else GUARD_HUMAN_DESC


static func guard_toggle_text(form: String) -> String:
	return "切换为人形态" if form == GUARD_FORM_DOG else "切换为狗形态"


static func next_guard_form(form: String) -> String:
	return GUARD_FORM_HUMAN if form == GUARD_FORM_DOG else GUARD_FORM_DOG