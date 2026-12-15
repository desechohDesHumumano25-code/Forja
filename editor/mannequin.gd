## Chispa. Original pixel patterns, joint anchors and sample poses.
extends RefCounted
const COLORS = {
	"k": "09090b",
	"n": "192835",
	"s": "34485b",
	"b": "597687",
	"m": "8bb1ba",
	"l": "cde7dc",
	"w": "fff9cf",
	"a": "8c3927",
	"o": "eb652e",
	"y": "ffb83c",
	"t": "137378",
	"u": "29bbb0",
	"v": "8cf0cf"
}
const HEAD = [
	"......kkkkkkkk......",
	"....kkbmmlllllkk....",
	"...kbmmlwwwwlmmmk...",
	"..kbmmlwwllmlmmmbk..",
	".ksbmllllmmmmmmmbsk.",
	".ksbmmmmmbbbmmbbbsk.",
	".ksbbbbbbsssssssbsk.",
	"kbbbbmmllllllmmmmmbk",
	"ksbbmkkkknnnnnkkkkbk",
	".ksbnkkkkywknnkywkk.",
	".ksbnkkkkyyknnkyykk.",
	".kbsbkkknnnnnnnnnsk.",
	".kkssbmmllllllmmmbk.",
	"..kssbmmnbnbnbnbbsk.",
	"...ksbbmbnbnbnbbsk..",
	"....kkssbbbbbbbkk...",
	"......kkkkkkkk......"
]
const BODY = [
	"...kkkkkkkkkkk...",
	"..kssbbbbbbbsbk..",
	".kssbbmllllmmbsk.",
	"kssbmmllllllmmbsk",
	"ksbbmmmllllmmmbsk",
	"ksbbmmmsyysmmmbsk",
	".ksbbmsywoysmmbk.",
	".kssbbmsyosmbbsk.",
	"..kssbbmsmbbbsk..",
	"..kssssbbbbbssk..",
	"..knnnsssssssnk..",
	".kkaaaakyyyykakk.",
	".kaooaakywwykaak.",
	".kknnnnkkkkknnkk.",
	".kttuuuuuutttttk.",
	"ktuuuuuvuuttttttk",
	"ktuuuttttuttntttk",
	"knntttnnknttnnnnk",
	".kkkkkkk.kkkkkkk."
]
const ARM = [
	"..kkkkk..",
	".kblmmbk.",
	"kbmlllmbk",
	"ksbmmmmbk",
	"knsbbbbsk",
	".knssssk.",
	".knnnnsk.",
	".kssbbsk.",
	"..knnnk..",
	"...kkk..."
]
const HAND = [
	".kkkkkk.",
	"kbbmmmbk",
	"ksbmmmbk",
	"ksbbbbsk",
	".ksssskk",
	".kaaook.",
	".kannoak",
	"knooaoak",
	"knaaaakk",
	".kkkkk.."
]
const THIGH = [
	"..kkkk..",
	".kssbbk.",
	"kssbbbbk",
	"kssbbbsk",
	"knsbbssk",
	"knsbbssk",
	"knssbssk",
	".knsssk.",
	".knnnsk.",
	"..kkkk.."
]
const SHIN = [
	".kkkkkk.",
	"kbbmmmbk",
	"ksbllmbk",
	"knsbbbsk",
	".ksmbsk.",
	".ksmbsk.",
	".ksbbsk.",
	".knsssk.",
	".knnnsk.",
	"..kkkk.."
]
const FOOT = ["..kkkkk....", ".ksbbbskk..", ".ksbmmmbbk.", "ksbbbbbbbsk", "knnnnnnnnnk", "kkkkkkkkkkk"]
const PLUME = [
	".kkkkkkkk....",
	"koyooyyyykk..",
	".kaakkoyyyyk.",
	"..kk..kaooyyk",
	".......kaooyk",
	"........kaook",
	"........kaook",
	".........kak.",
	".........kkk."
]
const SCARF = [
	".kkkkkkk....kkkkkkk",
	"kttuuuuukkkkuuuuuvk",
	".ktuuuuuuuuuuuvvvuk",
	"..kttttttuuuuuuuutk",
	".ktttnkkkttttttttk.",
	"kntkk....kkkkkkkk..",
	".kk................"
]


static func pattern(lines, far = false):
	var width = 0
	for line in lines:
		width = maxi(width, line.length())
	var im = Image.create(width, lines.size(), false, Image.FORMAT_RGBA8)
	for y in lines.size():
		for x in lines[y].length():
			var key = lines[y][x]
			if key == ".":
				continue
			if far:
				key = {"m": "b", "b": "s", "l": "m", "s": "n", "o": "a"}.get(key, key)
			im.set_pixel(x, y, Color(COLORS[key]))
	return "data:image/png;base64," + Marshalls.raw_to_base64(im.save_png_to_buffer())


static func make():
	var names = [
		"Cabeza",
		"Torso",
		"Brazo cercano",
		"Antebrazo cercano",
		"Brazo lejano",
		"Antebrazo lejano",
		"Muslo cercano",
		"Pierna cercana",
		"Pie cercano",
		"Muslo lejano",
		"Pierna lejana",
		"Pie lejano",
		"Penacho",
		"Bufanda"
	]
	# Parent, joint X/Y relative to the parent, local image pivot X/Y.
	var rig = [
		[1, 0, -12, 10, 15],
		[-1, 40, 54, 8, 14],
		[1, -7, -10, 4, 4],
		[2, 0, 6, 4, 2],
		[1, 7, -10, 4, 4],
		[4, 0, 6, 4, 2],
		[1, -4, 0, 4, 2],
		[6, 0, 8, 4, 2],
		[7, 0, 8, 4, 1],
		[1, 4, 0, 4, 2],
		[9, 0, 8, 4, 2],
		[10, 0, 8, 4, 1],
		[0, 0, -14, 10, 8],
		[1, 0, -12, 14, 2]
	]
	var parts = [HEAD, BODY, ARM, HAND, ARM, HAND, THIGH, SHIN, FOOT, THIGH, SHIN, FOOT, PLUME, SCARF]
	var order = [4, 5, 9, 10, 11, 6, 7, 8, 1, 13, 2, 3, 12, 0]
	var a = {
		"name": "Reposo",
		"fps": 10,
		"loop": true,
		"west": false,
		"W": 80,
		"H": 80,
		"clean": false,
		"version": 3,
		"png": [],
		"sizes": [],
		"palette": [],
		"frames": [],
		"keys": [],
		"curves": [],
		"names": names,
		"rig": rig,
		"order": order,
		"clips": []
	}
	for key in COLORS:
		var c = Color(COLORS[key])
		a.palette.append([c.r8, c.g8, c.b8])
	for i in parts.size():
		a.png.append(pattern(parts[i], i in [4, 5, 9, 10, 11]))
		a.sizes.append(1)
	for j in 8:
		var row = []
		var keys = []
		var curves = []
		for i in parts.size():
			row.append([0, 0, 0, order.find(i), 0])
			keys.append(j == 0)
			curves.append("smooth")
		var lift = [0, 0.15625, 0.5, 0.84375, 1, 0.84375, 0.5, 0.15625][j]
		row[1][1] = -lift
		row[0][2] = 4 * lift
		row[12][2] = -9 * lift
		row[13][2] = 8 * lift
		row[2][2] = 16 + 5 * lift
		row[3][2] = -30
		row[4][2] = -18 - 6 * lift
		row[5][2] = -24
		for i in [6, 9]:
			row[i][1] = lift
		row[6][2] = 12
		row[7][2] = -8
		row[8][2] = -4
		row[9][2] = -12
		row[10][2] = 8
		row[11][2] = 4
		if j == 4:
			for i in [0, 1, 2, 4, 6, 9, 12, 13]:
				keys[i] = true
		a.frames.append(row)
		a.keys.append(keys)
		a.curves.append(curves)
	var clip = {}
	for field in ["name", "fps", "loop", "west", "frames", "keys", "curves"]:
		clip[field] = a[field]
	a.clips.append(clip.duplicate(true))
	var wave = clip.duplicate(true)
	wave.name = "Saludo"
	for j in 8:
		wave.frames[j][4][2] = [-18, -65, -118, -126, -110, -126, -118, -65][j]
		wave.frames[j][5][2] = [-24, -45, -50, -76, -34, -76, -50, -45][j]
		wave.keys[j][4] = true
		wave.keys[j][5] = true
	a.clips.append(wave)
	return a
