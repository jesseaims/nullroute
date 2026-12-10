class_name LicenseNotices
extends RefCounted
## Builds the third-party notices shown in Settings > Open-source licenses from the engine's
## copyright and license data (injected: `Engine.get_copyright_info()` and
## `Engine.get_license_info()`), so the app ships every notice its licenses require.

## JetBrains Mono's copyright line (the OFL text itself comes from the engine's license list).
const FONT_COPYRIGHT: String = "Copyright 2020 The JetBrains Mono Project Authors"
const FONT_URL: String = "https://github.com/JetBrains/JetBrainsMono"
const FONT_LICENSE: String = "OFL-1.1"


## One text block per component: its name, its distinct copyright lines and its licenses.
## [param copyright_info] has the shape of `Engine.get_copyright_info()`.
static func component_blocks(copyright_info: Array[Dictionary]) -> Array[String]:
	var blocks: Array[String] = []
	for component: Dictionary in copyright_info:
		var copyrights: Array[String] = []
		var licenses: Array[String] = []
		for part: Dictionary in component.get("parts", []):
			for line: String in part.get("copyright", []):
				if not copyrights.has(line):
					copyrights.append(line)
			var license: String = str(part.get("license", ""))
			if not license.is_empty() and not licenses.has(license):
				licenses.append(license)
		var lines: Array[String] = [str(component.get("name", ""))]
		for line: String in copyrights:
			lines.append("(c) " + line)
		lines.append("License: " + ", ".join(licenses))
		blocks.append("\n".join(lines))
	return blocks


## The font's notice block, in the same format as [method component_blocks].
static func font_block() -> String:
	return "JetBrains Mono\n(c) %s\n%s\nLicense: %s" % [FONT_COPYRIGHT, FONT_URL, FONT_LICENSE]


## License names in display order (sorted, case-insensitive) with their full texts.
## [param license_info] has the shape of `Engine.get_license_info()`.
static func license_texts(license_info: Dictionary) -> Array[Dictionary]:
	var names: Array[String] = []
	for key: Variant in license_info:
		names.append(str(key))
	names.sort_custom(func(a: String, b: String) -> bool: return a.nocasecmp_to(b) < 0)
	var result: Array[Dictionary] = []
	for license_name: String in names:
		var text: String = reflow(str(license_info[license_name]))
		result.append({"name": license_name, "text": text})
	return result


## Joins hard-wrapped lines into paragraphs so the text wraps to the screen width. Blank lines
## and lines that start with whitespace (indented lists, headings) keep their line break.
static func reflow(text: String) -> String:
	var lines: Array[String] = []
	var previous_blank: bool = true
	for raw: String in text.strip_edges().replace("\r\n", "\n").split("\n"):
		var line: String = raw.strip_edges(false, true)
		if line.is_empty():
			if not previous_blank:
				lines.append("")
			previous_blank = true
			continue
		var indented: bool = line.length() > line.lstrip(" \t").length()
		if previous_blank or indented:
			lines.append(line)
		else:
			lines[lines.size() - 1] += " " + line.strip_edges()
		previous_blank = false
	return "\n".join(lines)
