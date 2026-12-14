-- Create these only in a NEW project schema. pipeline.py supplies the inserts.
CREATE TABLE customers (
  customer INT PRIMARY KEY, buyer INT NOT NULL, state_code CHAR(2) NOT NULL
);
CREATE TABLE orders (
  ord INT PRIMARY KEY, customer INT NOT NULL, status_code VARCHAR(20) NOT NULL,
  purchased DATETIME NOT NULL, arrived DATE, promised DATE,
  FOREIGN KEY (customer) REFERENCES customers(customer)
);
CREATE TABLE products (product INT PRIMARY KEY, category_pt VARCHAR(100));
CREATE TABLE translation (category_pt VARCHAR(100) PRIMARY KEY, category_en VARCHAR(100) NOT NULL);
CREATE TABLE order_items (
  ord INT, line_no INT, product INT NOT NULL, price_cents INT NOT NULL CHECK(price_cents>=0),
  freight_cents INT NOT NULL CHECK(freight_cents>=0), PRIMARY KEY(ord,line_no),
  FOREIGN KEY (ord) REFERENCES orders(ord), FOREIGN KEY (product) REFERENCES products(product)
);
CREATE TABLE order_payments (
  ord INT, payment_no INT, paid_cents INT NOT NULL CHECK(paid_cents>=0),
  PRIMARY KEY(ord,payment_no), FOREIGN KEY (ord) REFERENCES orders(ord)
);
CREATE TABLE order_reviews (
  ord INT NOT NULL, rating INT NOT NULL CHECK(rating BETWEEN 1 AND 5),
  answered DATETIME, review_key INT NOT NULL, FOREIGN KEY (ord) REFERENCES orders(ord)
);
-- The end date is inclusive. Keep calendar boundaries aligned with the analysis.
CREATE TABLE settings (start_day DATE, end_day DATE, PRIMARY KEY(start_day));
INSERT INTO settings VALUES ('2017-01-01','2018-07-31');
CREATE TABLE calendar (month_key CHAR(7) PRIMARY KEY, month_index INT UNIQUE,
  quarter_key CHAR(7), full_quarter INT);

-- Federal Reserve H.10 via FRED EXBZUS https://fred.stlouisfed.org/data/EXBZUS
-- Monthly BRL per USD stored as ten-thousandths. Raw money stays in BRL cents.
CREATE TABLE fx_monthly (month_key CHAR(7) PRIMARY KEY, brl_per_usd_1e4 INT NOT NULL CHECK(brl_per_usd_1e4>0));
INSERT INTO fx_monthly VALUES
('2017-01',31901),
('2017-02',31057),
('2017-03',31275),
('2017-04',31390),
('2017-05',32043),
('2017-06',32954),
('2017-07',31994),
('2017-08',31478),
('2017-09',31325),
('2017-10',31923),
('2017-11',32629),
('2017-12',32950),
('2018-01',32115),
('2018-02',32507),
('2018-03',32790),
('2018-04',34089),
('2018-05',36316),
('2018-06',37710),
('2018-07',38221);
