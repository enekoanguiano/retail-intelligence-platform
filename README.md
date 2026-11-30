# Retail Intelligence Platform

An end-to-end data project built on the public **Olist Brazilian E-Commerce** dataset: from nine raw CSV files to a clean, validated **MySQL relational database** ready for analysis.

**Status:** data cleaning, database design, loading and validation are done. Analysis and dashboards are planned (see [Roadmap](#roadmap)).

## What this project shows

- **Data cleaning with pandas:** duplicates, missing values and referential integrity, with every decision explained in the notebook.
- **Relational database design:** 9 tables, primary keys (including composite ones), 11 foreign keys and appropriate data types.
- **Python → MySQL loading** with SQLAlchemy, in a single transaction (all or nothing) and safe to re-run.
- **Data validation in SQL:** row counts, foreign keys, expected NULLs and join checks.

## The dataset

[Olist Brazilian E-Commerce](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle): about 100,000 orders placed between 2016 and 2018 on Brazilian marketplaces, split into nine CSV files (orders, items, payments, reviews, customers, sellers, products, geolocation and a category translation table).

The raw data is **not included** in this repository. Download it from Kaggle and place the nine CSV files in `data/raw/`.

## Data cleaning

Done in [`notebooks/data_exploration_and_cleaning.ipynb`](notebooks/data_exploration_and_cleaning.ipynb). The raw files are never modified: the notebook cleans copies and saves them in `data/processed/`.

| Table | What was found | What was done |
|---|---|---|
| `geolocation` | About a million rows, over 260,000 exact duplicates, and many rows per zip prefix with slightly different coordinates | Removed duplicates, normalised city names (lowercase, no accents) and kept **one row per zip prefix** with the average position |
| `order_reviews` | Empty comments are optional, not errors; 551 order ids appear more than once | Kept reviews without a comment (added `has_comment`) and kept the **latest review per order** |
| `orders` | 4,908 missing values, all dates that depend on the order status (a shipped order has no delivery date yet) | Kept them: they carry information. Flagged the few delivered orders without a delivery date |
| `products` | 610 products without a category, yet present in 1,603 order lines | Labelled them `unknown` instead of deleting them, and added the missing English translations |

## Database design

![ER diagram](docs/er_diagram.png)

- `orders` is the central table. `order_items`, `order_payments` and `order_reviews` reference it.
- `order_items` has a composite primary key (`order_id`, `order_item_id`) and so does `order_payments` (`order_id`, `payment_sequential`).
- `review_id` is **not unique** in the data, so the primary key of `order_reviews` is `order_id` and `review_id` only gets an index.
- Some customers and sellers have a zip prefix that does not exist in `geolocation`. Those prefixes are added **without coordinates** so every foreign key is valid.
- Character set `utf8mb4`, engine InnoDB.

## Project structure

```text
retail-intelligence-platform/
├── data/
│   ├── raw/                    # original CSV files (not in Git)
│   └── processed/              # cleaned CSV files (not in Git)
├── notebooks/
│   └── data_exploration_and_cleaning.ipynb
├── database/
│   ├── schema/create_tables.sql        # creates the 9 tables
│   ├── load/load_data.py               # loads the clean CSV files into MySQL
│   └── queries/data_validation.sql     # checks that the load is correct
├── docs/er_diagram.png         # entity-relationship diagram
├── .env.example                # connection settings (template)
└── requirements.txt
```

## How to run it

**Requirements:** Python 3.11+, MySQL 8.0 and the Olist CSV files.

1. **Install the dependencies**

   ```bash
   pip install -r requirements.txt
   ```

2. **Add the data.** Put the nine Olist CSV files in `data/raw/`.

3. **Clean the data.** Run all the cells of `notebooks/data_exploration_and_cleaning.ipynb`. It writes the clean files to `data/processed/`.

4. **Create the database and a user** (as an administrator in MySQL):

   ```sql
   CREATE DATABASE olist CHARACTER SET utf8mb4;
   CREATE USER 'olist_user'@'%' IDENTIFIED BY 'choose_a_password';
   GRANT ALL PRIVILEGES ON olist.* TO 'olist_user'@'%';
   ```

5. **Configure the connection.** Copy `.env.example` to `.env` and fill in your password. The `.env` file is ignored by Git and must never be committed.

6. **Create the tables.** Run `database/schema/create_tables.sql` in MySQL. It **drops and recreates** the tables, so run it only when you want to start from scratch.

7. **Load the data**

   ```bash
   python database/load/load_data.py
   ```

   The script empties the tables and refills them in one transaction, so it can be run again safely.

8. **Validate the load.** Run `database/queries/data_validation.sql`. Expected results:
   - 11 foreign keys listed.
   - In `orders`: 160 orders without approval date, 1,783 without carrier date and 2,965 without delivery date (these are expected NULLs).
   - Joining `order_items` with `orders`, `products` and `sellers` returns **112,650 rows**, the same as `order_items`, so no rows are lost or duplicated.
   - A monthly sales query as a first business check.

## Tech stack

Python · pandas · SQLAlchemy · PyMySQL · python-dotenv · MySQL 8 · Jupyter · seaborn / matplotlib

## Roadmap

- [ ] Business analysis in SQL (sales, delivery times, customer satisfaction)
- [ ] Dashboard
- [ ] Data ingestion pipeline (`ingestion/`)
- [ ] Reusable code and tests (`src/`, `tests/`)

## Author

Eneko Anguiano
