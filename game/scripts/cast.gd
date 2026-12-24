class_name Cast
## Who is who: bodies and colours of the people of the street, and of the traveller.

const SKIN := [Color("f0c8a0"), Color("dca67c"), Color("c58a5e"), Color("a06a44"), Color("7a4c30"), Color("54321f")]
const SKIN_NAMES := ["Kuning langsat", "Krem hangat", "Sawo matang", "Cokelat", "Cokelat tua", "Cokelat gelap"]
const HAIR := [Color("1d1714"), Color("3a2417"), Color("6b3f22"), Color("a0703a"), Color("8a8580")]
const HAIR_NAMES := ["Hitam", "Cokelat tua", "Cokelat", "Pirang madu", "Perak"]
const CLOTH := [Color("7d2433"), Color("23407a"), Color("1f6b5c"), Color("b9822c"), Color("6d4a8c"), Color("d8cdb4"), Color("34383f")]
const CLOTH_NAMES := ["Merah anggur", "Biru laut", "Hijau zamrud", "Kuning oker", "Ungu", "Gading", "Arang"]

## Every outfit: its body, whether the main colour goes to these slots, and fixed other colours.
const CLOTHES := {
	man = {
		travel = {name = "Baju pelancong", body = "man-old", main = ["body-purple"], rest = {"legs-suit": Color("3b3f4a"), "feet-black": Color("4a3324")}},
		shirt = {name = "Kaus santai", body = "man-summer", main = ["body-lightbrown"], rest = {"legs-lightblue": Color("35507a"), "feet-red_dark": Color("8a4a2c")}},
		coat = {name = "Jas kota", body = "man-suit", main = ["body-suit", "legs-suit"], rest = {"body-tie": Color("c79a3c")}},
		beskap = {name = "Beskap modern", body = "man-suit", main = ["body-suit"], rest = {"legs-suit": Color("5a3a22"), "body-tie": Color("d9b050"), "body-white": Color("e9dcc0")}},
		songket = {name = "Songket perayaan", body = "man-suit", main = ["body-suit"], rest = {"legs-suit": Color("c08a28"), "body-tie": Color("f0c95a"), "body-white": Color("f0c95a")}},
	},
	woman = {
		travel = {name = "Baju pelancong", body = "woman-suit", main = ["body-black"], rest = {"legs-black": Color("3b3f4a"), "feet-black": Color("4a3324")}},
		shirt = {name = "Kaus santai", body = "woman-shirt", main = ["body-white"], rest = {"legs-orange": Color("35507a"), "feet-grey": Color("8a4a2c")}},
		coat = {name = "Jas kota", body = "woman-suit", main = ["body-black", "legs-black"], rest = {"body-white": Color("f0e6d0")}},
		kebaya = {name = "Kebaya modern", body = "woman-suit", main = ["body-black"], rest = {"legs-black": Color("6b4526"), "body-white": Color("f2d9a0")}},
		songket = {name = "Songket perayaan", body = "woman-suit", main = ["body-black"], rest = {"legs-black": Color("c08a28"), "body-white": Color("f0c95a")}},
	},
}

const DEFAULT := {name = "", body = "woman", skin = 2, hair = 0, hijab = false, clothes = "travel", colour = 1, neck = false}


static func traveller(look: Dictionary) -> Person:
	var outfit: Dictionary = CLOTHES[look.body].get(look.clothes, CLOTHES[look.body].travel)
	var colours: Dictionary = outfit.rest.duplicate()
	for slot in outfit.main:
		colours[slot] = CLOTH[look.colour]
	colours.skin = SKIN[look.skin]
	colours.eye = Color("22160f")
	if look.hijab and look.body == "woman" and look.clothes == "shirt":
		colours.arms = CLOTH[look.colour].darkened(0.12)
	var covered: bool = look.hijab and look.body == "woman"
	var scarf: Color = HIJAB[look.hair] if covered else Color.TRANSPARENT
	colours.hair = scarf.darkened(0.25) if covered else HAIR[look.hair]
	colours.brow = HAIR[0] if covered else HAIR[look.hair].darkened(0.25)
	var p := Person.new(outfit.body, colours, scarf)
	p.keep_colour()
	if look.get("neck", false) and not covered:
		p.neck_scarf(Color("b8283c"))
	return p


const HIJAB := [Color("d8caad"), Color("8c3a4e"), Color("2f5c7a"), Color("3d6b4a"), Color("2b2b33")]
const HIJAB_NAMES := ["Gading", "Merah muda tua", "Biru", "Hijau", "Hitam"]


static func companion() -> Person:
	var p := Person.new("woman-suit", {"skin": Color("eebf9c"), "hair": Color("7a4526"), "brow": Color("5a3018"), "eye": Color("2a1a10"), "body-black": Color("1f2f5a"), "body-white": Color("f1e7d0"), "legs-black": Color("27304e"), "feet-black": Color("5a3422")})
	p.keep_colour()
	p.neck_scarf(Color("c2405a"))
	return p


## The people who talk. Clothes follow their painted portraits.
static func citizen(id: String) -> Person:
	var p: Person
	match id:
		"renaud":
			p = Person.new("woman-dress", {"skin": Color("ecb893"), "hair": Color("77695e"), "brow": Color("5d4f45"), "eye": Color("2a1a10"), "arms": Color("f2ead8"), "body-limegreen": Color("bd8620"), "body-gold": Color("f2ead8"), "legs-limegreen": Color("f2ead8"), "feet-red": Color("4a3222")})
			var bun := MeshInstance3D.new()
			bun.mesh = SphereMesh.new()
			bun.mesh.radius = 0.055
			bun.mesh.height = 0.10
			bun.mesh.radial_segments = 10
			bun.mesh.rings = 6
			bun.position = Vector3(0, 0.225, -0.05)
			bun.material_override = p.dye(Color("77695e"))
			p.wear("head", bun)
		"paul":
			p = Person.new("man-worker", {"skin": Color("e2ab84"), "hair": Color("2a1c14"), "brow": Color("2a1c14"), "eye": Color("22160f"), "body-worker_yellow": Color("6b4426"), "body-worker_vest": Color("5f7a3c"), "body-lightbrown": Color("7c9450"), "legs-brown2": Color("6d4e30"), "legs-brown": Color("5a3f26"), "feet-black": Color("2b2320"), "feet-grey": Color("4a4038")})
		"antoine":
			p = Person.new("man-suit", {"skin": Color("e4b08c"), "hair": Color("6e6964"), "brow": Color("5a544e"), "eye": Color("22160f"), "body-suit": Color("7a1f26"), "body-white": Color("f4eee0"), "body-tie": Color("c79a3c"), "legs-suit": Color("26242a"), "feet-black": Color("1f1a18")})
		"lea":
			p = Person.new("woman-shirt", {"skin": Color("c99470"), "hair": Color("17120f"), "brow": Color("17120f"), "eye": Color("1a100b"), "body-white": Color("1f7a78"), "legs-orange": Color("3a4460"), "feet-grey": Color("efe6d4")})
			p.neck_scarf(Color("d9a02c"))
		"girard":
			p = Person.new("man-suit", {"skin": Color("e9bd9c"), "hair": Color("e9e6df"), "brow": Color("d8d4cc"), "eye": Color("2a2420"), "body-suit": Color("1c2c56"), "body-white": Color("efe6d0"), "body-tie": Color("7d1f30"), "legs-suit": Color("2a2c38"), "feet-black": Color("2a1e18")})
			var beard := MeshInstance3D.new()
			beard.mesh = SphereMesh.new()
			beard.mesh.radius = 0.062
			beard.mesh.height = 0.13
			beard.mesh.radial_segments = 10
			beard.mesh.rings = 6
			beard.position = Vector3(0, 0.03, 0.065)
			beard.scale = Vector3(1, 1, 0.75)
			beard.material_override = p.dye(Color("ece9e2"))
			p.wear("head", beard)
		_:
			p = companion()
	return p


## Somebody who only passes by. The same number always gives the same person.
static func passer(n: int) -> Person:
	var r := RandomNumberGenerator.new()
	r.seed = 97 * n + 11
	var bodies := ["man-shirt", "woman-young", "man-summer", "woman-dress", "man-suit", "woman-shirt", "man-old", "woman-suit"]
	var kind: String = bodies[n % bodies.size()]
	var colours := {skin = SKIN[r.randi() % SKIN.size()], hair = HAIR[r.randi() % HAIR.size()], eye = Color("22160f")}
	colours.brow = (colours.hair as Color).darkened(0.2)
	for slot in ["body-purple", "body-white", "body-lightbrown", "body-limegreen", "body-suit", "body-black"]:
		colours[slot] = CLOTH[r.randi() % CLOTH.size()]
	colours["legs-limegreen"] = colours["body-limegreen"]
	for slot in ["legs-lightblue", "legs-orange", "legs-suit", "legs-black"]:
		colours[slot] = [Color("35507a"), Color("3b3f4a"), Color("6d4e30"), Color("8a7a5c")][r.randi() % 4]
	return Person.new(kind, colours)
