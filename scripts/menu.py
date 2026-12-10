"""Offline compiler for the published Minsk menu. Never executes website code."""
import argparse
import datetime
import difflib
import hashlib
import json
import os
from pathlib import Path
import re
import tempfile
from decimal import Decimal

ROOT = Path(__file__).resolve().parents[1]
REFERENCE = ROOT / 'catalog/minsk.json'
APP = ROOT / 'Resources/Content/menu.json'
SOURCE = 'https://yarkalyan.by/ru_menu_qr'
ADDRESS = 'Минск, Володарского, 18'
SPECIAL = ('item-breakfast-1', 'Завтрак Яркальян')
# Only these (site section, group) pairs can enter the app. Nuts sit inside the web bar.
GROUPS = {
    ('kitchen', 'kitchen-0'): 'salads', ('kitchen', 'kitchen-1'): 'burgers',
    ('kitchen', 'kitchen-2'): 'starters', ('kitchen', 'kitchen-3'): 'mains',
    ('bar', 'kitchen-4'): 'snacks', ('desserts', 'kitchen-5'): 'cheesecakes',
    ('desserts', 'kitchen-6'): 'icecream', ('tea', 'tea-3'): 'coffee',
    ('tea', 'tea-2'): 'tea', ('tea', 'tea-0'): 'ceremony',
    ('tea', 'tea-1'): 'hot', ('cold', 'cold-0'): 'cold',
    ('cold', 'cold-1'): 'juice', ('cold', 'cold-2'): 'lemonade',
    ('breakfast', 'breakfast-0'): 'breakfast', ('lunch', 'lunch-0'): 'lunch',
}
BLOCK = re.compile(r'hook|kalyan|tabak|tobac|smok|vape|курит|курени|кальян|табак|парит|'
                   r'(?<!без)алкогол|виски|водка|текила|ликер|вермут|пиво|prosecco|jameson|'
                   r'\b(вино|ром|джин|бренди|коньяк|шампанское|сидр|акция|скидка)\b|\bBYN\b', re.I)


def require(ok, message):
    if not ok:
        raise ValueError(message)


def dump(obj):
    return json.dumps(obj, ensure_ascii=False, indent=2) + '\n'


def sha(data):
    return hashlib.sha256(data).hexdigest()


def unique_object(pairs):
    require(len(dict(pairs)) == len(pairs), 'Повтор ключа JSON')
    return dict(pairs)


def parse(text):
    return json.loads(text, object_pairs_hook=unique_object)


def extract(raw, date):
    html = raw.decode('utf-8')
    require(f'content="{SOURCE}"' in html, 'Другой URL')
    decoder = json.JSONDecoder(object_pairs_hook=unique_object)

    def embedded(marker):
        require(html.count(marker) == 1, 'Проверьте разметку ' + marker)
        return decoder.raw_decode(html.split(marker)[1].lstrip())[0]['ru']

    labels = embedded(', labels=')
    require(labels['city'] + ', ' + labels['address'] == ADDRESS and labels['currency'] == 'Все цены в BYN', 'Точка или валюта изменилась')
    # Parse only the literal schedule grammar, never eval JavaScript.
    match = re.findall(r'var schedules=(\{[^;]+\});', html)
    require(len(match) == 1, 'Проверьте расписание')
    hours = parse(re.sub(r'([a-z]+):', r'"\1":', match[0]).replace("'", '"'))
    groups, excluded = [], {}
    for section in embedded('var menu='):
        for group in section['groups']:
            key = section['category'], group['id']
            if key not in GROUPS:
                excluded['/'.join(key)] = len(group['items'])
                continue
            require(not group['notes'], 'Проверьте примечания ' + group['id'])
            groups.append(dict(section=key[0], **group))
    return dict(source=SOURCE, address=ADDRESS, currency='BYN', updatedAt=date,
                pageSHA256=sha(raw), schedules=hours, allDay=labels['allDay'],
                excludedGroups=excluded, groups=groups)


def schedule(periods):
    require(set(periods) == {'weekday', 'weekend'}, 'Неверные дни')
    result = []
    for day, label in [('weekday', 'Пн–пт'), ('weekend', 'Сб–вс')]:
        times = periods[day]
        if times is None:
            continue
        require(len(times) == 2 and times[0] != times[1] and
                all(re.fullmatch(r'(?:[01]\d|2[0-3]):[0-5]\d', t) for t in times), 'Неверные часы')
        result.append(label + ' ' + '–'.join(times))
    require(result, 'Нет часов подачи')
    return ' · '.join(result)


def size_key(size):
    if not size:
        return 'portion'
    match = re.fullmatch(r'(\d+(?:[.,]\d+)?) (мл|л)', size)
    if match:
        ml = Decimal(match[1].replace(',', '.')) * (1000 if match[2] == 'л' else 1)
        require(ml > 0 and ml == int(ml), 'Неверный объём')
        return 'ml-' + str(int(ml))
    require(re.fullmatch(r'(?:Вес компонентов · )?[1-9]\d*(?: / [1-9]\d*)* г', size), 'Согласуйте порцию ' + size)
    return 'g-' + '-'.join(re.findall(r'\d+', size))


def clean(text):
    require(isinstance(text, str) and not BLOCK.search(text.lower().replace('ё', 'е')), 'Проверить текст: ' + str(text))
    return text


def compile_menu(ref, approved):
    require((ref['source'], ref['address'], ref['currency']) == (SOURCE, ADDRESS, 'BYN'), 'Неверный источник')
    datetime.date.fromisoformat(ref['updatedAt'])
    require(re.fullmatch('[a-f0-9]{64}', ref['pageSHA256']), 'Нет хеша страницы')
    hours = {k: schedule(v) for k, v in ref['schedules'].items()}
    require(set(hours) == {'kitchen', 'breakfast', 'lunch'} and ref['allDay'] == 'Круглосуточно', 'Проверить часы')
    groups = {(g['section'], g['id']): g for g in ref['groups']}
    require(len(groups) == len(ref['groups']) and groups.keys() == GROUPS.keys(), 'Проверить состав разделов')
    pending = []
    incoming = set()
    for key, group in groups.items():
        for item in group['items']:
            pid, name = item['productId'], item['name']
            incoming.add(pid)
            if pid != 'item-832397398-4' and approved.get(pid) != [GROUPS[key], name]:
                pending.append(f"{pid} · {GROUPS[key]} · {name} · {item['variants']}")
    pending.extend('Нет в снимке · ' + pid for pid in sorted(set(approved) - incoming))
    require(not pending, 'На согласование\n' + '\n'.join(pending))
    categories, seen, variants = [], set(), set()
    for key, cid in GROUPS.items():
        g = groups[key]
        require(g['items'] and clean(g['name']).strip() and not g['notes'], 'Пустой раздел или примечание')
        service = key[0] if key[0] in ('breakfast', 'lunch') else 'main'
        note = ref['allDay'] if g['allDay'] else hours.get(key[0])
        items = {}
        for x in g['items']:
            pid, name = x['productId'], x['name']
            require(pid not in seen and re.fullmatch('[a-z0-9-]+', pid), 'Повтор или неверный ID ' + pid)
            seen.add(pid)
            if (cid, pid, name) == ('hot', 'item-832397398-4', 'Алкогольный глинтвейн'):
                continue
            require(approved.get(pid) == [cid, name], 'Согласуйте позицию ' + pid + ' ' + name)
            require(name.strip() and not x['oldPrice'] and x['allDay'] == g['allDay'], 'Проверить акцию или подачу ' + name)
            if (pid, name) != SPECIAL or cid != 'breakfast':
                clean(name)
            item = dict(id=pid, name=name, description=clean(x['description']), details=clean(x.get('details', '')), variants=[])
            # These two source IDs are the same water in different bottles.
            if pid in ('item-832560165-5', 'item-832560165-6'):
                require(name == 'Edis' and cid == 'cold', 'Проверьте Edis')
                item['id'] = 'edis'
            existing = items.setdefault(item['id'], item)
            require(all(existing[k] == item[k] for k in ('name', 'description', 'details')), 'Разный состав ' + name)
            require(x['variants'], 'Нет цены ' + name)
            for size, price in x['variants']:
                size = size or x['amount']
                require(size or (cid == 'ceremony' and len(x['variants']) == 1), 'Не указана порция ' + name)
                require(not x['amount'] or x['amount'] == size, 'Разные порции ' + name)
                require(re.fullmatch(r'\d+(?:[.,]\d{1,2})?', price), 'Проверить цену ' + name)
                cents = int(Decimal(price.replace(',', '.')) * 100)
                require(0 < cents <= 99999999, 'Неверная цена ' + name)
                vid = existing['id'] + '/' + size_key(size)
                require(vid not in variants, 'Повтор варианта ' + vid)
                variants.add(vid)
                existing['variants'].append(dict(id=vid, size=size, priceKopecks=cents))
        names = [re.sub(r'\W', '', x['name'].lower().replace('ё', 'е')) for x in items.values()]
        require(names and len(set(names)) == len(names), 'Проверьте дубли ' + cid)
        categories.append(dict(id=cid, service=service, title=g['name'], note=note, items=list(items.values())))
    require(set(approved) == seen - {'item-832397398-4'}, 'Проверить список разрешённых позиций')
    result = dict(updatedAt=ref['updatedAt'], currency='BYN', categories=categories)
    # Inspect the complete serialized resource, including identifiers. Exempt one
    # exact name only after its product, group and unique ID have been checked.
    clean(dump(result).replace('"name": "' + SPECIAL[1] + '"', '"name": ""', 1).replace('"currency": "BYN"', ''))
    return result


def update(path, candidate, approval=None, check=False):
    old = path.read_text()
    require(candidate['categories'] and all(g['items'] for g in candidate['categories']), 'Пустое меню')
    require(candidate['updatedAt'] >= parse(old)['updatedAt'], 'Снимок старее рабочего меню')
    new = dump(candidate)
    if check:
        require(old == new, 'Каталог отличается от эталона')
        return
    token = sha((old + '\0' + new).encode())
    print(''.join(difflib.unified_diff(old.splitlines(True), new.splitlines(True), 'iOS', 'Снимок')))
    print('Код проверки', token)
    if approval is None:
        return
    require(approval == token and path.read_text() == old, 'Повторите сверку')
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False, mode='w') as f:
        try:
            f.write(new)
            f.flush()
            os.fsync(f.fileno())
            os.chmod(f.name, 0o644)
            os.replace(f.name, path)
        finally:
            Path(f.name).unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--extract', type=Path, help='HTML → JSON на stdout')
    mode.add_argument('--apply', metavar='REVIEW_HASH')
    mode.add_argument('--check', action='store_true')
    parser.add_argument('--date')
    args = parser.parse_args()
    if args.extract:
        require(args.date, 'Укажите дату сверки --date YYYY-MM-DD')
        print(dump(extract(args.extract.read_bytes(), args.date)), end='')
        return
    ref = parse(REFERENCE.read_text())
    approved = parse((REFERENCE.parent / 'approved.json').read_text())
    if not args.check:
        print('Не импортируются разделы', ref['excludedGroups'])
        print('Исключена алкогольная позиция item-832397398-4, если она есть в снимке.')
    update(APP, compile_menu(ref, approved), args.apply, args.check)


if __name__ == '__main__':
    try:
        main()
    except (ValueError, KeyError, TypeError, OSError) as exc:
        raise SystemExit('Импорт остановлен. ' + str(exc))
