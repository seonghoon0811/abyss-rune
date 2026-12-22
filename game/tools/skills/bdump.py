import json,re
def dump(d, raw):
    out=json.dumps(d,ensure_ascii=False,indent=2)+'\n'
    # 원본에서 한 줄로 적힌 숫자 배열은 한 줄로 되돌림
    for m in re.finditer(r'^( *)"([^"]+)": \[([0-9., -]+)\](,?)$', raw, re.M):
        ind,key,body,comma=m.groups()
        nums=[x.strip() for x in body.split(',')]
        exp=ind+'"'+key+'": [\n'+',\n'.join(ind+'  '+n for n in nums)+'\n'+ind+']'+comma
        out=out.replace(exp, m.group(0),1)
    return out
