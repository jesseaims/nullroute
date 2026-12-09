class_name GeneratorDef
extends RefCounted
## Immutable definition of a rig (generator), parsed from data/generators.json.

var id: String = ""
var tier: int = 0
var name_key: String = ""
var desc_key: String = ""
var base_cost: BigNum = BigNum.zero()
var base_prod: BigNum = BigNum.zero()
var growth: float = 1.0
var glyph: String = ""
var milestones: Array[int] = []
