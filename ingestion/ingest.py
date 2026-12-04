"""Carga los CSV originales, sin limpiar, en la base olist_raw."""
import logging
import os
import sys
from pathlib import Path

import pandas as pd
from dotenv import load_dotenv
from sqlalchemy import URL, create_engine, inspect, text
from sqlalchemy.types import Text

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"

# archivo -> (tabla, columnas esperadas)
FILES = {
    "olist_customers_dataset.csv": ("customers", "customer_id customer_unique_id customer_zip_code_prefix customer_city customer_state"),
    "olist_geolocation_dataset.csv": ("geolocation", "geolocation_zip_code_prefix geolocation_lat geolocation_lng geolocation_city geolocation_state"),
    "olist_orders_dataset.csv": ("orders", "order_id customer_id order_status order_purchase_timestamp order_approved_at order_delivered_carrier_date order_delivered_customer_date order_estimated_delivery_date"),
    "olist_order_items_dataset.csv": ("order_items", "order_id order_item_id product_id seller_id shipping_limit_date price freight_value"),
    "olist_order_payments_dataset.csv": ("order_payments", "order_id payment_sequential payment_type payment_installments payment_value"),
    "olist_order_reviews_dataset.csv": ("order_reviews", "review_id order_id review_score review_comment_title review_comment_message review_creation_date review_answer_timestamp"),
    "olist_products_dataset.csv": ("products", "product_id product_category_name product_name_lenght product_description_lenght product_photos_qty product_weight_g product_length_cm product_height_cm product_width_cm"),
    "olist_sellers_dataset.csv": ("sellers", "seller_id seller_zip_code_prefix seller_city seller_state"),
    "product_category_name_translation.csv": ("category_translation", "product_category_name product_category_name_english"),
}

(ROOT / "logs").mkdir(exist_ok=True)
logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(message)s",
    handlers=[logging.StreamHandler(),
              logging.FileHandler(ROOT / "logs" / "ingestion.log", encoding="utf-8")],
)
log = logging.getLogger("ingestion")


def read_and_validate(filename, columns):
    path = RAW / filename
    if not path.exists():
        raise FileNotFoundError(f"Falta {filename}")
    df = pd.read_csv(path, dtype=str, encoding="utf-8-sig")
    expected = columns.split()
    if list(df.columns) != expected:
        raise ValueError(f"{filename}: columnas inesperadas {list(df.columns)}")
    if df.empty:
        raise ValueError(f"{filename}: vacío")
    if df[expected[0]].isna().any():
        raise ValueError(f"{filename}: nulos en {expected[0]}")
    log.info("%s validado: %d filas", filename, len(df))
    return df


def main():
    load_dotenv(ROOT / ".env")
    # Primero se valida todo: si algo falla, no se toca la base
    data = {table: read_and_validate(f, cols) for f, (table, cols) in FILES.items()}

    engine = create_engine(URL.create(
        "mysql+pymysql",
        username=os.environ["MYSQL_USER"],
        password=os.environ["MYSQL_PASSWORD"],
        host=os.environ["MYSQL_HOST"],
        port=int(os.environ["MYSQL_PORT"]),
        database=os.environ["MYSQL_RAW_DATABASE"],
        query={"charset": "utf8mb4"},
    ))

    # Crear las tablas que falten (todo como texto)
    for table, df in data.items():
        if not inspect(engine).has_table(table):
            df.head(0).to_sql(table, engine, index=False, dtype={c: Text() for c in df})

    # Una sola transacción: o entra todo o nada
    with engine.begin() as con:
        for table, df in data.items():
            con.execute(text(f"DELETE FROM {table}"))
            df.to_sql(table, con, if_exists="append", index=False,
                      chunksize=5000, method="multi")
            n = con.execute(text(f"SELECT COUNT(*) FROM {table}")).scalar()
            if n != len(df):
                raise ValueError(f"{table}: CSV {len(df)} y MySQL {n}")
            log.info("%s cargada: %d filas", table, n)


if __name__ == "__main__":
    try:
        main()
    except Exception:
        log.exception("La ingesta ha fallado")
        sys.exit(1)  # así Airflow marca la tarea como fallida