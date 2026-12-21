from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from check_architecture import inspect


class ArchitectureTest(unittest.TestCase):
    def setUp(self):
        directory = TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.lib = Path(directory.name)

    def write(self, name, declaration, lines):
        path = self.lib / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(declaration + '\n' * lines, encoding='utf-8')

    def test_page_thresholds_and_existing_debt(self):
        path = 'features/example/pages/sample_page.dart'
        for lines in (399, 400, 500, 501):
            with self.subTest(lines=lines):
                self.write(path, 'class SamplePage extends StatefulWidget {}', lines)
                errors, warnings = inspect(self.lib, {})
                self.assertEqual(bool(errors), lines > 500)
                self.assertEqual(any(path in warning for warning in warnings), 400 <= lines <= 500)
        self.assertFalse(inspect(self.lib, {path: 501})[0])
        self.write(path, 'class SamplePage extends StatefulWidget {}', 502)
        self.assertTrue(inspect(self.lib, {path: 501})[0])
        self.write(path, 'class SamplePage extends StatefulWidget {}', 500)
        self.assertIn('obsoleta', inspect(self.lib, {path: 501})[0][0])

    def test_excludes_facades_widgets_and_tests(self):
        self.write('features/demo/pages/facade_page.dart', "export 'other.dart';", 600)
        self.write('features/demo/widgets/card.dart', 'class Card extends StatelessWidget {}', 600)
        self.write('test/fixture_page.dart', 'class FixturePage extends StatefulWidget {}', 600)
        self.assertFalse(inspect(self.lib, {})[0])

    def test_blocks_new_dependencies_and_tracks_existing_debt(self):
        self.write('features/demo/domain/model.dart', "import '../data/store.dart';", 1)
        self.write('features/demo/wrong.dart', "import 'package:hive_ce/hive.dart';\nclass DemoPage extends StatelessWidget {}", 2)
        errors, warnings = inspect(self.lib, {})
        self.write('features/demo/pages/demo_page.dart',
                   "import 'package:meu_acervo/features/demo/data/store.dart';", 1)
        errors, warnings = inspect(self.lib, {})
        self.assertEqual(len(errors), 3)
        self.assertEqual(sum('store.dart' in error for error in errors), 2)
        self.assertTrue(any('hive.dart' in error for error in errors))
        self.assertFalse(inspect(self.lib, {}, errors)[0])
        self.write('features/demo/pages/demo_page.dart',
                   "import '../data/store.dart';", 1)
        self.assertFalse(inspect(self.lib, {}, errors)[0])
        for evidence in ('sufixo', 'camadas ausentes'):
            self.assertTrue(any(evidence in warning for warning in warnings))
