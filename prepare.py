"""Create the portable, privacy-minimised input from the public Olist files."""
import csv
import gzip
import hashlib
import io
import json
import sys
import zipfile
from contextlib import contextmanager
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SPEC = {
    'customers': ('customer_id customer_unique_id customer_state', 'customer buyer state_code'),
    'orders': ('order_id customer_id order_status order_purchase_timestamp order_delivered_customer_date order_estimated_delivery_date', 'ord customer status_code purchased arrived promised'),
    'order_items': ('order_id order_item_id product_id price freight_value', 'ord line_no product price_cents freight_cents'),
    'order_payments': ('order_id payment_sequential payment_value', 'ord payment_no paid_cents'),
    'order_reviews': ('order_id review_score review_answer_timestamp review_id', 'ord rating answered review_key'),
    'products': ('product_id product_category_name', 'product category_pt'),
    'translation': ('product_category_name product_category_name_english', 'category_pt category_en')
}


@contextmanager
def source(path, name):
    if path.is_dir():
        f = path / name
        stream = f.open('rb') if f.exists() else gzip.open(str(f)+'.gz', 'rb')
        with io.TextIOWrapper(stream, encoding='utf-8-sig', newline='') as file:
            yield file
    else:
        with zipfile.ZipFile(path) as z:
            matches = [p for p in z.namelist() if Path(p).name == name]
            if len(matches) != 1:
                raise ValueError('Expected one '+name+' in your Kaggle ZIP')
            with io.TextIOWrapper(z.open(matches[0]), encoding='utf-8-sig', newline='') as file:
                yield file


def prepare(path, output):
    from decimal import Decimal
    from datetime import datetime
    import re
    codes = {k: {} for k in ('customer','buyer','ord','product','review_key')}
    counts = {}

    def convert(k, val):
        val = val.strip()
        if k in codes:
            if not val:
                raise ValueError('Missing identifier '+k)
            return codes[k].setdefault(val, len(codes[k])+1)
        if k.endswith('_cents'):
            cents = Decimal(val)*100
            if cents < 0 or cents != int(cents):
                raise ValueError(val)
            return int(cents)
        if k in ('rating','line_no','payment_no'):
            return int(val)
        if k in ('purchased','arrived','promised','answered'):
            if not val and k in ('arrived','promised','answered'):
                return ''
            moment = datetime.fromisoformat(val)
            return moment.date().isoformat() if k in ('arrived','promised') else moment.isoformat(' ')
        if not re.fullmatch('[A-Za-z0-9_ ]*', val) or (not val and k!='category_pt'):
            raise ValueError('Unexpected '+k+' value '+val)
        return val

    output.parent.mkdir(exist_ok=True, parents=True)
    tmp = output.with_suffix('.tmp')
    with zipfile.ZipFile(tmp, 'w', zipfile.ZIP_DEFLATED, compresslevel=7) as dest:
        for table,(src,cols) in SPEC.items():
            filename = ('olist_'+table+'_dataset.csv' if table!='translation'
                        else 'product_category_name_translation.csv')
            info = zipfile.ZipInfo(table+'.csv')
            info.compress_type = zipfile.ZIP_DEFLATED
            with source(path, filename) as file, io.TextIOWrapper(dest.open(info,'w'),encoding='utf8',newline='') as out:
                rows = csv.DictReader(file)
                writer = csv.writer(out,lineterminator='\n')
                writer.writerow(cols.split())
                counts[table] = 0
                for row in rows:
                    writer.writerow([convert(k,row[field]) for k,field in zip(cols.split(),src.split())])
                    counts[table] += 1
                print(table,counts[table])
        dest.writestr('counts.json', json.dumps(counts,sort_keys=True))
    tmp.replace(output)
    print('SHA256',hashlib.sha256(output.read_bytes()).hexdigest())


if __name__=='__main__':
    if len(sys.argv)!=2:
        sys.exit('Usage: python prepare.py <Kaggle ZIP or CSV directory>')
    prepare(Path(sys.argv[1]), ROOT/'data'/'rebuilt.zip')
