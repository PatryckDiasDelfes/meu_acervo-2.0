"""Check Flutter Page sizes and report architectural review candidates."""

import argparse
from collections import defaultdict
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
LIMIT = 500
WARNING = 400
DECLARATION = re.compile(
    r'^\s*class\s+\w+Page\s+extends\s+(?:StatelessWidget|StatefulWidget|'
    r'ConsumerWidget|ConsumerStatefulWidget|HookWidget)\b', re.M
)
DIRECTIVE = re.compile(r'^\s*(?:import|export)\s+[\'"]([^\'"]+)', re.M)
INFRASTRUCTURE = re.compile(
    r'^package:(?:http|hive(?:_ce)?(?:_flutter)?|supabase_flutter|'
    r'shared_preferences|drift|sqflite)/'
)


def inspect(lib, baseline):
    errors, warnings = [], []
    features = defaultdict(set)
    exceeded = set()
    for file in sorted((lib / 'features').rglob('*.dart')):
        path = file.relative_to(lib)
        source = file.read_text(encoding='utf-8')
        lines = len(source.splitlines())
        name = path.as_posix()
        layers = set(path.parts[2:-1])
        feature = path.parts[1]
        features[feature].update(layers & {'pages', 'widgets', 'controllers'})
        page = bool(DECLARATION.search(source))
        if page:
            if not file.name.endswith('_page.dart'):
                warnings.append(f'{name}: use o sufixo _page.dart')
            if lines > LIMIT:
                exceeded.add(name)
                message = f'{name}: {lines} linhas (limite {LIMIT})'
                if lines > baseline.get(name, LIMIT):
                    errors.append(message)
                else:
                    warnings.append(f'{message}, dívida registrada ({baseline[name]})')
            elif lines >= WARNING:
                warnings.append(f'{name}: {lines} linhas, planeje a divisão')
        for uri in DIRECTIVE.findall(source):
            if (page or 'domain' in layers) and INFRASTRUCTURE.match(uri):
                warnings.append(f'{name}: dependência de infraestrutura {uri}')
            if 'domain' in layers and (
                uri.startswith(('package:flutter/', 'package:material_ui/'))
                or set(uri.split('/')) & {'presentation', 'data', 'widgets', 'pages'}
            ):
                warnings.append(f'{name}: dependência do domínio para outra camada {uri}')
    for feature, layers in sorted(features.items()):
        missing = {'pages', 'widgets', 'controllers'} - layers
        if missing:
            warnings.append(f'{feature}: revisar camadas ausentes {", ".join(sorted(missing))}')
    for name in sorted(baseline.keys() - exceeded):
        errors.append(f'{name}: remova a exceção obsoleta')
    return errors, warnings


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--strict', action='store_true', help='Ignora as exceções transitórias')
    args = parser.parse_args()
    baseline = {} if args.strict else json.loads(
        Path(__file__).with_name('page_size_baseline.json').read_text()
    )
    errors, warnings = inspect(ROOT / 'apps/client/lib', baseline)
    for kind, messages in [('AVISO', warnings), ('ERRO', errors)]:
        for message in messages:
            print(f'{kind}: {message}')
    return bool(errors)


if __name__ == '__main__':
    raise SystemExit(main())
