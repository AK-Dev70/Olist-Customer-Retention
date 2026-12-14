"""Check the saved XLSX package against the shipped report tables without Excel."""
import csv
from pathlib import Path
from xml.etree import ElementTree as ET
from zipfile import ZipFile
import unittest

OUT=Path(__file__).resolve().parents[1]/'outputs'
NS='{http://schemas.openxmlformats.org/spreadsheetml/2006/main}'


class ExcelSnapshot(unittest.TestCase):
    def test_pivots_and_links(self):
        with ZipFile(OUT/'Olist_Analysis.xlsx') as book:
            self.assertIsNone(book.testzip())
            files=book.namelist()
            self.assertEqual(len([n for n in files if n.startswith('xl/pivotTables/pivotTable')]),2)
            self.assertEqual(len([n for n in files if n.startswith('xl/drawings/charts/chart') or n.startswith('xl/charts/chart')]),1)
            for n in files:
                if n.endswith('.xml'):
                    root=ET.fromstring(book.read(n))
                    self.assertFalse(root.findall('.//'+NS+'c[@t="e"]'),n)
            def cell(i,addr):
                root=ET.fromstring(book.read(f'xl/worksheets/sheet{i}.xml'))
                return root.find('.//'+NS+'c[@r="'+addr+'"]')
            with (OUT/'summary.csv').open(encoding='utf8') as f:
                summary=next(csv.DictReader(f))
            for i,addr,k in [(1,'B8','sales_usd'),(1,'C8','order_count'),(11,'F36','order_count'),(11,'L36','sales_usd')]:
                self.assertAlmostEqual(float(cell(i,addr).findtext(NS+'v')),float(summary[k]),places=2)
            self.assertIn('XLOOKUP',cell(1,'E13').findtext(NS+'f'))
            self.assertEqual(cell(9,'I8').findtext(NS+'v'),'n.a.')
            self.assertEqual(cell(14,'D20').findtext(NS+'v'),'903')
