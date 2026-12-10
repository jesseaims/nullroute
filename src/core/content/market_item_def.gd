class_name MarketItemDef
extends RefCounted
## A Black Market item, parsed from data/black_market.json (brief 4.10).

const KIND_THEME: String = "theme"
const KIND_UPGRADE: String = "upgrade"
const KIND_CONSUMABLE: String = "consumable"
const KIND_ICON: String = "icon"
const KINDS: Array[String] = [KIND_THEME, KIND_UPGRADE, KIND_CONSUMABLE, KIND_ICON]
## Icon drawings: the ">_" glyph alone, or inside a ring.
const ICON_STYLE_GLYPH: String = "glyph"
const ICON_STYLE_RING: String = "ring"
const ICON_STYLES: Array[String] = [ICON_STYLE_GLYPH, ICON_STYLE_RING]
## Colors every icon item defines.
const ICON_COLORS: Array[String] = ["background", "panel", "accent"]

var id: String = ""
var kind: String = KIND_UPGRADE
var name_key: String = ""
var desc_key: String = ""
var cost_credits: int = 0
## Theme id unlocked by a theme item.
var theme: String = ""
## Seasonal items (Phase 8.5): the season (SeasonDef.id) whose shop sells them, "" otherwise.
## They are bought with that season's tokens (`cost_tokens`) while it runs, never with Credits.
var season: String = ""
var cost_tokens: int = 0
## Conditions that must hold before the item can be bought.
var requires: Array[Dictionary] = []
## Permanent effects of an upgrade item (kept across prestiges).
var effects: Array[Dictionary] = []
## Consumables: seconds of idle production granted on purchase (Time Capsule).
var grant_production_s: float = 0.0
## Icon items: the iOS alternate icon name (also the file name, see tools/gen_icons.gd).
var icon: String = ""
## Icon items: ICON_COLORS by name.
var icon_colors: Dictionary[String, Color] = {}
## Icon items: one of ICON_STYLES.
var icon_style: String = ICON_STYLE_GLYPH
