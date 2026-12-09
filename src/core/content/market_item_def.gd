class_name MarketItemDef
extends RefCounted
## A Black Market item, parsed from data/black_market.json (brief 4.10).

const KIND_THEME: String = "theme"
const KIND_UPGRADE: String = "upgrade"
const KIND_CONSUMABLE: String = "consumable"
const KINDS: Array[String] = [KIND_THEME, KIND_UPGRADE, KIND_CONSUMABLE]

var id: String = ""
var kind: String = KIND_UPGRADE
var name_key: String = ""
var desc_key: String = ""
var cost_credits: int = 0
## Theme id unlocked by a theme item.
var theme: String = ""
## Conditions that must hold before the item can be bought.
var requires: Array[Dictionary] = []
## Permanent effects of an upgrade item (kept across prestiges).
var effects: Array[Dictionary] = []
## Consumables: seconds of idle production granted on purchase (Time Capsule).
var grant_production_s: float = 0.0
