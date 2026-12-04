"""Генератор лабораторных ЛЗ 2–14 на русском и казахском (Markdown + графики + Word).
  python3 scripts/labs/build.py
"""
import re
import docx
from docx.shared import Inches, Pt
from docx.oxml.ns import qn
from common import OUT, Lang
import glossary  # путь к scripts/ добавляет common
import part1
import part2
import part3

LABS = {**{n: getattr(part1, f"lz{n:02d}") for n in range(2, 7)}, **{n: getattr(part2, f"lz{n:02d}") for n in range(7, 11)},
        **{n: getattr(part3, f"lz{n:02d}") for n in range(11, 15)}}
NAMES = {2: ("Модель поставки и рабочее пространство", "Жеткізу моделі және жұмыс кеңістігі"), 3: ("Бизнес-кейс, устав, финмодель", "Бизнес-кейс, жарғы, қаржы моделі"),
         4: ("Story map, бэклог, НФТ", "Story map, бэклог, ФЕТ"), 5: ("WBS, релизы, зависимости", "WBS, релиздер, тәуелділіктер"), 6: ("Монте-Карло", "Монте-Карло"),
         7: ("Риски, STRIDE, соответствие", "Тәуекелдер, STRIDE, сәйкестік"), 8: ("SoW, SLA, бюджет", "SoW, SLA, бюджет"), 9: ("Два спринта и поток", "Екі спринт және ағын"),
         10: ("CI/CD и DORA", "CI/CD және DORA"), 11: ("Тестирование, UAT, инцидент", "Тестілеу, UAT, инцидент"), 12: ("ИИ-функция", "ЖИ-функциясы"),
         13: ("ИИ-ассистент PM", "PM ЖИ-ассистенті"), 14: ("Портфель и статус", "Портфель және статус")}


def runs(par, text):
    """**жирный**, `код`, [текст](ссылка) → простой текст Word."""
    text = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", text).replace("`", "").replace("\\|", "|")
    for k, piece in enumerate(text.split("**")):
        if piece:
            par.add_run(piece).bold = bool(k % 2)


def to_docx(markdown, folder, target):
    d = docx.Document()
    style = d.styles["Normal"]; style.font.name = "Times New Roman"; style.font.size = Pt(11)
    style.element.rPr.rFonts.set(qn("w:eastAsia"), "Times New Roman")
    for s in d.sections:
        s.left_margin = s.right_margin = Inches(.7)
    lines, i = markdown.split("\n"), 0
    while i < len(lines):
        line = lines[i]
        if line.startswith("```"):
            block = []
            i += 1
            while not lines[i].startswith("```"):
                block.append(lines[i]); i += 1
            if line != "```mermaid":
                d.add_paragraph("\n".join(block))
        elif line.startswith("|"):
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                if not re.match(r"^\|(-+\|)+$", lines[i]):
                    rows.append([c.strip() for c in re.split(r"(?<!\\)\|", lines[i])[1:-1]])
                i += 1
            t = d.add_table(rows=len(rows), cols=len(rows[0])); t.style = "Light Grid Accent 1"
            for r, row in enumerate(rows):
                for c, value in enumerate(row):
                    p = t.cell(r, c).paragraphs[0]; runs(p, value)
                    for run in p.runs:
                        run.font.size = Pt(8)
            continue
        elif m := re.match(r"^!\[[^\]]*\]\(([^)]+)\)$", line):
            d.add_picture(str((folder / m[1]).resolve()), width=Inches(6.6))
        elif m := re.match(r"^(#{1,3}) (.*)", line):
            d.add_heading(m[2], len(m[1]) - 1 if len(m[1]) > 1 else 0)
        elif line.startswith("<details><summary>"):
            d.add_heading(re.sub(r"<[^>]+>", "", line), 3)
        elif line.strip() and not line.startswith(("</", "<!--")):
            runs(d.add_paragraph(), line.lstrip("> "))
        i += 1
    d.save(target)


def main():
    word = OUT / "word"; word.mkdir(exist_ok=True)
    for n, fn in LABS.items():
        for code, name in (("ru", "RU"), ("kk", "KZ")):
            t = Lang(code, n)
            body = glossary.apply(fn(t) + "\n", code)
            (t.dir / f"{name}.md").write_text(body, encoding="utf-8")
            to_docx(body, t.dir, word / f"LZ{n:02d}_{name}.docx")
        print("lz", n, flush=True)
    index = ["# Лабораторные работы 2–14 / Зертханалық жұмыстар 2–14", "",
             "Генерируется: `python3 scripts/labs/build.py`. Разделы с пометкой «Синтетические данные» не являются измерениями или участием реальных людей.",
             "Жинақтау: `python3 scripts/labs/build.py`. «Синтетикалық деректер» белгісі бар бөлімдер нақты өлшем немесе нақты адамдардың қатысуы емес.", "",
             "| ЛЗ / ЗС | Тема / Тақырып | Русский | Қазақша |", "|---|---|---|---|"]
    index += [f"| {n} | {a} / {b} | [RU](lz{n:02d}/RU.md) · [Word](word/LZ{n:02d}_RU.docx) | [KZ](lz{n:02d}/KZ.md) · [Word](word/LZ{n:02d}_KZ.docx) |" for n, (a, b) in NAMES.items()]
    (OUT / "README.md").write_text(glossary.apply("\n".join(index) + "\n", "ru"), encoding="utf-8")


if __name__ == "__main__":
    main()
