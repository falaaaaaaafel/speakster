"""Looks up every item word in an openly available dictionary.

usage: check_sources.py <content dir> <lexicon dir>
A hit shows that the word exists, not that the sentence is right. Words with no usable
dictionary are reported as uncovered, never as passed.
"""
import csv, json, pathlib, re, sqlite3, sys, tomllib, unicodedata

csv.field_size_limit(10**9)
content, lex = map(pathlib.Path, sys.argv[1:3])
HARAKAT = re.compile("[\u064b-\u0655\u0670]")
plain = lambda s: HARAKAT.sub("", s).replace("أ", "ا").replace("إ", "ا").replace("آ", "ا")

def english():
    return {l.split()[0].lower() for l in open(lex / "cmudict.txt", encoding="utf-8")}, "CMUdict"

def german():
    rows = csv.DictReader(open(lex / "de_nouns.csv", encoding="utf-8"))
    return {r["lemma"] for r in rows} | hunspell("dictionary-de"), "german-nouns + Hunspell de"

def french():
    words = set()
    for row in csv.reader(open(next((lex / "lxx").rglob("*.csv")), encoding="latin-1"), delimiter=";"):
        words.update(row[0:3:2])
    return words, "Lexique 3.83"

def fusha():
    db = sqlite3.connect(lex / "ar/data/arabicdictionary.sqlite")
    return {plain(w) for w in hunspell("dictionary-ar")} | {plain(w) for t in ("nouns", "verbs") for (w,) in db.execute(f"select unvocalized from {t}") if w}, \
        "Arramooz + Hunspell ar"

def levant():
    text = "".join(p.read_text(encoding="utf-8") for p in (lex / "mk/maknuune_dict/letter_sections").glob("*.tex"))
    return {plain(w) for w in re.findall("[\u0620-\u0655\u0670]+", text)}, "Maknuune (Palestinian)"

def mandarin():
    data = json.load(open(next((lex / "ce/j").rglob("cedict.json")), encoding="utf-8"))
    rows = data if isinstance(data, list) else list(data.values())
    readings = {}
    for r in rows:
        readings.setdefault(r["simplified"], set()).add(r["pinyin"].lower())
    return readings, "CC-CEDICT"

def marked(numbered):
    """CC-CEDICT 'ni3 hao3' -> 'nǐhǎo', following the standard placement of tone marks."""
    out = ""
    for syllable in numbered.lower().replace("u:", "ü").split():
        tone = syllable[-1] if syllable[-1].isdigit() else "5"
        syllable = syllable.rstrip("12345")
        spot = next((syllable.index(v) for v in ("a", "e", "ou") if v in syllable), None)
        if spot is None:
            spot = max((i for i, c in enumerate(syllable) if c in "iouü"), default=0)
        mark = {"1": "\u0304", "2": "\u0301", "3": "\u030c", "4": "\u0300"}.get(tone, "")
        out += syllable[:spot + 1] + mark + syllable[spot + 1:]
    return unicodedata.normalize("NFC", out)

def hunspell(name):
    lines = open(lex / "hun" / name / "package/index.dic", encoding="utf-8").read().splitlines()[1:]
    return {l.split("/")[0] for l in lines}

found, missing = [], []
for path in sorted(content.glob("*.toml")):
    unit = tomllib.load(open(path, "rb"))
    lang = unit["language"]
    main, source = {"english": english, "german": german, "french": french, "arabic": fusha, "mandarin": mandarin}[lang]()
    dialect, dialect_source = levant() if lang == "arabic" else (None, None)
    for item in unit["items"] + unit["place"]["objects"]:
        words, name = (dialect, dialect_source) if item.get("variety") == "Levant" else (main, source)
        for w in item["words"]:
            if lang == "arabic":
                ok = plain(w) in words
            elif lang == "english":
                ok = w.lower() in words
            else:
                ok = w in words
            (found if ok else missing).append((unit["id"], item["id"], w, name))
        if lang == "mandarin":
            reading = re.sub(r"[^\w]", "", unicodedata.normalize("NFC", item["reading"].lower()))
            for w in item["words"]:
                listed = {marked(p) for p in main.get(w, ())}
                if not any(p in reading for p in listed):
                    missing.append((unit["id"], item["id"], f"{w}: reading not among {sorted(listed)}", name))
seen = sorted({(u, w, n) for u, _, w, n in missing})
print(f"found {len(found)} word uses, not found {len(missing)}")
for u, w, n in seen:
    print(f"  {u}: {w} | {n}")
