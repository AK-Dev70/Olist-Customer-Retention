"""Portable validation, report export and standalone MySQL Workbench build."""
import csv
import io
import json
from datetime import date
from pathlib import Path
import argparse
import re
import sqlite3
import zipfile
from prepare import ROOT, SPEC

TABLES = ['customers','orders','products','translation','order_items','order_payments','order_reviews']
REPORTS = dict(sensitivity='eligible',summary='buyers',monthly='month_key',quarterly='quarter_key',segments='buyers DESC',
               frequency='purchases',cohorts='cohort,month_age',delivery='service',states='sales_usd DESC,state_code',
               categories='sales_usd DESC,category',value='ticket_band',state_service='state_code,service',
               quality='severity,test_name',coverage='scope_group')
INTEGER = set('customer buyer ord product review_key line_no payment_no rating price_cents freight_cents paid_cents'.split())


def sql(n):
    return next((ROOT/'sql').glob(f'{n:02d}_*.sql')).read_text(encoding='utf8')


def datediff(a,b):
    if a and b:
        return (date.fromisoformat(a[:10])-date.fromisoformat(b[:10])).days


def calendar(start, end):
    first, last = date.fromisoformat(start), date.fromisoformat(end)
    begin = first.year*12+first.month-1
    finish = last.year*12+last.month-1
    for i in range(begin,finish+1):
        year,m = divmod(i,12)
        qstart = i-i%3
        yield (f'{year}-{m+1:02d}',i-begin,f'{year}-Q{m//3+1}',int(begin<=qstart and qstart+2<=finish))


def rows(archive, table):
    cols=SPEC[table][1].split()
    with io.TextIOWrapper(archive.open(table+'.csv'),encoding='utf-8-sig',newline='') as data:
        reader=csv.reader(data)
        if next(reader)!=cols:
            raise ValueError('Unexpected columns in '+table)
        for row in reader:
            if len(row)!=len(cols):
                raise ValueError('Wrong number of columns in '+table)
            yield tuple(None if not v else int(v) if k in INTEGER else v for k,v in zip(cols,row))


def literal(value):
    if value is None:
        return 'NULL'
    if isinstance(value,int):
        return str(value)
    # Only the projected source vocabulary is permitted in the standalone build.
    if not re.fullmatch('[a-zA-Z0-9_ :.-]+',value):
        raise ValueError('Unexpected characters in projected data')
    return "'"+value+"'"


def insert(db, file, table, data):
    from itertools import islice
    n=0
    while batch:=list(islice(data,1000)):
        prefix='INSERT INTO '+table+' VALUES '
        db.executemany(prefix+'('+','.join(['?']*len(batch[0]))+')',batch)
        if file:
            file.write(prefix+',\n'.join('('+','.join(map(literal,row))+')' for row in batch)+';\n')
        n+=len(batch)
    return n


def load(db, path, mysql=None, schema='olist_retention_usd'):
    db.execute('PRAGMA foreign_keys=ON')
    db.create_function('DATEDIFF',2,datediff,deterministic=True)
    if not re.fullmatch('[A-Za-z][A-Za-z0-9_]{0,47}',schema):
        raise ValueError('Use a short database name with letters, digits and underscores')
    if mysql:
        mysql.write(f'-- Use a new schema. Stop execution on any error.\nCREATE DATABASE `{schema}` CHARACTER SET utf8mb4;\nUSE `{schema}`;\n'+sql(1)+'\nSTART TRANSACTION;\n')
    db.executescript(sql(1))
    db.create_function('FLOOR',1,__import__('math').floor,deterministic=True)
    insert(db,mysql,'calendar',calendar(*db.execute('SELECT * FROM settings').fetchone()))
    with zipfile.ZipFile(path) as archive:
        counts=json.loads(archive.read('counts.json'))
        for table in TABLES:
            n=insert(db,mysql,table,rows(archive,table))
            if not n or n!=counts[table]:
                raise ValueError('Record count failed for '+table)
            print(f'{table:22} {n:>8,}')
    db.commit()
    if mysql:
        mysql.write('COMMIT;\n')
    for i in (2,3,4):
        db.executescript(sql(i))
        if mysql:
            mysql.write(sql(i)+'\n')
    if mysql:
        mysql.write(sql(5)+'\nSELECT * FROM v_summary;\nSELECT * FROM v_quality;\n')


def reports(db):
    db.row_factory=sqlite3.Row
    data={k:[dict(r) for r in db.execute('SELECT * FROM v_'+k+' ORDER BY '+v)] for k,v in REPORTS.items()}
    for q in data['quality']:
        if q['severity']=='error' and q['exceptions']!=0:
            raise ValueError(q)
    s=data['summary'][0]
    if not s['buyers']:
        raise ValueError('Empty study window')
    for table in ('states','segments','categories','frequency','monthly','state_service'):
        if abs(sum(r['sales_usd'] for r in data[table])-s['sales_usd'])>.005:
            raise ValueError(table+' does not reconcile to sales')
    if sum(r['order_count'] for r in data['coverage'])!=db.execute('SELECT COUNT(*) FROM orders').fetchone()[0]:
        raise ValueError('Order coverage mismatch')
    return data


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input',type=Path,default=ROOT/'data/olist.zip')
    parser.add_argument('--schema',default='olist_retention_usd')
    parser.add_argument('--mysql',action='store_true',help='Also generate a standalone SQL script for a NEW MySQL schema')
    parser.add_argument('--out',type=Path,default=ROOT/'build')
    args=parser.parse_args()
    if not args.input.exists():
        parser.error('Missing input. See README for prepare.py and --input data/rebuilt.zip')
    out=args.out
    out.mkdir(parents=True,exist_ok=True)
    from tempfile import TemporaryDirectory
    from contextlib import closing, nullcontext
    with TemporaryDirectory(dir=out) as temp:
        stage=Path(temp)
        with closing(sqlite3.connect(stage/'retention.db')) as db:
            with ((stage/'workbench.sql').open('w',encoding='utf8') if args.mysql else nullcontext()) as f:
                load(db,args.input,f,args.schema)
            data=reports(db)
        for key,report in data.items():
            if not report:
                raise ValueError('No output for '+key)
            with (stage/(key+'.csv')).open('w',encoding='utf8',newline='') as f:
                writer=csv.DictWriter(f,fieldnames=list(report[0]))
                writer.writeheader()
                writer.writerows(report)
        (stage/'reports.json').write_text(json.dumps(data,indent=2,allow_nan=False),encoding='utf8')
        template=ROOT/'dashboard.html.in'
        if template.exists():
            (stage/'Dashboard.html').write_text(template.read_text(encoding='utf8').replace('__DATA__',json.dumps(data)),encoding='utf8')
        for file in stage.iterdir():
            file.replace(out/file.name)
    print('Validation passed.',data['summary'][0])
    print('Saved to',out)


if __name__=='__main__':
    main()
