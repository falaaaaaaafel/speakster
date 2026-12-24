class_name Cast
## Who is who: the people of the street, those who pass by, and the traveller in any colours.

## People to choose from. The first word of the name says which clothes of the shop fit.
const TRAVELLERS := {
	"woman1": "Berhijab", "woman2": "Rambut hitam lurus", "woman3": "Rambut cokelat panjang", "woman4": "Rambut hitam sebahu", "woman5": "Rambut bob",
	"man1": "Kemeja rapi", "man2": "Rambut hitam diikat", "man3": "Jaket abu-abu", "man4": "Berjanggut", "man5": "Jaket denim",
}

const SKIN := [Color("cd9e7e"), Color("bc8868"), Color("a57152"), Color("946244"), Color("7a5038"), Color("5e3c2a")]
const SKIN_NAMES := ["Kuning langsat", "Krem hangat", "Sawo matang", "Cokelat", "Cokelat tua", "Cokelat gelap"]
const HAIR := [Color("1d1714"), Color("3a2417"), Color("5a3a24"), Color("8a6844"), Color("8a8580")]
const HAIR_NAMES := ["Hitam", "Cokelat tua", "Cokelat", "Pirang madu", "Perak"]
const HIJAB := [Color("d8caad"), Color("8c3a4e"), Color("2f5c7a"), Color("3d6b4a"), Color("2b2b33")]
const HIJAB_NAMES := ["Gading", "Merah muda tua", "Biru", "Hijau", "Hitam"]
const CLOTH := [Color("7d2433"), Color("23407a"), Color("1f6b5c"), Color("b9822c"), Color("6d4a8c"), Color("d8cdb4"), Color("34383f")]
const CLOTH_NAMES := ["Merah anggur", "Biru laut", "Hijau zamrud", "Kuning oker", "Ungu", "Gading", "Arang"]

const GOLD := Color("e0b04a")
const CREAM := Color("eadcb8")
const SOGAN := Color("4a2c18") # the brown of batik from Central Java

## Cloth for every outfit. `base` is its colour as long as the traveller has not chosen one.
const PLAIN := {name = "Baju pelancong"}
const SAILOR := {name = "Garis pelaut", base = Color("e8e0cc"), weave = "stripes", thread = Color("23355e")}
const WOOL := {name = "Wol kota", base = Color("5b5348"), weave = "wool", thread = Color("b9a78a")}
const SONGKET := {name = "Songket perayaan", base = Color("6a1626"), weave = "songket", thread = GOLD, bottom = Color("2c1018"), weave_bottom = "songket", thread_bottom = GOLD}
const CLOTHES := {
	man = {
		travel = PLAIN, shirt = SAILOR, coat = WOOL,
		beskap = {name = "Beskap modern", base = Color("23232b"), weave = "vines", thread = GOLD, bottom = SOGAN, weave_bottom = "kawung", thread_bottom = CREAM},
		songket = SONGKET,
	},
	woman = {
		travel = PLAIN, shirt = SAILOR, coat = WOOL,
		kebaya = {name = "Kebaya modern", base = Color("9c3b52"), weave = "lace", thread = Color("f3dcb0"), bottom = SOGAN, weave_bottom = "kawung", thread_bottom = CREAM},
		songket = SONGKET,
	},
}

## -1 is the person's own colour, as they were photographed.
const DEFAULT := {name = "", person = "woman4", body = "woman", hijab = false, skin = -1, hair = -1, clothes = "travel", colour = -1, neck = false}


## A look from an older version of the game gets somebody who resembles it.
static func complete(look: Dictionary) -> void:
	if not TRAVELLERS.has(look.get("person", "")):
		look.person = "man1" if look.get("body", "") == "man" else ("woman1" if look.get("hijab", false) else DEFAULT.person)
	look.body = "man" if (look.person as String).begins_with("man") else "woman"
	look.hijab = look.person == "woman1"
	if not CLOTHES[look.body].has(look.get("clothes", "")):
		look.clothes = "travel"


static func traveller(look: Dictionary) -> Person:
	complete(look)
	var outfit: Dictionary = CLOTHES[look.body][look.clothes]
	var dyes := {}
	if look.skin >= 0:
		dyes.skin = SKIN[look.skin]
	if look.hair >= 0:
		dyes["veil" if look.hijab else "hair"] = (HIJAB if look.hijab else HAIR)[look.hair]
	if look.colour >= 0:
		dyes.top = CLOTH[look.colour]
	elif outfit.has("base"):
		dyes.top = outfit.base
	for k in ["weave", "thread", "bottom", "weave_bottom", "thread_bottom"]:
		if outfit.has(k):
			dyes[k] = outfit[k]
	# A pattern needs a ground that it stands out from.
	if dyes.has("weave") and dyes.has("top") and absf(dyes.top.get_luminance() - dyes.thread.get_luminance()) < 0.16:
		dyes.thread = dyes.thread.lerp(Color("241a14") if dyes.top.get_luminance() > 0.4 else Color("f6ead0"), 0.75)
	var p := Person.new(look.person, dyes)
	p.keep_colour()
	if look.get("neck", false):
		p.neck_scarf(Color("b8283c"))
	return p


static func companion() -> Person:
	var p := Person.new("camille")
	p.keep_colour()
	return p


## The people who talk. Their clothes keep the colours that they had on their portraits.
static func citizen(id: String) -> Person:
	match id:
		"renaud":
			return Person.new(id, {top = Color("c39a4a")})
		"paul":
			return Person.new(id, {top = Color("5f7a3c")})
		"antoine":
			return Person.new(id, {top = Color("6e2a2c")})
		"lea":
			var p := Person.new(id, {top = Color("1f7a78")})
			p.neck_scarf(Color("d9a02c"))
			return p
		"girard":
			return Person.new(id)
	return companion()


## Somebody who only passes by. The same number always gives the same person.
static func passer(n: int) -> Person:
	return Person.new("passer%d" % (n % 8 + 1))
