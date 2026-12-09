class_name UpgradeDef
extends RefCounted
## Immutable definition of an upgrade, parsed from data/upgrades.json.

var id: String = ""
var category: String = ""
var name_key: String = ""
var desc_key: String = ""
var cost_currency: String = "hashes"
var cost: BigNum = BigNum.zero()
## Conditions (see Conditions) that must all hold before the upgrade can be bought.
var requires: Array[Dictionary] = []
## Effects (see Effects) granted while owned.
var effects: Array[Dictionary] = []
