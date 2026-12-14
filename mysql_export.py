"""Read the MySQL views after the Workbench load, reconcile and export aggregates."""
import argparse
import csv
from decimal import Decimal
from getpass import getpass
import json
import math
from pathlib import Path
from pipeline import ROOT, REPORTS


def main():
    import mysql.connector
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--user',required=True)
    parser.add_argument('--schema',default='olist_retention_usd')
    parser.add_argument('--port',type=int,default=3306)
    args=parser.parse_args()
    reference=json.loads((ROOT/'build/reports.json').read_text(encoding='utf8'))
    db=mysql.connector.connect(user=args.user,password=getpass('Local MySQL password: '),
        host='127.0.0.1',port=args.port,database=args.schema)
    data={}
    try:
        cur=db.cursor(dictionary=True)
        for name,ordering in REPORTS.items():
            cur.execute('SELECT * FROM v_'+name+' ORDER BY '+ordering)
            report=[{k:float(v) if isinstance(v,Decimal) else v for k,v in row.items()} for row in cur]
            expected=reference[name]
            if len(report)!=len(expected):
                raise ValueError(name+' row count mismatch')
            for a,b in zip(report,expected):
                for key,v in b.items():
                    # MySQL DECIMAL and SQLite floating-point rounding can differ by one last unit.
                    tol=.011 if key.endswith('_usd') or key=='days_to_delivery' else .0011 if key=='stars' else .11 if key in ('avg_recency_days','mean_days_to_second') else .00001
                    if a[key]!=v and not (isinstance(v,(int,float)) and isinstance(a[key],(int,float)) and math.isclose(a[key],v,abs_tol=tol)):
                        raise ValueError(f'{name} {key}: {a[key]} differs from {v}')
            data[name]=report
            print(name,'OK')
    finally:
        db.close()
    out=ROOT/'build'/'mysql'
    out.mkdir(parents=True,exist_ok=True)
    for key,report in data.items():
        with (out/(key+'.csv')).open('w',encoding='utf8',newline='') as f:
            writer=csv.DictWriter(f,fieldnames=list(report[0]))
            writer.writeheader()
            writer.writerows(report)
    (out/'reports.json').write_text(json.dumps(data,indent=2),encoding='utf8')
    (out/'Dashboard.html').write_text((ROOT/'dashboard.html.in').read_text(encoding='utf8').replace('__DATA__',json.dumps(data)),encoding='utf8')


if __name__=='__main__':
    main()
