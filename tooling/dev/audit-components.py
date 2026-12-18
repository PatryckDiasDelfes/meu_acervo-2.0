"""Inventory of direct Dart dependencies. Run from any directory with Python 3."""
from collections import Counter
from pathlib import Path
import re

root = Path(__file__).resolve().parents[2] / 'apps/client/lib'
files = sorted(root.rglob('*.dart'))
edges = Counter()
pages = set()
sizes = {}
for file in files:
    path = file.relative_to(root)
    text = file.read_text(encoding='utf8')
    sizes[path] = len(text.splitlines())
    for uri in re.findall(r"^(?:import|export)\s+['\"]([^'\"]+)", text, re.M):
        if uri.startswith('package:meu_acervo/'):
            target = Path(uri.split('/', 1)[1])
        elif ':' not in uri:
            target = (file.parent / uri).resolve().relative_to(root)
        else:
            continue
        if file.name.endswith('_page.dart') and 'data' in target.parts:
            pages.add(path)
        if path.parts[0] == target.parts[0] == 'features':
            a, b = path.parts[1], target.parts[1]
            if a != b:
                edges[a, b] += 1

print(f'{len(files)} arquivos Dart, {sum(sizes.values())} linhas')
for path in sorted(sizes, key=sizes.get, reverse=True)[:12]:
    print(sizes[path], path)
print(f'{len(pages)} páginas com referência direta a data')
for page in sorted(pages):
    print(page)
print('Referências entre módulos (* indica sentido inverso também presente)')
for (a, b), count in edges.most_common():
    print(a, '->', b, count, '*' if edges[b, a] else '')
