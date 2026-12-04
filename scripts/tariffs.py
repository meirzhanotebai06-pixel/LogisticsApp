"""ЛЗ 8: проверка допущений бюджета по официальным тарифам (docs/finance/tariffs.json) -> docs/finance/tariffs.md."""
import glossary
import pmlib

ROOT = pmlib.ROOT
t = pmlib.load("docs/finance/tariffs.json")
m = pmlib.load("docs/finance/model.json")
price = {i["id"]: i for i in t["items"]}
kzt = t["assumptions"]["usd_to_kzt"]
pro_year = price["supabase-pro"]["price"] * 12 * kzt
assumed_year = 60_000  # допущение бизнес-кейса: резерв на облако, ₸ в год (ЛЗ 3)
extra = pro_year - assumed_year


def economics(tco):
    annual = (m["orders_per_week"] * m["weeks_per_year"] * m["minutes_saved"] / 60 * m["customer_staff_rate"]
              + m["error_incidents_per_month"] * 12 * m["error_hours"] * m["customer_staff_rate"] * m["error_reduction"])
    effects = [annual * m["year1_effect_share"], annual, annual]
    flows = [e - c for e, c in zip(effects, tco)]
    npv = sum(f / (1 + m["discount_rate"]) ** y for y, f in enumerate(flows, 1))
    return 100 * (sum(effects) - sum(tco)) / sum(tco), npv


base_roi, base_npv = economics(m["tco_by_year"])
pro_roi, pro_npv = economics([c + extra for c in m["tco_by_year"]])
n = lambda v: f"{round(v):,}".replace(",", " ")
lines = ["# Тарифы и проверка допущений бюджета (ЛЗ 8)", "", f"Цены сняты {t['accessed']} с официальных страниц. Это снимок: тарифы меняются, перед решением их надо сверить заново.", "",
         "| Что | Цена | Единица | Источник |", "|---|---|---|---|"]
lines += [f"| {i['item']} | {i['price']:g} {i['currency']} | {i['unit']} | [страница]({i['source']}) |" for i in t["items"]]
lines += ["", f"Курсы — допущения: {kzt} ₸ за $1, EUR/USD {t['assumptions']['eur_to_usd']}.", "", "## Что это меняет в бизнес-кейсе", "",
          f"- В модели (ЛЗ 3) облако закладывалось как допущение **{n(assumed_year)} ₸ в год**. План Supabase Pro по тарифу — ${price['supabase-pro']['price']:g} в месяц = **{n(pro_year)} ₸ в год**, то есть на {n(extra)} ₸ в год больше.",
          "- План Free стоит $0, но по описанию страницы его проекты **приостанавливаются после недели неактивности**, а резервные копии в описании есть только у Pro (ежедневные, 7 дней). Для требования NFR-08 (RPO ≤ 24 ч) нужен Pro.",
          f"- Если взять Pro: ROI за 3 года **{pro_roi:.1f} %** вместо {base_roi:.1f} %, NPV **{n(pro_npv)} ₸** вместо {n(base_npv)} ₸.",
          "", f"Вывод: при тарифе Pro ROI {pro_roi:.1f} %, NPV {n(pro_npv)} ₸ — {'проект остаётся окупаемым' if pro_npv > 0 else 'с учётом стоимости денег проект не окупается за три года'} при прежних допущениях по объёму и экономии времени. "
          "Объём заявок и экономию всё равно нужно подтвердить замером.", "",
          "Стоимость ИИ-функции и точка окупаемости собственного сервера: [docs/ai/cost.md](../ai/cost.md).", ""]
(ROOT / "docs/finance/tariffs.md").write_text("\n".join(lines))
glossary.apply_file("docs/finance/tariffs.md")
print("\n".join(lines[-9:]))
