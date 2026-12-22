"""balance.json의 숫자를 줄 모양 그대로 두고 바꾼다(game/에서 실행).
   python3 tools/balance/setb.py growth.prime_k=0.0068 classes.hunter.arts.dolgae.strikes.0.mul=5.5
   없는 칸은 「+부모.새칸=값」: 부모 묶음의 마지막 칸 뒤에 한 줄로 더한다."""
import json, sys

DEC = json.JSONDecoder()
WS = ' \t\r\n'


def spans(s, i, path, out):
    """값 하나를 읽으며 길 → (시작, 끝) 자리를 적는다."""
    st = i
    if s[i] in '{[':
        close = '}' if s[i] == '{' else ']'
        obj = s[i] == '{'
        i += 1
        n = 0
        while True:
            while s[i] in WS + ',':
                i += 1
            if s[i] == close:
                i += 1
                break
            if obj:
                key, i = DEC.raw_decode(s, i)
                while s[i] in WS + ':':
                    i += 1
            else:
                key = str(n)
            i = spans(s, i, path + (key,), out)
            n += 1
    else:
        _, i = DEC.raw_decode(s, i)
    out[path] = (st, i)
    return i


def main(args):
    f = 'data/balance.json'
    s = open(f, encoding='utf-8').read()
    for a in args:
        p, v = a.split('=', 1)
        json.loads(v)
        out = {}
        spans(s, 0, (), out)
        if p.startswith('+'):
            path = tuple(p[1:].split('.'))
            kids = [k for k in out if len(k) == len(path) and k[:-1] == path[:-1]]
            assert path not in out, '이미 있음: ' + p
            last = max(kids, key=lambda k: out[k][1])
            line = s.rfind('\n', 0, out[last][0]) + 1
            ind = s[line:len(s)][:len(s[line:]) - len(s[line:].lstrip(' '))]
            end = out[last][1]
            s = s[:end] + ',\n' + ind + json.dumps(path[-1]) + ': ' + v + s[end:]
            print(p, '새 칸', v)
        else:
            b, e = out[tuple(p.split('.'))]
            print(p, s[b:e][:60], '->', v)
            s = s[:b] + v + s[e:]
    json.loads(s)
    open(f, 'w', encoding='utf-8').write(s)


if __name__ == '__main__':
    main(sys.argv[1:])
