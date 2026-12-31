"""Build offline indexes. Put the six upstream JSONs in build/ara-{key}.json."""
import hashlib
import json
import re
from pathlib import Path

out = Path('assets/data/quick_content_library')
books = dict(bukhari='صحيح البخاري', muslim='صحيح مسلم', abudawud='سنن أبي داود',
             tirmidhi='جامع الترمذي', nasai='سنن النسائي', ibnmajah='سنن ابن ماجه')
accepted = {'Sahih', 'Hasan', 'Hasan Sahih', 'Sahih Muslim', 'Sahih Bukhari',
            'Sahih - Agreed Upon', 'Sahih li-ghayrihi'}
manifest = {}


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def export(key, items, **metadata):
    assert items and len(set(i['id'] for i in items)) == len(items)
    raw = json.dumps(dict(items=items), ensure_ascii=False, separators=(',', ':')).encode()
    (out / (key + '.json')).write_bytes(raw)
    manifest[key] = dict(items=len(items), sha256=digest(raw), **metadata)
    print(key, len(items))


for key, label in books.items():
    url = f'https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1/editions/ara-{key}.min.json'
    raw = Path(f'build/ara-{key}.json').read_bytes()
    rows = json.loads(raw)['hadiths']
    items = []
    for r in rows:
        n = str(r['hadithnumber'])
        t = r['text'].strip()
        chapter = r['reference']['book']
        if not chapter or not 30 <= len(t) <= 8000 or any(c in t for c in '<>�'):
            continue
        if len(re.findall('[ء-ي]', t)) < 20 or re.search('[a-zA-Z]{3}', t):
            continue
        grades = {g['grade'] for g in r['grades']}
        if key not in ('bukhari', 'muslim') and (not grades or not grades <= accepted):
            continue
        # The two Sahih collections have no per-entry grading in this edition.
        grade = 'hasan' if any('Hasan' in g for g in grades) else 'sahih' if grades else None
        items.append(dict(id=f'{key}-{n}', type='hadith', title=f'{label} • {n}',
                          text=t, number=n, source=label, authenticity=grade,
                          categories=[f'الكتاب {chapter:02d}']))
    export('book_' + key, items, upstream=url, upstreamSha256=digest(raw), original=len(rows))

surahs = json.loads((out.parent/'quran_uthmani.json').read_bytes())['surahs']
extra = []
for pair in """2:127 2:128 2:201 2:250 2:286 3:8 3:9 3:16 3:38 3:53 3:147 3:191 3:192
3:193 3:194 5:83 5:114 7:23 7:47 7:89 7:126 7:151 7:155 7:156 10:85 10:86 11:47
12:101 14:35 14:40 14:41 17:24 17:80 18:10 20:25 20:114 21:83 21:87 21:89 23:29
23:97 23:98 23:109 23:118 25:65 25:74 26:83 26:84 26:85 27:19 28:16 28:21 28:24
29:30 37:100 40:7 40:8 40:9 46:15 59:10 60:4 60:5 66:8 66:11 71:28""".split():
    s, a = map(int, pair.split(':'))
    surah = surahs[s-1]
    ayah = surah['ayahs'][a-1]
    assert ayah['n'] == a and surah['number'] == s
    extra.append(dict(type='dua', id=f'dua-ayah-{s}-{a}', text=ayah['text'],
                      source=f"القرآن الكريم • {surah['name']} {a}", title=f"{surah['name']} • {a}",
                      categories=['آيات الدعاء'], url=f'https://quran.com/{s}/{a}'))

for r in json.loads((out/'hadith.json').read_bytes())['items']:
    cats = ' '.join(r['categories'])
    if r.get('excerpt') or r.get('authenticity') not in ('sahih', 'hasan'):
        continue
    for kind, match, name in [('dua', 'الأدعية المأثورة', 'أحاديث الدعاء'),
                              ('azkar', 'أذكار|الأذكار|فضائل الذكر', 'أحاديث الذكر')]:
        if re.search(match, cats):
            extra.append(dict(r, type=kind, id=kind+'-'+r['id'], categories=[name],
                              source=r['source']+' • '+r['number']))

for r in json.loads((out/'azkar.json').read_bytes())['items']:
    if r['id'] in ('hisn-27-91', 'hisn-27-92', 'hisn-27-93', 'hisn-27-94',
                   'hisn-27-96', 'hisn-27-98') or r['id'].startswith('hisn-130-'):
        if len(r['text']) <= 200:
            extra.append(dict(r, type='tasbeeh', id='tasbeeh-'+r['id'], categories=['حصن المسلم']))
for kind in ('dua', 'azkar', 'tasbeeh'):
    export('extra_'+kind, [r for r in extra if r['type'] == kind])
(out/'catalog_sources.json').write_text(json.dumps(manifest, indent=2)+'\n', encoding='utf8')
