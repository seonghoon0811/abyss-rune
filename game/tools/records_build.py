#!/usr/bin/env python3
"""기록 창(data/records.json)의 「찾은 글」을 지도에서 다시 모은다(g1.3.464).

일지·조각·곳 묶음은 records.json에 손으로 적고, 이 도구는 texts(지도의 기록·탁본·잔해 글)만 새로 쓴다.
지도의 글을 고치거나 더하면 돌린다: python3 game/tools/records_build.py  (test_record_book이 어긋남을 알려 준다)
"""
import json
import os

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data')
KINDS = ('record', 'stele', 'remains')


def load(*p):
    with open(os.path.join(DATA, *p), encoding='utf-8') as f:
        return json.load(f)


def texts(book):
    given = load('settlements.json').get('records', {})
    out = {}
    for g in book['places']:
        for mid in g['maps']:
            for m in load('maps', mid + '.json').get('markers', []):
                kind = 'record' if m['type'] == 'record' else m.get('what', '') if m['type'] == 'interact' else ''
                if kind in KINDS and m.get('text'):
                    out['%s/%s' % (mid, m['id'])] = [m.get('title') or m.get('name', ''), m['text']]
            for k, r in given.items():
                if k.split('/')[0] == mid:
                    out[k] = [r['title'], r['text']]
    return out


def main():
    book = load('records.json')
    book['texts'] = texts(book)
    with open(os.path.join(DATA, 'records.json'), 'w', encoding='utf-8') as f:
        json.dump(book, f, ensure_ascii=False, indent=1)
        f.write('\n')
    print('글 %d개, 곳 %d묶음' % (len(book['texts']), len(book['places'])))


if __name__ == '__main__':
    main()
