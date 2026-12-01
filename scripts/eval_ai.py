# scripts/eval_ai.py — ЛЗ 12: необязательное сравнение LLM с baseline (Tests/CargoClassifier). Нужен Ollama.
import json, requests, numpy as np
from sklearn.metrics import accuracy_score, f1_score, precision_score, recall_score

PROMPT_FEWSHOT = """Сіз - LogisticsApp жүйесінің жүк санатын анықтайтын көмекшісіз.
Берілген мәтіннен жүкті келесі 5 санаттың біреуіне ғана жіктеңіз:
1 - Құрылыс материалдары (Ашық борт / Самосвал)
2 - Температуралық жүктер (Рефрижератор / Изотерм)
3 - Қауіпті жүктер (ADR арнайы көлігі)
4 - Жалпы өндірістік тауарлар (Стандартты Тент / Фура 20т)
5 - Шағын көлемді жүктер (Газель / Экспресс 1.5т)

Мысалдар:
Өтінім: Астанаға 20т цемент пен құм қажет -> 1
Өтінім: -18 градус сақтайтын ет тасымалдау -> 2
Өтінім: Қышқыл реагенттері, 8-сынып ADR -> 3
Өтінім: 33 паллет тұрмыстық техника тентпен -> 4
Өтінім: Қала ішінде 300 кг жиһаз Газельмен -> 5

Тек қана санаттың санын және сенімділік деңгейін JSON пішімінде қайтарыңыз:
{"category": X, "confidence": 0.XX}

Өтінім мәтіні: {text}"""

def evaluate():
    dataset = [json.loads(line) for line in open('evals/dataset.jsonl', encoding='utf-8')]
    y_true = [x['label'] for x in dataset]
    y_pred = []
    
    for item in dataset:
        resp = requests.post('http://localhost:11434/api/generate', json={
            'model': 'qwen2.5:3b',
            'prompt': PROMPT_FEWSHOT.replace('{text}', item['text']),
            'stream': False,
            'options': {'temperature': 0, 'seed': 42}
        })
        res_json = json.loads(resp.json()['response'])
        y_pred.append(res_json['category'])

    print('Accuracy:', round(accuracy_score(y_true, y_pred), 3))
    print('Macro F1:', round(f1_score(y_true, y_pred, average='macro'), 3))

if __name__ == '__main__':
    evaluate()
