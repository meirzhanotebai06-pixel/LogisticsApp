"""Снимок реальных данных проекта: issues, доска, запуски CI, коммиты (ЛЗ 9, 10, 13).
Нужен авторизованный `gh`. Доска пользователя требует токен с правом read:project (в CI — GH_PROJECT_TOKEN).
Персональные данные (авторы, исполнители, e-mail) не сохраняются.
"""
import csv, json, os, subprocess
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "docs/metrics/data"
REPO = os.getenv("GH_REPO", "meirzhanotebai06-pixel/LogisticsApp")
OWNER = REPO.split("/")[0]


def run(cmd, env=None):
    return subprocess.run(cmd, cwd=ROOT, check=True, capture_output=True, text=True, env=env).stdout


def main():
    now = datetime.now(timezone.utc).replace(microsecond=0)
    issues = json.loads(run(["gh", "issue", "list", "-R", REPO, "--state", "all", "-L", "500",
                             "--json", "number,title,state,labels,createdAt,closedAt"]))
    for i in issues:
        i["labels"] = [label["name"] for label in i["labels"]]
    runs = json.loads(run(["gh", "api", f"repos/{REPO}/actions/runs?per_page=100"]))["workflow_runs"]
    runs = [{k: r[k] for k in ("id", "name", "head_branch", "head_sha", "event", "status", "conclusion",
                               "created_at", "updated_at")} for r in runs]
    commits = [dict(zip(("sha", "committed_at", "parents"), line.split("|"))) for line in
               run(["git", "log", "--all", "--format=%H|%cI|%P"]).splitlines()]
    board, board_error = None, None
    try:
        env = {**os.environ, **({"GH_TOKEN": os.environ["GH_PROJECT_TOKEN"]} if os.getenv("GH_PROJECT_TOKEN") else {})}
        items = json.loads(run(["gh", "project", "item-list", "1", "--owner", OWNER, "-L", "500", "--format", "json"], env))
        board = [{"number": it.get("content", {}).get("number"), "status": it.get("delivery Status") or it.get("status")}
                 for it in items["items"]]
    except subprocess.CalledProcessError as error:
        board_error = error.stderr.strip()[:200]
    DATA.mkdir(parents=True, exist_ok=True)
    snapshot = {"repo": REPO, "collected_at": now.isoformat(), "issues": sorted(issues, key=lambda i: i["number"]),
                "runs": runs, "commits": commits, "board": board, "board_error": board_error}
    (DATA / "github-snapshot.json").write_text(json.dumps(snapshot, ensure_ascii=False, indent=1) + "\n")
    if board is not None:  # история для кумулятивной диаграммы потока: одна строка на день
        columns = [c["name"] for c in json.loads((ROOT / "docs/process/kanban.json").read_text())["columns"]]
        path = DATA / "flow-history.csv"
        rows = list(csv.DictReader(path.open())) if path.exists() else []
        today = {"date": now.date().isoformat(), **{c: sum(b["status"] == c for b in board) for c in columns}}
        rows = [r for r in rows if r["date"] != today["date"]] + [today]
        with path.open("w", newline="") as f:
            writer = csv.DictWriter(f, fieldnames=["date", *columns])
            writer.writeheader()
            writer.writerows(rows)
    print(f"issues={len(issues)} runs={len(runs)} commits={len(commits)} board={'нет данных' if board is None else len(board)}")


if __name__ == "__main__":
    main()
