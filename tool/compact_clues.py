#!/usr/bin/env python3
"""Build compact crossword word banks from the approved clue datasets.

Keeps only the fields the generator needs. Drops function words, length
outside 3-8, and clues that QUALITY.md marks as vague or incomplete.
Icelandic output stays a separate CC BY-SA 4.0 data file.
"""

from __future__ import annotations

import argparse
import gzip
import json
import re
from pathlib import Path

IS_FUNCTION = {
    "OG", "EÐA", "AÐ", "Í", "Á", "UM", "TIL", "FRÁ", "MEÐ", "VIÐ", "FYRIR",
    "EFTIR", "HJÁ", "ÁN", "ÚR", "AF", "SEM", "ER", "VAR", "ERU", "VERA",
    "EKKI", "EN", "EF", "ÞÓ", "SVO", "BARA", "LÍKA", "MJÖG", "HÉR", "ÞAR",
    "HVAR", "HVER", "HVAÐ", "ÞETTA", "ÞESSI", "HANN", "HÚN", "ÞAÐ", "ÞEIR",
    "ÞÆR", "ÉG", "ÞÚ", "VIÐ", "ÞIÐ", "MINN", "ÞINN", "SINN", "NEI", "JÁ",
    "NÚ", "ÞÁ", "ÞVÍ", "ÞEGAR", "MEÐAN", "ÁÐUR", "SAMT", "ALLT", "ALLA",
    "ALLIR", "ENGINN", "NOKKUÐ", "HINN", "HITT", "OKKAR", "YKKAR", "ÞEIRRA",
    "HVERNIG", "HVENÆR", "HVERS", "VEGNA", "ÞÓTT", "EINS", "ÞANGAÐ",
    "HINGAÐ", "ÞAÐAN", "HÉÐAN", "SVONA", "ÞANNIG", "EKKERT", "EITTHVAÐ",
    "NOKKUR", "ALLUR", "HVOR", "HVORT", "ANNAÐ", "ANNAR", "ANNARS", "ELLA",
    "LÍTT", "SENN", "LOKS", "ÆTÍÐ", "ÁÐAN", "ÚTI", "UPPI", "NIÐRI", "INNI",
    "ÚT", "INN", "FRAM", "AFTUR", "HEIM", "BURTU", "BROTT", "ÁFRAM",
    "ÁSAMT", "AUK", "GEGN", "MILLI", "MEÐAL", "UNDIR", "YFIR", "INNAN",
    "UTAN", "OFAN", "NEÐAN", "FRAMAN", "AFTAN", "HVE", "HVÍ", "SKO",
    "JÆJA", "ANSI", "NÓGU", "ÍVIÐ", "ÓKEI",
}

EN_FUNCTION = {
    "THE", "AND", "FOR", "BUT", "NOT", "ALL", "ANY", "ARE", "WAS", "WERE",
    "BEEN", "BEING", "HAVE", "HAS", "HAD", "DOES", "DID", "CAN", "MAY",
    "WHO", "WHY", "HOW", "THIS", "THAT", "WITH", "FROM", "INTO", "ONTO",
    "UPON", "OVER", "UNDER", "THAN", "THEN", "THEM", "THEY", "THEIR",
    "THERE", "THESE", "THOSE", "WHAT", "WHEN", "WHERE", "WHICH", "WHILE",
    "WILL", "WOULD", "COULD", "SHOULD", "SHALL", "MUST", "MIGHT", "YOUR",
    "YOURS", "OUR", "OURS", "ITS", "HIS", "HER", "SHE", "HIM", "YOU",
    "YES", "YET", "TOO", "ALSO", "JUST", "ONLY", "EVEN", "EVER", "ELSE",
    "EACH", "BOTH", "FEW", "MORE", "MOST", "SOME", "SUCH", "VERY", "ONCE",
    "HERE", "AWAY", "OFF", "OUT", "OWN", "NOR", "PER", "VIA", "AMONG",
    "AFTER", "BEFORE", "ABOUT", "ABOVE", "BELOW", "AGAIN", "AGAINST",
    "BETWEEN", "THROUGH", "DURING", "WITHOUT", "WITHIN", "BECAUSE",
    "ALTHOUGH", "THOUGH", "WHETHER", "UNTIL", "SINCE", "UNLESS", "TOWARD",
    "TOWARDS", "ACROSS", "ALONG", "AROUND", "BEHIND", "BEYOND", "INSIDE",
    "OUTSIDE", "NEAR", "NOW", "WHOM", "WHOSE", "ITSELF", "MYSELF",
}

QUALITY_VAGUE_EN = {
    "someone unable",
    "someone responsible",
    "contract assigning",
    "generic term",
    "person or thing",
    "something or someone",
    "someone or something",
}
QUALITY_VAGUE_IS = {
    "hafa eitthvað",
    "kenninafn sett saman",
}

EN_END = re.compile(
    r"\b(of|or|and|the|a|an|to|for|with|from|by|in|on|at|as)$", re.I
)
IS_END = re.compile(
    r"\b(og|eða|að|af|úr|með|við|á|í|fyrir|frá|um|sem|til)$", re.I
)

CHILD_WORDS_IS = {"KRAKKI", "ÓVITI", "BARN", "UNGI"}


def vague_clue(text: str, lang: str, word: str) -> bool:
    t = " ".join(text.strip().split())
    tl = t.lower()
    if not t:
        return True
    if lang == "en":
        if tl in QUALITY_VAGUE_EN:
            return True
        if tl in {"someone", "something", "person", "thing", "object", "item"}:
            return True
        if EN_END.search(tl):
            return True
        if tl.startswith("someone ") and len(tl) <= 20:
            return True
        if tl.startswith("something ") and len(tl) <= 20:
            return True
        if tl.startswith("generic "):
            return True
        return False
    if tl in QUALITY_VAGUE_IS:
        return True
    if tl in {"einhver", "eitthvað", "hlutur"}:
        return True
    if tl == "barn" and word not in CHILD_WORDS_IS:
        return True
    if IS_END.search(tl):
        return True
    return False


def clue_rank(clue: dict, lang: str, word: str) -> tuple:
    text = clue.get("text") or ""
    vague = vague_clue(text, lang, word)
    kind = 0 if clue.get("kind") == "definition" else 1
    # Prefer specific multi-word clues after dropping vague ones.
    words = len(text.split())
    return (1 if vague else 0, kind, 0 if words >= 2 else 1, -len(text))


def compact_entry(entry: dict, lang: str) -> dict | None:
    word = str(entry["word"]).upper()
    length = int(entry.get("length") or len(word))
    if length < 3 or length > 8:
        return None
    function = IS_FUNCTION if lang == "is" else EN_FUNCTION
    if word in function:
        return None
    clues_in = list(entry.get("clues") or [])
    clues_in.sort(key=lambda c: clue_rank(c, lang, word))
    clues = []
    seen = set()
    for clue in clues_in:
        text = " ".join(str(clue.get("text") or "").split())
        if not text or text.lower() in seen:
            continue
        if vague_clue(text, lang, word):
            continue
        seen.add(text.lower())
        clues.append(text)
    if not clues:
        return None
    return {
        "word": word,
        "clues": clues,
        "difficulty": int(entry.get("tier") or 3),
    }


def compact_file(src: Path, lang: str) -> dict:
    data = json.loads(src.read_text(encoding="utf-8"))
    words = []
    for entry in data:
        item = compact_entry(entry, lang)
        if item is not None:
            words.append(item)
    words.sort(key=lambda w: w["word"])
    licence = "CC BY-SA 4.0" if lang == "is" else "CC BY 4.0"
    return {
        "format": "orvakross-wordlist",
        "version": 2,
        "language": lang,
        "licence": licence,
        "note": (
            "Compact crossword bank. Unused source fields were removed. "
            "Function words and vague clues were excluded."
        ),
        "words": words,
    }


def write_json(path: Path, payload: dict) -> None:
    text = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
    gz_path = path.with_suffix(path.suffix + ".gz")
    with gzip.open(gz_path, "wb", compresslevel=9) as fh:
        fh.write(text.encode("utf-8"))
    print(
        f"{gz_path.name}: {len(payload['words'])} words, "
        f"json {len(text.encode('utf-8'))} bytes, gzip {gz_path.stat().st_size} bytes"
    )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--src", type=Path, default=Path("/tmp/clue-data"))
    parser.add_argument("--out", type=Path, default=Path("assets/words"))
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    write_json(args.out / "is.json", compact_file(args.src / "words_is.json", "is"))
    write_json(args.out / "en.json", compact_file(args.src / "words_en.json", "en"))


if __name__ == "__main__":
    main()
