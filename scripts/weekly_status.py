# scripts/weekly_status.py
# Lab 13 version was abridged (helper functions were not shown); they are implemented below with the GitHub REST API.
import os, json, requests

REPO = os.getenv("GH_REPO", "meirzhanotebai06-pixel/LogisticsApp")
HEADERS = {"Authorization": f"Bearer {os.environ['GH_TOKEN']}", "Accept": "application/vnd.github+json"}
API = "https://api.github.com"
WORKFLOW = os.getenv("GH_WORKFLOW", "ios-build.yml")

from datetime import datetime, timedelta, timezone
import statistics

def _get(path, **params):
    r = requests.get(f"{API}/repos/{REPO}{path}", headers=HEADERS, params={"per_page": 100, **params}, timeout=20)
    r.raise_for_status()
    return r.json()

def _since(days=7):
    return (datetime.now(timezone.utc) - timedelta(days=days)).strftime("%Y-%m-%dT%H:%M:%SZ")

def _issues(**params):
    return [i for i in _get("/issues", **params) if "pull_request" not in i]

def _title(i):
    return f"#{i['number']} {i['title']}"

def count_closed_issues(repo, headers):
    return len(_issues(state="closed", since=_since()))

def count_opened_issues(repo, headers):
    return len([i for i in _issues(state="all", since=_since()) if i["created_at"] >= _since()])

def list_in_progress(repo, headers):
    return [_title(i) for i in _issues(state="open", labels="in progress")]

def list_blocked_issues(repo, headers):
    return [_title(i) for i in _issues(state="open", labels="blocked")]

def calc_cycle_time_p85(repo, headers):
    days = []
    for i in _issues(state="closed", since=_since(28)):
        a = datetime.fromisoformat(i["created_at"].replace("Z", "+00:00"))
        b = datetime.fromisoformat(i["closed_at"].replace("Z", "+00:00"))
        days.append((b - a).total_seconds() / 86400)
    if len(days) < 2:
        return None  # not enough data: prompt says to write 'data not available'
    return round(statistics.quantiles(days, n=100)[84], 1)

def _runs():
    return _get(f"/actions/workflows/{WORKFLOW}/runs", status="completed", created=f">={_since()[:10]}")["workflow_runs"]

def count_successful_deploys(repo, headers):
    return sum(1 for r in _runs() if r["conclusion"] == "success")

def count_failed_deploys(repo, headers):
    return sum(1 for r in _runs() if r["conclusion"] == "failure")

def get_milestone_progress(repo, headers):
    ms = _get("/milestones", state="open")
    if not ms:
        return None
    m = ms[0]
    total = m["open_issues"] + m["closed_issues"]
    return {"title": m["title"], "pct": round(100 * m["closed_issues"] / total) if total else None}

def get_top_risks(repo, headers, limit=3):
    return [_title(i) for i in _issues(state="open", labels="risk")[:limit]]

def collect_facts(week_label):
    # GitHub API арқылы нақты метрикаларды есептеу
    facts = {
        "period": week_label,
        "closed": count_closed_issues(REPO, HEADERS),
        "opened": count_opened_issues(REPO, HEADERS),
        "in_progress": list_in_progress(REPO, HEADERS),
        "blocked": list_blocked_issues(REPO, HEADERS),
        "cycle_p85_days": calc_cycle_time_p85(REPO, HEADERS),
        "deploys": count_successful_deploys(REPO, HEADERS),
        "failed_deploys": count_failed_deploys(REPO, HEADERS),
        "milestone_pct": get_milestone_progress(REPO, HEADERS),
        "risks_top": get_top_risks(REPO, HEADERS, limit=3),
    }
    return facts

PROMPT_TEMPLATE = """Рөл: Сен LogisticsApp IT-жобасының жетекшісіне тапсырыс беруші мен
демеушіге арналған апталық статус-есеп дайындауға көмектесесің.

Деректер (фактілердің жалғыз көзі, ештеңе қоспа):
{facts}

Мәтінге қойылатын талаптар:
- көлемі 250 сөзден аспасын, төрт бөлім: Жасалды / Орындалуда / Мәселелер / Шешім қажет;
- тек деректердегі сандарды қолдан, дөңгелектеме және қайта есептеме;
- деректерде жоқ мерзімдерді бағалама және күндерді уәде етпе;
- 'сәтті', 'керемет', 'айтарлықтай' сияқты бағалаушы сөздерді қолданба;
- әр мәселе бойынша біздің тараптан не жасалғанын және тапсырыс берушіден не қажет екенін көрсет;
- егер бөлімге деректер болмаса, 'деректер жоқ' деп жаз, ойдан шығарма.
Пішім: Markdown, екінші деңгейлі тақырыптар."""

if __name__ == "__main__":
    facts = collect_facts("17-23 қараша 2026")
    prompt = PROMPT_TEMPLATE.format(facts=json.dumps(facts, ensure_ascii=False))
    r = requests.post("http://localhost:11434/api/generate", json={
        "model": "qwen2.5:7b", "prompt": prompt, "stream": False, "options": {"temperature": 0.2}
    })
    os.makedirs("reports", exist_ok=True)
    with open("reports/DRAFT-status-2026-11-23.md", "w", encoding="utf-8") as f:
        f.write(r.json()["response"])
