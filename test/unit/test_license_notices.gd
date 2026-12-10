extends GutTest

const INFO: Array[Dictionary] = [
	{
		"name": "Sample Lib",
		"parts":
		[
			{"files": ["a.c"], "copyright": ["2020, Ada", "2021, Bob"], "license": "Zlib"},
			{"files": ["b.c"], "copyright": ["2020, Ada"], "license": "Expat"},
			{"files": ["c.c"], "copyright": ["2022, Cy"], "license": "Zlib"},
		],
	},
	{"name": "Tiny", "parts": [{"files": ["*"], "copyright": [], "license": "MIT-0"}]},
]


func test_component_blocks_merge_parts_without_duplicates() -> void:
	var blocks: Array[String] = LicenseNotices.component_blocks(INFO)
	assert_eq(blocks.size(), 2)
	assert_eq(
		blocks[0], "Sample Lib\n(c) 2020, Ada\n(c) 2021, Bob\n(c) 2022, Cy\nLicense: Zlib, Expat"
	)
	assert_eq(blocks[1], "Tiny\nLicense: MIT-0")


func test_component_blocks_cover_the_real_engine_data() -> void:
	var blocks: Array[String] = LicenseNotices.component_blocks(Engine.get_copyright_info())
	assert_gt(blocks.size(), 0)
	assert_true(blocks[0].begins_with("Godot Engine"), "the engine comes first")
	for block: String in blocks:
		assert_true(block.contains("\nLicense: "), "every component names a license")


func test_font_block_names_the_ofl() -> void:
	var block: String = LicenseNotices.font_block()
	assert_true(block.begins_with("JetBrains Mono"))
	assert_true(block.ends_with("License: OFL-1.1"))
	assert_true(
		Engine.get_license_info().has(LicenseNotices.FONT_LICENSE),
		"the engine ships the full OFL text the font block points to"
	)


func test_license_texts_sorted_and_trimmed() -> void:
	var texts: Array[Dictionary] = LicenseNotices.license_texts(
		{"zlib": " z text \n", "Apache-2.0": "a text", "BSD": "b text"}
	)
	var names: Array[String] = []
	for entry: Dictionary in texts:
		names.append(str(entry["name"]))
	assert_eq(names, ["Apache-2.0", "BSD", "zlib"] as Array[String])
	assert_eq(texts[2]["text"], "z text")


func test_reflow_joins_wrapped_lines_and_keeps_paragraphs() -> void:
	var text: String = (
		"Permission is\r\ngranted\nfreely.\n\n\nTHE SOFTWARE\nIS PROVIDED\n"
		+ "  - item one\n  - item two\n"
	)
	assert_eq(
		LicenseNotices.reflow(text),
		"Permission is granted freely.\n\nTHE SOFTWARE IS PROVIDED\n  - item one\n  - item two"
	)
