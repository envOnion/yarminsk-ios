import copy
import contextlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from decimal import Decimal

import menu


class CatalogTests(unittest.TestCase):
    def setUp(self):
        self.ref = json.loads(menu.REFERENCE.read_text())
        self.allowed = json.loads((menu.REFERENCE.parent / 'approved.json').read_text())
        self.app = json.loads(menu.APP.read_text())

    def build(self):
        return menu.compile_menu(self.ref, self.allowed)

    def test_exact_export_and_all_variants_independently(self):
        self.assertEqual(self.app, self.build())
        expected, actual = [], []
        for g in self.ref['groups']:
            for x in g['items']:
                if x['productId'] == 'item-832397398-4':
                    continue
                for size, price in x['variants']:
                    expected.append((g['name'], x['name'], x['description'], x.get('details', ''),
                                     size or x['amount'], Decimal(price.replace(',', '.')) * 100))
        ids = set()
        for g in self.app['categories']:
            for x in g['items']:
                for v in x['variants']:
                    self.assertNotIn(v['id'], ids)
                    ids.add(v['id'])
                    actual.append((g['title'], x['name'], x['description'], x['details'], v['size'], v['priceKopecks']))
        self.assertCountEqual(expected, actual)
        self.assertEqual(len(ids), 123)

    def group(self, name):
        return next(g for g in self.ref['groups'] if g['id'] == name)

    def test_stable_ids_on_price_order_and_unit_change(self):
        x = self.group('tea-2')['items'][0]
        x['variants'] = [['1000 мл', '25,50'], ['500 мл', '14']]
        tea = next(g for g in self.build()['categories'] if g['id'] == 'tea')['items'][0]
        self.assertEqual(tea['variants'][0]['id'], x['productId'] + '/ml-1000')
        self.assertEqual(tea['variants'][0]['priceKopecks'], 2550)

    def test_rejects_restricted_text_even_in_approved_breakfast(self):
        x = self.group('breakfast-0')['items'][0]
        for text in ['кальян', 'табак', 'вино', 'ликёр', 'акция', '14 BYN', 'алкогольный напиток']:
            x['details'] = text
            with self.assertRaises(ValueError):
                self.build()

    def test_rejects_unreviewed_promo_duplicate_and_missing_data(self):
        original = copy.deepcopy(self.ref)
        for changes in [dict(oldPrice='20'), dict(variants=[]), dict(variants=[['', '14']]), dict(variants=[['1 л', '0']]),
                        dict(variants=[['1 л', '12.123']]), dict(name='Новинка'),
                        dict(variants=[['1 л', '25'], ['1000 мл', '26']])]:
            self.ref = copy.deepcopy(original)
            self.group('tea-2')['items'][0].update(changes)
            with self.assertRaises(ValueError):
                self.build()
        self.ref = original
        self.group('tea-2')['items'].pop()
        with self.assertRaises(ValueError):
            self.build()
        self.ref['groups'] = []
        with self.assertRaises(ValueError):
            self.build()

    def test_only_exact_breakfast_exception(self):
        x = self.group('breakfast-0')['items'][1]
        x['name'] = menu.SPECIAL[1]
        self.allowed[x['productId']][1] = x['name']
        with self.assertRaises(ValueError):
            self.build()
        x['name'] += ' 2'
        self.allowed[x['productId']][1] = x['name']
        with self.assertRaises(ValueError):
            self.build()

    def test_wrong_venue_and_invalid_schedule(self):
        self.ref['address'] = 'Другой адрес'
        with self.assertRaises(ValueError):
            self.build()
        with self.assertRaises(ValueError):
            menu.schedule(dict(weekday=['12:00', '25:00'], weekend=None))
        with self.assertRaises(ValueError):
            menu.extract(b'<html></html>', '2026-12-09')

    def test_review_and_failed_write_preserve_previous_file(self):
        from unittest.mock import patch
        with tempfile.TemporaryDirectory() as folder, contextlib.redirect_stdout(io.StringIO()):
            path = Path(folder) / 'menu.json'
            old = menu.dump(self.app)
            path.write_text(old)
            candidate = self.build()
            candidate['updatedAt'] = '2026-12-10'
            menu.update(path, candidate)
            for bad in [dict(candidate, categories=[]), dict(candidate, updatedAt='2000-01-01')]:
                with self.assertRaises(ValueError):
                    menu.update(path, bad, 'stale')
            with self.assertRaises(ValueError):
                menu.update(path, candidate, 'stale')
            token = menu.sha((old + '\0' + menu.dump(candidate)).encode())
            with patch('menu.os.replace', side_effect=OSError), self.assertRaises(OSError):
                menu.update(path, candidate, token)
            self.assertEqual(path.read_text(), old)
            menu.update(path, candidate, token)
            self.assertEqual(json.loads(path.read_text()), candidate)


if __name__ == '__main__':
    unittest.main()
