class_name AchievementDef
extends RefCounted
## Immutable definition of a badge, parsed from data/achievements.json.
## Name and description keys may contain {rig}, {count}, {hours} placeholders filled from the
## condition (several badges share one template).

var id: String = ""
var name_key: String = ""
var desc_key: String = ""
## Condition (see Conditions) that unlocks the badge.
var condition: Dictionary = {}
## Secret badges show as "???" until unlocked.
var secret: bool = false
## Permanent additive production bonus in percent (additive pool).
var bonus_pct: float = 0.0
