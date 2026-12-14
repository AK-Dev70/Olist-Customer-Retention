"""Small deterministic cases and independent full-data checks."""
import collections
import csv
import io
import json
import sqlite3
import tempfile
import unittest
import zipfile
from pathlib import Path

from pipeline import ROOT, TABLES, SPEC, load, reports, rows, calendar, sql


def fixture(file):
    # Same real buyer, different order-specific customer IDs. Second order is on day 90.
    data={
        'customers':[(1,10,'SP'),(2,10,'SP'),(3,20,'RJ'),(4,30,'MG'),(5,40,'MG'),(6,50,'SP')],
        'orders':[(1,1,'delivered','2017-01-01 10:00:00','2017-01-06','2017-01-06'),
                  (2,2,'delivered','2017-04-01 10:00:00','2017-04-07','2017-04-06'),
                  (3,3,'delivered','2018-07-31 10:00:00',None,'2018-08-05'),
                  (4,4,'canceled','2017-05-01 10:00:00',None,None),
                  (5,5,'delivered','2018-08-01 00:00:00',None,None),
                  (6,6,'delivered','2017-02-01 00:00:00','2017-02-05','2017-02-06')],
        'products':[(1,'livros'),(2,None)],'translation':[('livros','books')],
        'order_items':[(1,1,1,4000,200),(1,2,2,3000,100),(2,1,1,5000,0),(3,1,1,7000,0),
                       (4,1,1,999,0),(5,1,1,999,0),(6,1,1,8000,0)],
        'order_payments':[(1,1,2100),(1,2,5200),(2,1,5000),(3,1,7000),(6,1,8000)],
        'order_reviews':[(1,1,'2017-01-07 01:00:00',1),(1,5,'2017-01-07 13:00:00',2),
                         (2,2,'2017-04-01 10:00:00',3)]
    }
    with zipfile.ZipFile(file,'w') as z:
        for name,records in data.items():
            stream=io.StringIO()
            w=csv.writer(stream)
            w.writerow(SPEC[name][1].split())
            w.writerows(records)
            z.writestr(name+'.csv',stream.getvalue())
        z.writestr('counts.json',json.dumps({k:len(v) for k,v in data.items()}))


class Cases(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.db=sqlite3.connect(':memory:')
        with tempfile.TemporaryDirectory() as t:
            p=Path(t)/'tiny.zip'
            fixture(p)
            load(cls.db,p)
        cls.d=reports(cls.db)

    @classmethod
    def tearDownClass(cls):
        cls.db.close()

    def test_join_grain(self):
        self.assertEqual(tuple(self.db.execute('SELECT raw_gmv,raw_paid,rating,units,service FROM fact_orders WHERE ord=1').fetchone()),
                         (7000,7300,5,2,'On time'))
        self.assertEqual(self.d['summary'][0]['sales_usd'],81.94)
        self.assertEqual(self.d['summary'][0]['order_count'],4)

    def test_purchase_month_rates(self):
        self.assertEqual(tuple(self.db.execute(
            'SELECT gmv,freight FROM fact_orders WHERE ord=1').fetchone()), (2194,94))
        self.assertEqual(self.db.execute('SELECT gmv FROM fact_orders WHERE ord=2').fetchone()[0],1593)

    def test_eligibility(self):
        s=self.d['summary'][0]
        self.assertEqual((s['buyers'],s['eligible_90'],s['returned_90']),(3,2,1))
        self.assertEqual(s['rate_90'],.5)
        self.assertEqual(self.d['sensitivity'][0]['later_buyers'],1)
        self.assertAlmostEqual(s['repeat_rate'],1/3)

    def test_sparse_months(self):
        self.assertEqual(self.d['monthly'][2]['mom'],-1)
        self.assertIsNone(self.d['monthly'][3]['mom'])
        self.assertEqual(len(self.d['quarterly']),6)
        self.assertEqual([r['active_buyers'] for r in self.d['cohorts'][:4]],[1,0,0,1])
        self.assertEqual(len([r for r in self.d['cohorts'] if r['cohort']=='2018-07']),1)

    def test_unknown_and_unrated(self):
        r=next(r for r in self.d['delivery'] if r['service']=='Unknown')
        self.assertIsNone(r['stars'])
        self.assertEqual(r['rated'],0)
        self.assertEqual(next(r['sales_usd'] for r in self.d['categories'] if r['category']=='Unclassified'),9.40)

    def test_value_and_bands(self):
        self.assertEqual(self.d['value'][0]['estimated_180_usd'],34.24)
        self.assertEqual(self.db.execute('SELECT m_score FROM profiles WHERE buyer=50').fetchone()[0],2)

    def test_bad_schema(self):
        with self.assertRaises(ValueError):
            load(self.db,'unused',schema='x; y')


@unittest.skipUnless((ROOT/'data/olist.zip').exists(),'Optional local snapshot not present')
class Source(unittest.TestCase):
    def test_recompute_directly(self):
        # No SQL joins. Reconcile using independent dictionaries in cents.
        with zipfile.ZipFile(ROOT/'data/olist.zip') as z:
            buyers={c:b for c,b,_ in rows(z,'customers')}
            orders={i:(buyers[c],dt[:10]) for i,c,status,dt,*rest in rows(z,'orders')
                    if status=='delivered' and '2017-01-01'<=dt[:10]<='2018-07-31'}
            cents=sum(price for i,_,_,price,_ in rows(z,'order_items') if i in orders)
            counts=collections.Counter(b for b,_ in orders.values())
            self.assertEqual((len(orders),len(counts),sum(n>1 for n in counts.values()),cents),
                             (89860,86960,2609,1234245049))
            self.assertEqual(json.loads(z.read('counts.json'))['orders'],99441)

    def test_full_database(self):
        with sqlite3.connect(':memory:') as db:
            load(db,ROOT/'data/olist.zip')
            data=reports(db)
            self.assertEqual(len(data['cohorts']),190)
            from decimal import Decimal, ROUND_HALF_UP
            rates={r[0]:Decimal(r[1])/10000 for r in db.execute('SELECT * FROM fx_monthly')}
            self.assertEqual(len(rates),19)
            raw=db.execute('SELECT SUBSTR(o.purchased,1,7),i.price_cents,i.freight_cents,u.price_cents,u.freight_cents '
                           'FROM v_scope o JOIN order_items i ON o.ord=i.ord '
                           'JOIN usd_items u ON u.ord=i.ord AND i.line_no=u.line_no')
            total=0
            for month,p,f,usd,shipping in raw:
                rate=rates[month]
                self.assertEqual(usd,int((Decimal(p)/rate).quantize(Decimal('1'),rounding=ROUND_HALF_UP)))
                self.assertEqual(shipping,int((Decimal(f)/rate).quantize(Decimal('1'),rounding=ROUND_HALF_UP)))
                total+=usd
            self.assertEqual(total,370314291)
            s=data['summary'][0]
            self.assertEqual((s['buyers'],s['order_count'],s['sales_usd'],s['eligible_90'],s['returned_90']),
                             (86960,89860,3703142.91,69149,1623))
            self.assertEqual(data['sensitivity'][0]['later_buyers'],903)
            self.assertGreater(db.execute('SELECT COUNT(*) FROM profiles WHERE second_day=0').fetchone()[0],0)
            self.assertEqual(sum(x['buyers'] for x in data['frequency']),s['buyers'])
            self.assertEqual(len(data['states']),27)


if __name__=='__main__':
    unittest.main()
