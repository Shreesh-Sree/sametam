"""Rebuild the bundled fonts from the unmodified Google Fonts files.

    python3 tool/build_fonts.py SOURCE_DIR fonts

SOURCE_DIR holds the upstream folders (anektamil/, tirotamil/, ...) from
google/fonts revision ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9. Needs fonttools.

Anek: width pinned to 100 and weight limited to 400-700, which removes most
of the download. Names: the seven letters-only files used by the language
picker, so every language can show its own name before its font is fetched.
Neither family declares a Reserved Font Name.
"""
import shutil
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

ANEK = {"latin": "Latin", "devanagari": "Devanagari", "tamil": "Tamil",
        "telugu": "Telugu", "malayalam": "Malayalam", "kannada": "Kannada",
        "bangla": "Bangla", "gujarati": "Gujarati", "gurmukhi": "Gurmukhi",
        "odia": "Odia"}
TIRO = {"tirodevanagarihindi": "TiroDevanagariHindi", "tirotamil": "TiroTamil"}
NAMES = {"telugu": "తెలుగు", "malayalam": "മലയാളം", "kannada": "ಕನ್ನಡ",
         "bangla": "বাংলা", "gujarati": "ગુજરાતી", "gurmukhi": "ਪੰਜਾਬੀ",
         "odia": "ଓଡ଼ିଆ"}


def main(source, out):
    for folder, name in ANEK.items():
        src = source / f"anek{folder}"
        dst = out / f"anek_{folder}"
        dst.mkdir(parents=True, exist_ok=True)
        font = TTFont(src / f"Anek{name}[wdth,wght].ttf")
        font = instancer.instantiateVariableFont(
            font, {"wdth": 100, "wght": (400, 400, 700)})
        font.save(dst / f"Anek{name}.ttf")
        shutil.copy(src / "OFL.txt", dst / "OFL.txt")
        if folder in NAMES:
            saved = TTFont(dst / f"Anek{name}.ttf")
            fixed = instancer.instantiateVariableFont(saved, {"wght": 600})
            tool = subset.Subsetter(subset.Options(layout_features=["*"]))
            tool.populate(text=NAMES[folder])
            tool.subset(fixed)
            (out / "names").mkdir(exist_ok=True)
            fixed.save(out / "names" / f"Name{name}.ttf")
    for folder, name in TIRO.items():
        dst = out / folder.replace("tiro", "tiro_")
        dst.mkdir(parents=True, exist_ok=True)
        shutil.copy(source / folder / f"{name}-Regular.ttf", dst / f"{name}.ttf")
        shutil.copy(source / folder / "OFL.txt", dst / "OFL.txt")


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(sys.argv[2]))
