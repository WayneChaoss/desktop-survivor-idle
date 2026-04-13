extends Node

signal language_changed(language_code: String)

const LANGUAGE_ZH := "zh"
const LANGUAGE_EN := "en"

const TEXTS := {
	LANGUAGE_ZH: {
		"strategy_templates": "策略模板",
		"roster_title": "角色管理",
		"template_push": "推进",
		"template_farm": "刷资源",
		"template_boss": "攻坚",
		"switch_language": "English",
		"resource_summary": "金币 %d",
		"click_summary": "划斩伤害 %d",
		"click_upgrade_cost": "强化划斩 %d 金币",
		"stage_summary": "关卡 %d   波次 %d / %d",
		"status_no_units": "点击敌人赚取第一笔金币，然后解锁你的第一名角色。",
		"status_wave": "推进中：已击败 %d / %d 个敌人",
		"status_farm": "本关 Boss 已解锁。可以继续刷金币，也可以手动挑战。",
		"status_farm_auto_ready": "Boss 已解锁。自动挑战待命 | 近3波 %.1fs | 预计 Boss %.1fs | 连败 %d",
		"status_farm_auto_wait": "Boss 已解锁。继续积累中 | 近3波 %.1fs | 预计 Boss %.1fs | 连败 %d",
		"status_boss": "Boss 挑战进行中，剩余时间：%.1f 秒",
		"challenge_boss": "挑战 Boss（关卡 %d）",
		"auto_boss_on": "自动 Boss：开",
		"auto_boss_off": "自动 Boss：关",
		"unit_level": "Lv.%d",
		"unit_stats": "伤害 %.0f   间隔 %.2fs",
		"unit_locked": "%s（未解锁）",
		"unlock_hint": "花费 %d 金币即可招募",
		"unlock_cost": "解锁 %d 金币",
		"upgrade_cost": "升级 %d 金币",
		"unit_wand_hunter": "魔杖猎人",
		"unit_bible_keeper": "圣典司祭",
		"unit_ember_mage": "余烬法师"
	},
	LANGUAGE_EN: {
		"strategy_templates": "Strategy Templates",
		"roster_title": "Roster",
		"template_push": "Push",
		"template_farm": "Farm",
		"template_boss": "Boss",
		"switch_language": "中文",
		"resource_summary": "Gold %d",
		"click_summary": "Slash Damage %d",
		"click_upgrade_cost": "Boost Slash %d Gold",
		"stage_summary": "Stage %d   Wave %d / %d",
		"status_no_units": "Click enemies to earn your first gold, then unlock your first fighter.",
		"status_wave": "Pushing forward: %d / %d enemies defeated",
		"status_farm": "Boss unlocked. Keep farming gold or challenge manually.",
		"status_farm_auto_ready": "Boss unlocked. Auto challenge armed | Last 3 waves %.1fs | Est boss %.1fs | Failures %d",
		"status_farm_auto_wait": "Boss unlocked. Building power | Last 3 waves %.1fs | Est boss %.1fs | Failures %d",
		"status_boss": "Boss challenge live. Time left: %.1fs",
		"challenge_boss": "Challenge Boss (Stage %d)",
		"auto_boss_on": "Auto Boss: On",
		"auto_boss_off": "Auto Boss: Off",
		"unit_level": "Lv.%d",
		"unit_stats": "Damage %.0f   Interval %.2fs",
		"unit_locked": "%s (Locked)",
		"unlock_hint": "Recruit for %d gold",
		"unlock_cost": "Unlock %d Gold",
		"upgrade_cost": "Upgrade %d Gold",
		"unit_wand_hunter": "Wand Hunter",
		"unit_bible_keeper": "Bible Keeper",
		"unit_ember_mage": "Ember Mage"
	}
}

var current_language := LANGUAGE_ZH


func set_language(language_code: String) -> void:
	if not TEXTS.has(language_code):
		return
	if current_language == language_code:
		return
	current_language = language_code
	language_changed.emit(current_language)


func toggle_language() -> void:
	if current_language == LANGUAGE_ZH:
		set_language(LANGUAGE_EN)
	else:
		set_language(LANGUAGE_ZH)


func tr_text(key: String) -> String:
	var localized: Dictionary = TEXTS.get(current_language, TEXTS[LANGUAGE_ZH])
	if localized.has(key):
		return String(localized[key])
	return key


func format_text(key: String, values: Array = []) -> String:
	return tr_text(key) % values


func template_name(template_id: String) -> String:
	match template_id:
		"push":
			return tr_text("template_push")
		"farm":
			return tr_text("template_farm")
		"boss":
			return tr_text("template_boss")
		_:
			return template_id


func unit_title(unit_id: String) -> String:
	return tr_text("unit_%s" % unit_id)
