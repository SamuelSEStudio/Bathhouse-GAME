class_name QuestRewardDefinition
extends Resource

enum RewardType {
	MONEY,
	ITEM,
	RELATIONSHIP,
	UNLOCK_SHOP_STOCK,
	UNLOCK_SERVICE,
	UNLOCK_LOCATION,
	SET_FLAG,
	START_QUEST,
	CUSTOM,
}

@export var reward_id: StringName = &""
@export var reward_type: RewardType = RewardType.CUSTOM
@export var target_id: StringName = &""
@export var amount: int = 1
@export var display_text: String = ""
@export var hidden: bool = false
