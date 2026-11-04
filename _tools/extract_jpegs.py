"""Extract scanned page images (DCTDecode) from a PDF, in page order."""
import re, sys, os, pathlib

OBJ_RE = re.compile(rb'(\d+)\s+0\s+obj\b(.*?)(?:endobj)', re.S)

def parse_objects(data):
    objs = {}
    for m in OBJ_RE.finditer(data):
        num = int(m.group(1))
        body = m.group(2)
        objs[num] = body
    return objs

def stream_bytes(body, data):
    i = body.find(b'stream')
    if i == -1:
        return None
    p = i + len(b'stream')
    while p < len(body) and body[p] in (0x0d, 0x0a):
        p += 1
    m = re.search(rb'/Length\s+(\d+)', body[:i])
    if m:
        n = int(m.group(1))
        return body[p:p+n]
    e = body.rfind(b'endstream')
    return body[p:e]

def page_order(data, objs):
    pages = []
    for num, body in objs.items():
        head = body.split(b'stream')[0]
        if re.search(rb'/Type\s*/Page\b(?!s)', head):
            refs = []
            m = re.search(rb'/XObject\s*<<(.*?)>>', head, re.S)
            if m:
                for r in re.finditer(rb'/(\w+)\s+(\d+)\s+0\s+R', m.group(1)):
                    refs.append(int(r.group(2)))
            pages.append((num, refs))
    return pages

def main(pdf, out_dir):
    data = pathlib.Path(pdf).read_bytes()
    objs = parse_objects(data)
    pages = page_order(data, objs)
    os.makedirs(out_dir, exist_ok=True)
    written = 0
    seen = set()
    for idx, (pnum, refs) in enumerate(pages, 1):
        img = None
        for r in refs:
            body = objs.get(r, b'')
            if b'/DCTDecode' in body.split(b'stream')[0]:
                img = r
                break
        if img is None:
            continue
        raw = stream_bytes(objs[img], data)
        if not raw or not raw.startswith(b'\xff\xd8'):
            continue
        out = os.path.join(out_dir, f'p{idx:03d}.jpg')
        pathlib.Path(out).write_bytes(raw)
        written += 1
    return len(pages), written

if __name__ == '__main__':
    print('%d pages, %d written' % main(sys.argv[1], sys.argv[2]))
