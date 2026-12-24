"""Writes the list of pictures for generate.py: five cities, their people and the traveller.

Usage: jobs.py jobs.json [city ...]
The style was chosen by the owner: Renaissance panel painting, modern clothes with traditional
motifs, traditional dress for celebrations. Everything here is made up; nobody is depicted.
"""

import json
import pathlib
import sys

PAINT = (
    "Italian High Renaissance panel painting, circa 1505, of {}. Tempera and oil on wood panel, soft sfumato "
    "modelling, precise contour, fine visible brushwork, rich ultramarine, vermilion and gold accents, even soft light"
)
ALONE = ", complete and uncropped, centred, nothing else around it, plain light cream background, no text, no letters, no frame."
HOUSE = PAINT + ALONE.replace("no text", "seen exactly from the front in straight elevation, no people, no text")
PERSON = PAINT + (
    ", graceful pose, idealised features with a warm friendly smile, delicate folds. Full body from head to shoes" + ALONE.replace("it,", "the person,")
)
ROOM = PAINT + (
    ", rigorous one-point linear perspective, wide empty floor in the middle foreground, no people, no text, no letters, no frame."
)
PORTRAIT = PAINT + (
    ", idealised calm features, clear gentle expression, delicate folds. Half-length portrait from the head to the hips, "
    "facing the viewer, whole head visible with space above it, plain light cream background, no text, no letters, no frame, no halo."
)
SAME = "The same person in the same painting style, same face, same clothes, same framing, same plain light cream background, "

CITIES = {
    "french": {
        "a": "a small French corner café, two floors, rose plaster, green wooden shutters, a red awning and small round tables with rattan chairs in front",
        "b": "a small French bakery, two floors, ochre plaster, wooden shutters, a striped awning and a shop window full of breads and baguettes",
        "c": "a row of three dark green wooden riverside bookseller boxes standing on a low stone wall, lids open, full of old books and prints",
        "d": "a tall narrow Renaissance town house of old Lyon with a round pink stair tower, arched ground floor and mullioned windows",
        "exam": "a small stately French civic hall in pale stone, five steps, four columns, a triangular pediment, a mansard roof of blue slate and a little bell tower",
        "shop": "a tiny narrow French gift shop, blue wooden shop front, one large window with silk scarves and puppets",
        "sight-1": "the Basilica of Notre-Dame de Fourvière in Lyon, white stone, a porch with four columns, two tall octagonal crenellated towers at the sides",
        "sight-2": "the west front of Lyon Cathedral Saint-Jean, Gothic pale stone, three pointed portals, a round rose window, two low square towers",
        "row": "a long row of eight narrow old houses of Lyon, rose, ochre and orange plaster, red tile roofs of different heights, many shuttered windows",
        "back": "a wide landscape of Lyon at dawn: a green hill with a white basilica, the river Saône with a stone bridge, red roofs, pale blue mountains far away, a large soft pink and gold morning sky",
        "tree": "one round leafy plane tree with a pale trunk",
        "lamp": "one old cast iron French street lamp with a glass lantern",
        "mailbox": "one small yellow French letter box on a post, rounded top, slot in the front",
        "ride": "one small wooden river boat with a crimson canopy with gold fringe on four posts, seen exactly from the side",
        "animal": "one ginger cat sitting, looking at the viewer",
        "people": [
            "an elderly French baker with a grey moustache, white apron over a blue striped shirt, flat cap, holding a baguette",
            "a young French woman florist with short black hair, green apron over a cream dress, holding a bunch of tulips",
            "a middle-aged French man with olive skin, burgundy corduroy jacket and blue scarf, reading a small book",
        ],
        "rooms": [
            "the interior of a cosy café in Lyon at dawn, a wooden counter with a copper coffee machine on the left, a tall window with a view of rose houses on the right, a small empty round table in front, checkered stone floor",
            "the interior of a French bakery at dawn, wooden shelves full of baguettes and round breads, an empty wooden counter in front, warm light from the oven, tiled floor",
            "a stone riverside walk along the Saône in Lyon in the morning, open green bookseller boxes on the wall at the left, plane trees, coloured houses across the river",
            "a small language classroom in a Renaissance house in Lyon, wooden beams, stone arches, one empty wooden desk, a large dark slate board without writing on the wall, morning sun through leaded windows",
        ],
        "things": {
            "pain": "one crusty baguette lying on a linen cloth", "cafe": "one small white cup of black coffee on a saucer",
            "livre": "one old closed book with a red leather cover", "cle": "one large old iron key",
            "traboule": "one arched wooden door standing half open in a pink stone wall, with a dark vaulted passage behind it",
            "scarf": "one folded silk scarf with red and gold patterns", "praline": "one small tart with bright pink pralines",
            "tile": "one freshly baked buttery croissant, light brown flaky pastry, food",
            "the": "one white porcelain cup of clear amber tea on a saucer, a slice of lemon beside it",
            "croissant": "one golden flaky butter croissant on a small white plate",
            "jus": "one tall clear glass full of fresh orange juice, half an orange beside it",
            "eau": "one plain straight drinking glass filled with clear still water, completely transparent and colourless, a little light sparkling in it",
            "tarte": "one slice of a rose pink praline tart on a small white plate, a speciality of Lyon",
            "baguette": "one long golden baguette wrapped in a strip of brown paper",
            "guignol": "one traditional wooden glove puppet of Lyon with a round smiling face, a black flat hat, a pigtail and a brown jacket",
        },
        "persona": "Camille, a French woman in her late twenties with shoulder-length wavy chestnut hair and freckles",
        "wears": "a modern navy jacket with gold silk ribbon trim in Lyon silk patterns, a cream shirt, a rose silk scarf and navy trousers",
        "feast": "a historical nineteenth-century Lyon festive dress of deep rose silk with woven gold flowers, a fine lace collar and a lace cap",
    },
    "english": {
        "a": "a small New York corner diner, one floor, chrome and red panels, wide windows, a round clock above the door",
        "b": "a Brooklyn brownstone house, three floors, brown stone, a tall front stoop with iron railings, a pumpkin on the steps",
        "c": "an old green cast iron New York subway entrance kiosk with a glass roof, stairs going down and two round globe lamps",
        "d": "a red brick New York school building, three floors, tall windows, iron fire escape, blue double door",
        "exam": "a small stately American public library in pale stone, wide steps, six columns, a triangular pediment and two stone lions beside the steps",
        "shop": "a tiny narrow New York gift shop, dark green wooden shop front, one large window with small towers and caps",
        "sight-1": "the Brooklyn Bridge, one huge granite tower with two pointed arches in the middle, steel cables fanning down to both sides, the road deck below",
        "sight-2": "the Statue of Liberty, green copper, right arm raised with a golden torch, a tablet in the left arm, standing on its stone pedestal",
        "row": "a long row of eight Brooklyn row houses in brown and red brick with front stoops, cornices and wooden water towers on the roofs",
        "back": "a wide landscape of New York on an autumn morning: the East River, the old skyline with the pointed Empire State Building and the Chrysler Building, golden trees, a large clear blue sky with white clouds",
        "tree": "one maple tree with golden and orange autumn leaves",
        "lamp": "one old black New York street lamp with a curved arm",
        "mailbox": "one blue American street mailbox on four legs with a rounded top",
        "ride": "one yellow New York taxi cab, seen exactly from the side",
        "animal": "one grey squirrel sitting upright holding an acorn",
        "people": [
            "an African American man in his sixties with a white beard, camel coat, green scarf and flat cap, waving",
            "a young Puerto Rican woman with long dark hair, denim jacket with patchwork quilt pieces, holding a paper cup",
            "a tall man with a dark turban and full beard, blue apron over a white shirt, holding a paper bag of bread",
        ],
        "rooms": [
            "the interior of an old New York diner in the morning, a long empty counter with red stools on the right, a coffee pot, big windows with yellow trees outside, checkered floor",
            "the entrance hall of a Brooklyn brownstone, wooden staircase, an empty side table, stained glass above the open front door, autumn light",
            "a New York subway station platform, white tiled walls with a blue mosaic border, iron columns, an empty wooden bench, warm lamps",
            "a bright language classroom in a brick school in New York, tall windows with autumn trees, one empty wooden desk, a globe, a green board without writing",
        ],
        "things": {
            "bread": "one round loaf of bread", "coffee": "one thick white diner mug of black coffee",
            "book": "one old closed book with a blue cloth cover", "key": "one small brass door key",
            "water-tower": "one wooden rooftop water tower of New York, round barrel, conical roof, steel legs",
            "bagel": "one bagel with sesame seeds", "globe": "one snow globe with a small bridge inside on a wooden base",
            "cap": "one navy blue baseball cap", "tile": "one freshly baked plain bagel, light brown bread, food",
        },
        "persona": "Maya, an African American woman in her late twenties with natural curly dark hair",
        "wears": "a modern mustard wool jacket with patchwork quilt blocks in red, blue and cream on the shoulders and pockets, a white shirt and dark jeans",
        "feast": "an elegant long dark green velvet dress of the Harlem Renaissance with a gold beaded sash and a small feathered headband",
    },
    "german": {
        "a": "a small Berlin bakery café, two floors, pale yellow plaster, a wooden shop window with pretzels and rye bread, benches in front",
        "b": "a small old German railway station building of red brick with a big round clock, arched door and a glass canopy",
        "c": "a German weekly market stall with a red and white striped roof, crates of apples, cabbages, cheese and flowers",
        "d": "a German adult education centre in an old yellow brick building, three floors, tall arched windows, green double door, two bicycles in front",
        "exam": "a small stately Prussian neoclassical hall in pale sandstone, wide steps, six Doric columns, a triangular pediment and a green copper dome",
        "shop": "a tiny narrow German gift shop, dark red wooden shop front, one large window with toy bears and mugs",
        "sight-1": "the Brandenburg Gate in Berlin, pale sandstone, twelve Doric columns forming five passages, the bronze chariot with four horses on top",
        "sight-2": "the Berlin television tower, a very tall slender concrete shaft, a silver sphere with windows, a red and white striped antenna",
        "row": "a long row of eight old Berlin town houses in cream, yellow, pale green and grey stucco, tall windows, balconies with flowers, red roofs",
        "back": "a wide landscape of Berlin at midday: the green river Spree with a stone bridge, a cathedral with a green copper dome, linden trees, a slim television tower far away, a large bright sky with white clouds",
        "tree": "one broad linden tree with fresh green leaves",
        "lamp": "one old Berlin gas street lamp, dark green iron, with a glass lantern",
        "mailbox": "one yellow square German letter box on a post",
        "ride": "one yellow Berlin tram carriage, seen exactly from the side",
        "animal": "one brown dachshund standing, seen from the side",
        "people": [
            "an elderly German woman with white hair in a bun, blue-print apron over a grey dress, holding a basket of apples",
            "a young German man with a Turkish family background, short black hair and beard, red work jacket, pushing nothing, holding a round loaf",
            "a German woman in her forties with short blonde hair, green raincoat, holding a rolled umbrella",
        ],
        "rooms": [
            "the interior of a Berlin bakery café at midday, wooden shelves with rye bread and pretzels on the left, an empty small table by the window in front, linden trees outside, wooden floor",
            "the hall of an old German railway station, brick arches, a big round clock, a glass roof, an empty wooden bench, a red train far behind",
            "a German weekly market on a square, red and white striped stall roofs on both sides, crates of apples and flowers, a church tower behind, an empty wooden table in front",
            "a bright classroom in a German adult education centre, tall arched windows with green trees, one empty wooden desk, coat hooks, a green board without writing",
        ],
        "things": {
            "brot": "one round loaf of dark rye bread", "kaffee": "one blue and white porcelain cup of coffee on a saucer",
            "buch": "one old closed book with a green cloth cover", "schluessel": "one old brass key with a round bow",
            "ampelmann": "one small round green glass traffic light lens showing a walking little man with a hat",
            "pfand": "one empty clear bottle with a plain blue label", "bear": "one small brown toy bear standing upright",
            "mug": "one grey stoneware mug with blue painted flowers", "tile": "one freshly baked soft pretzel with salt grains, brown bread, food",
        },
        "persona": "Jonas, a German man in his late twenties with short light brown hair, a trimmed beard and thin round glasses",
        "wears": "a modern dark green wool jacket with horn buttons over an indigo blue-print shirt with small white flowers, and grey trousers",
        "feast": "a festive traditional costume of the Spreewald region near Berlin: black waistcoat with silver buttons, white shirt, indigo blue-print neckerchief",
    },
    "arabic": {
        "a": "a small shop of an old Lebanese souk, sandstone arch, wooden shutters, brass coffee pots, bowls of spices and hanging lamps",
        "b": "a traditional Lebanese guest house, two floors, honey sandstone, three tall pointed arches with a balcony, red tile roof, pink bougainvillea",
        "c": "a small seaside kiosk on the corniche of Beirut, white and turquoise wood, striped awning, a rack of ring-shaped sesame breads, two palm trees",
        "d": "an old Lebanese school of honey sandstone, two floors, arched windows with green shutters, a wide arched door",
        "exam": "a small stately Lebanese hall of honey sandstone, wide steps, five pointed arches on slender columns, a carved frieze and a red tile roof with a small clock turret",
        "shop": "a tiny narrow Lebanese gift shop under a stone arch, blue wooden shop front, a window with inlaid boxes and coffee cups",
        "sight-1": "the two huge pale limestone Raouché rocks of Beirut standing in the blue sea, the larger one with a natural arch",
        "sight-2": "the slender square clock tower of Nejmeh Square in Beirut, honey sandstone, four clock faces near the top",
        "row": "a long row of seven old Beirut houses of honey, pink and cream stone, triple pointed arches, balconies, red tile roofs",
        "back": "a wide landscape of Beirut at sunset: the calm sea, honey coloured houses on a hill, a mosque with a blue dome beside a church bell tower, violet mountains with a little snow, a large orange and rose evening sky",
        "tree": "one Lebanon cedar with flat wide dark green layers",
        "lamp": "one tall wrought iron street lamp with a pierced brass lantern",
        "mailbox": "one small red iron letter box on a stone post",
        "ride": "one small wooden Lebanese fishing boat painted blue and white, seen exactly from the side",
        "animal": "one white and grey street cat walking, seen from the side",
        "people": [
            "an elderly Lebanese man with a white moustache, brown waistcoat, wide dark trousers and a red felt cap, carrying a brass coffee pot",
            "a young Lebanese man with curly black hair, cream linen shirt and blue trousers, holding a ring-shaped sesame bread",
            "a middle-aged Lebanese woman with dark hair, long embroidered plum dress, holding a basket of oranges",
        ],
        "rooms": [
            "the interior of an old vaulted souk in Beirut at sunset, sandstone arches, spice bowls and brass lamps on the left, an empty wooden counter in front",
            "the reception room of a Lebanese house, low cushioned seats along the walls, triple pointed arch window with a view of the sea at sunset, an empty low round brass table in front, patterned tile floor",
            "the seaside promenade of Beirut at sunset, iron railing, palm trees, an empty stone bench, the calm sea with two tall rocks",
            "a small classroom in an old Lebanese stone school, vaulted ceiling, arched windows with evening light, one empty wooden desk, a green board without writing",
        ],
        "things": {
            "khubz": "one round flat Arabic bread folded on a cloth", "qahwa": "one small handleless Arabic coffee cup with a gold pattern, filled with coffee",
            "kitab": "one old closed book with a dark green leather cover and gold ornament without letters", "miftah": "one large old iron key with a ring",
            "cedar": "one small young cedar tree in a clay pot", "alphabet": "one weathered blank sandstone tablet with an empty smooth front, rounded top",
            "cup": "one small porcelain coffee cup with a red and gold pattern", "box": "one small wooden box with mother of pearl star inlay",
            "tile": "one small round copper tray",
        },
        "persona": "Layan, a Lebanese woman in her late twenties with warm brown eyes, her hair completely covered by a sand coloured headscarf",
        "wears": "a modern long teal coat with red cross-stitch embroidery in Levantine geometric patterns on the chest and cuffs, and wide trousers",
        "feast": "a festive traditional Lebanese long velvet robe in deep red with rich gold thread embroidery, and an ivory headscarf completely covering her hair",
    },
    "mandarin": {
        "a": "a small Beijing tea house, two floors, red wooden columns, green lattice windows, grey tiled roof with curved eaves, a red lantern at each side of the door",
        "b": "the entrance gate of a Beijing courtyard house, grey brick, red double door with brass knockers, carved wooden lintel, two round stone drums beside the door",
        "c": "a small white marble arched bridge with carved railings and a willow tree beside it",
        "d": "a Beijing school in traditional style, one floor, grey brick, red window lattice, grey tiled roof, a bicycle in front",
        "exam": "a small stately Chinese examination hall on a white marble terrace with steps, red columns, blue and green painted beams, a double-eaved golden tiled roof",
        "shop": "a tiny narrow Beijing gift shop, carved red wooden shop front, one window with fans and lanterns",
        "sight-1": "the Hall of Prayer for Good Harvests in the Temple of Heaven, Beijing, round, three deep blue tiled conical roofs, a golden ball on top, three white marble terraces",
        "sight-2": "the Drum Tower of Beijing, a high red wall base with arched gates, above it a wooden hall with green and grey double-eaved roof",
        "row": "a long row of grey brick hutong houses, grey tiled roofs, red doors, lattice windows, a persimmon tree with orange fruit behind the wall",
        "back": "a wide landscape of Beijing in the blue hour: a lake with willows, curved temple roofs, a white pagoda on a green hill, blue mountains with the Great Wall, a large deep blue and violet evening sky with a thin moon",
        "tree": "one willow tree with long hanging green branches",
        "lamp": "one wooden post with three red paper lanterns",
        "mailbox": "one dark green Chinese pillar letter box with a round top",
        "ride": "one Beijing cycle rickshaw with a red canopy, seen exactly from the side, without a rider",
        "animal": "one small black and white magpie standing, seen from the side",
        "people": [
            "an elderly Chinese man with white hair, dark blue cotton jacket with cloth buttons, holding a small bamboo bird cage",
            "a young Chinese woman with two braids, cream cardigan and long red skirt, holding a stick of candied red hawthorn fruit",
            "a middle-aged Chinese man with glasses, grey padded coat, carrying a folded chess board under his arm",
        ],
        "rooms": [
            "the interior of a Beijing tea house in the evening, red columns, lattice windows, hanging lanterns, an empty dark wooden tea table in front, stone floor",
            "the courtyard of a traditional Beijing house in the evening, grey brick walls, red doors and lattice windows, a persimmon tree with orange fruit, an empty stone table in front",
            "a white marble bridge at Houhai lake in Beijing in the blue hour, willows, red lanterns reflected in the water, an empty stone balustrade in front",
            "a small classroom in an old Beijing building, painted wooden beams, lattice windows with blue evening light, one empty wooden desk, a blank scroll on the wall",
        ],
        "things": {
            "cha": "one white and blue porcelain tea cup with green tea", "pingguo": "one red apple",
            "shu": "one old Chinese thread-bound book with a dark blue cover, closed", "yaoshi": "one old Chinese brass key, long and flat",
            "tuerye": "the Beijing clay figure Tu'er Ye: a white rabbit head with long ears, human body in golden armour and red robe, sitting on a small tiger",
            "mendun": "one carved grey door stone in the shape of an upright round drum on a square base with a small lion on top",
            "fan": "one round silk fan with painted plum blossom", "lantern": "one small red paper lantern with a gold tassel",
            "tile": "one small steamed white bun",
        },
        "persona": "Lin Yue, a Chinese woman in her late twenties with a straight black bob haircut",
        "wears": "a modern crimson jacket with a stand collar, cloth knot buttons and gold cloud brocade, and black trousers",
        "feast": "a festive Hanfu in pale blue and crimson silk with wide sleeves, gold cloud embroidery and a jade hairpin",
    },
}

FACES = {
    "happy": "now laughing with joy, open smile, bright eyes",
    "listening": "now listening attentively, head slightly tilted, one hand raised behind the ear, calm closed mouth",
    "cheer": "now encouraging the viewer, kind smile, one fist raised a little in front of the chest",
}

BODIES = {"woman": "a young Indonesian woman with an oval face", "man": "a young Indonesian man with a square face"}
HAIR = {
    "woman": ["short black hair ending above the chin", "black hair tied in a neat bun at the back", "very curly short black hair", "a plain ivory hijab draped wide over the shoulders and the whole chest, hair, ears and neck fully covered"],
    "man": ["short neat black hair with a side parting", "very curly short black hair", "a shaved head with very short black stubble", "short black hair under a black velvet peci cap"],
}
CLOTHES = {
    "woman": {
        "travel": "a modern indigo travel jacket over a brown batik parang blouse, dark trousers and walking shoes",
        "shirt": "a modern cream shirt with an indigo batik kawung collar and cuffs, olive trousers and white shoes",
        "kebaya": "a modern rose lace kebaya with a brown batik skirt and simple sandals",
        "coat": "a long vermilion wool coat with gold buttons over a dark dress, and boots",
        "songket": "festive traditional Minangkabau dress in deep red and gold songket cloth with a gold sash, and gold slippers",
    },
    "man": {
        "travel": "a modern charcoal travel jacket over a brown batik parang shirt, dark trousers and walking shoes",
        "shirt": "a modern cream shirt with an indigo batik kawung collar and cuffs, olive trousers and white shoes",
        "beskap": "a modern navy beskap jacket with a brown batik cloth around the hips and dark sandals",
        "coat": "a long dark blue wool coat with gold buttons over a grey shirt, dark trousers and boots",
        "songket": "festive traditional Palembang dress in deep red and gold songket cloth around the hips over a red jacket and trousers",
    },
}


def city(name: str) -> list[dict]:
    c = CITIES[name]
    job = lambda file, w, h, prompt, **more: {"file": f"{name}-{file}.png", "w": w, "h": h, "prompt": prompt, **more}
    out = [job(k, 640, 640, HOUSE.format(c[k])) for k in ("a", "b", "c", "d", "exam", "shop")]
    out += [job(k, 768, 768, HOUSE.format(c[k])) for k in ("sight-1", "sight-2")]
    out.append(job("row", 1152, 512, HOUSE.format(c["row"])))
    out.append(job("back", 1152, 640, PAINT.format(c["back"]) + ", no people, no text, no letters, no frame."))
    out += [job(k, 448, 448, PAINT.format(c[k]) + ALONE) for k in ("tree", "lamp", "mailbox", "ride", "animal")]
    out += [job(f"thing-{k}", 448, 448, PAINT.format(v) + ALONE) for k, v in c["things"].items()]
    out += [job(f"person-{i}", 384, 704, PERSON.format(p)) for i, p in enumerate(c["people"], 1)]
    out += [job(f"room-{k}", 896, 832, ROOM.format(r)) for k, r in zip("abcd", c["rooms"])]
    who = f"{c['persona']}, smiling warmly, wearing {c['wears']}, both arms relaxed"
    first = f"{name}-friendly.png"
    out.append(job("friendly", 768, 896, PORTRAIT.format(who)))
    out += [job(face, 768, 896, SAME + how + ".", ref=[first]) for face, how in FACES.items()]
    out.append(job("feast", 768, 896, SAME.replace("same clothes, ", "") + f"smiling warmly, now wearing {c['feast']}.", ref=[first]))
    out.append(job("walk", 384, 704, SAME.replace("same framing, ", "") + "now full body from head to shoes, standing upright, small in the picture, uncropped.", ref=[first]))
    return out


#: The people of the street in Lyon: who they are and what they wear.
CITIZENS = {
    "renaud": "a cheerful French baker, a woman of about fifty-five with a round kind face and grey-brown hair in a bun, wearing a white apron over a modern ochre yellow dress, a small wheat ear pattern on the collar",
    "paul": "a cheerful French bicycle mechanic, a man of about thirty-five with short dark curly hair and a short beard, wearing a modern moss green work shirt with rolled sleeves and brown trousers with braces",
    "antoine": "a calm French café owner, a man of about fifty with short greying hair and a neat moustache, wearing a white shirt, a dark red waistcoat with a fine silk pattern and a long dark apron",
    "lea": "a playful French student, a young woman of about twenty-two with a black bob haircut and light brown skin, wearing a modern teal pullover, a mustard yellow scarf and a satchel strap across the shoulder",
    "girard": "a dignified old French bookseller, a man of about seventy with white hair, a short white beard and thin round glasses, wearing a modern dark blue velvet jacket, a cream shirt and a burgundy silk scarf",
}
MOODS = {
    "happy": "now laughing with joy, eyes bright",
    "puzzled": "now puzzled, one eyebrow raised, head tilted a little, lips closed",
}


def citizens() -> list[dict]:
    out = []
    for name, who in CITIZENS.items():
        first = f"{name}-friendly.png"
        out.append({"file": first, "w": 640, "h": 768, "prompt": PORTRAIT.format(who + ", smiling gently, both arms relaxed")})
        moods = MOODS | ({"reserved": "now serious and distant, a firm closed mouth, looking down his nose"} if name == "girard" else {})
        out += [{"file": f"{name}-{mood}.png", "w": 640, "h": 768, "ref": [first], "prompt": SAME + how + "."} for mood, how in moods.items()]
    return out


def travellers() -> list[dict]:
    out = []
    still = "The same painting of the same person in exactly the same position, same pose, same size, same plain light cream background, "
    for body, who in BODIES.items():
        base = f"traveller-{body}.png"
        look = f"{who}, warm brown skin, {HAIR[body][0]}, a gentle curious smile, looking at the viewer, wearing {CLOTHES[body]['travel']}"
        plain = PERSON.replace("graceful pose", "standing upright and symmetrical, seen exactly from the front, arms hanging relaxed at the sides, hands empty")
        out.append({"file": base, "w": 512, "h": 896, "prompt": plain.format(look)})
        for n, hair in enumerate(HAIR[body]):  # traveller.py makes the other skin colours from this one
            out.append({"file": f"head-{body}-{n}.png", "w": 512, "h": 896, "ref": [base],
                        "prompt": still + f"same clothes, same warm brown skin, but now with {hair}."})
        for name, clothes in CLOTHES[body].items():
            if name != "travel":
                out.append({"file": f"clothes-{body}-{name}.png", "w": 512, "h": 896, "ref": [base],
                            "prompt": still + f"same head and hair, but now wearing {clothes}."})
    return out


def world() -> list[dict]:
    things = {
        "ship": "one small caravel sailing ship with white sails and a red cross-free pennant, seen from the side",
        "whale": "one friendly spouting sea monster of an old sea chart, green scales, curled tail",
        "wind": "one round cherub-like wind face with curly hair blowing air, as on an old map",
        "cloud-1": "one soft white cumulus cloud with a gold edge", "cloud-2": "one long flat white cloud with a rose edge",
        "coin": "one large old gold coin with a laurel wreath and a small star in the middle",
    }
    grounds = {
        "grass": "short green meadow grass with tiny white and yellow flowers", "stone": "pale warm grey paving stones, large irregular slabs",
        "sand": "warm honey coloured sandstone paving with fine sand", "road": "light cream cobblestones, small and even",
        "water": "calm blue green water with small gentle painted waves and fine gold highlights",
    }
    above = ", filling the whole picture edge to edge, seen straight from above like a flat pattern, even density, no objects, no people, no text, no frame."
    return [{"file": f"world-{k}.png", "w": 448, "h": 448, "prompt": PAINT.format(v) + ALONE} for k, v in things.items()] + [
        {"file": f"ground-{k}.png", "w": 640, "h": 640, "prompt": PAINT.format(v) + above} for k, v in grounds.items()]


def main() -> None:
    out, *names = sys.argv[1:]
    groups = {"french": city("french"), "citizens": citizens(), "traveller": travellers(), "world": world(), **{c: city(c) for c in CITIES if c != "french"}}
    jobs = [j for n in names or groups for j in groups[n]]
    pathlib.Path(out).write_text(json.dumps(jobs, indent=1, ensure_ascii=False))
    print(len(jobs), "pictures")


if __name__ == "__main__":
    main()
