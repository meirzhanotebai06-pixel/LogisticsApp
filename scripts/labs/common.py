"""Общие функции генератора лабораторных (RU/KZ)."""
import json, sys
from pathlib import Path
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import pmlib  # noqa: E402

OUT = ROOT / "docs/labs"
load = pmlib.load
SYN = load("docs/labs/data/synthetic.json")


class Lang:
    def __init__(self, code, lab):
        self.code, self.lab = code, lab
        self.dir = OUT / f"lz{lab:02d}"
        self.dir.mkdir(parents=True, exist_ok=True)

    def __call__(self, ru, kk):
        return ru if self.code == "ru" else kk

    def chart(self, name, draw, size=(8, 4.2), alt=None):
        fig = plt.figure(figsize=size)
        draw(fig)
        fig.tight_layout()
        file = f"{name}_{self.code}.png"
        fig.savefig(self.dir / file, dpi=130)
        plt.close(fig)
        return f"![{alt or name}]({file})"

    def synthetic(self):
        return self(
            "> ⚠️ **Синтетические данные (учебные).** Реальных клиентов у проекта нет, преподаватель разрешил синтетические данные. "
            "Подготовлены ИИ-моделью Bilbo. Это не настоящие интервью, подписи, приёмка или измерения; в метрики репозитория они не входят.",
            "> ⚠️ **Синтетикалық деректер (оқу үшін).** Жобада нақты клиенттер жоқ, оқытушы синтетикалық деректерге рұқсат берді. "
            "Bilbo ЖИ-моделі дайындаған. Бұл нақты сұхбат, қол қою, қабылдау немесе өлшем емес; репозиторий метрикаларына кірмейді.")


def table(head, rows):
    esc = lambda v: str(v).replace("|", "\\|").replace("\n", " ")
    return "\n".join(["| " + " | ".join(map(esc, head)) + " |", "|" + "---|" * len(head)]
                     + ["| " + " | ".join(map(esc, r)) + " |" for r in rows])


def money(v):
    return f"{v:,.0f}".replace(",", " ")


def link(path, text):
    return f"[{text}](../../../{path})"


def gh_issue(n):
    return f"[#{n}](https://github.com/meirzhanotebai06-pixel/LogisticsApp/issues/{n})"


def status_table(t, items):
    """items: (пункт_ru, пункт_kk, вид, комментарий_ru, комментарий_kk); вид: real | synth | partial."""
    kind = {"real": t("✅ сделано", "✅ орындалды"), "synth": t("🧪 синтетические данные", "🧪 синтетикалық деректер"),
            "partial": t("◐ частично", "◐ ішінара")}
    return "## " + t("Выполнение пунктов задания", "Тапсырма тармақтарының орындалуы") + "\n\n" + table(
        [t("Пункт задания", "Тапсырма тармағы"), t("Статус", "Мәртебе"), t("Где и что", "Қайда және не")],
        [(t(a, b), kind[k], t(c, d)) for a, b, k, c, d in items])
