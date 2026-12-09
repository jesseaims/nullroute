class_name Glyphs
extends RefCounted
## Original ASCII glyphs for rigs (keyed by the "glyph" field in data/generators.json).
## Three lines of five characters each, drawn in the accent color.

const UNKNOWN: String = "     \n  ?  \n     "
const ART: Dictionary[String, String] = {
	"laptop": " ___ \n|>_ |\n'==='",
	"board": "+-+-+\n|o o|\n+-+-+",
	"rack": "[===]\n[===]\n[===]",
	"gpu": "[###]\n|@ @|\n'---'",
	"chip": "|||||\n[###]\n|||||",
	"pod": "/===\\\n|###|\n\\===/",
	"qubit": " .-. \n(|0>)\n '-' ",
	"brain": " ,-, \n(o o)\n `~` ",
	"satellite": "=[o]=\n  |  \n /_\\ ",
	"core": "<[*]>\n[***]\n<[*]>",
}


## Glyph for `glyph_id`, or a placeholder.
static func for_id(glyph_id: String) -> String:
	return ART.get(glyph_id, UNKNOWN)
