from datetime import timedelta
import logging

import pendulum
from airflow import DAG
from airflow.operators.bash import BashOperator

PY = "/home/airflow/venvs/ingestion/bin/python"
DBT = "/home/airflow/venvs/dbt/bin/dbt"


def alert(context):
    logging.error("Ha fallado la tarea %s", context["task_instance"].task_id)


with DAG(
    dag_id="olist_pipeline",
    start_date=pendulum.datetime(2026, 12, 1, tz="Europe/Madrid"),
    schedule="0 6 * * *",          # cada día a las 06:00
    catchup=False,                 # no recupera días pasados
    max_active_runs=1,
    default_args={
        "retries": 2,
        "retry_delay": timedelta(minutes=2),
        "execution_timeout": timedelta(minutes=30),
        "on_failure_callback": alert,
    },
) as dag:
    ingest = BashOperator(
        task_id="ingest_raw",
        bash_command=f"{PY} -P /opt/project/ingestion/ingest.py",
    )

    def dbt(task_id, args):
        return BashOperator(
            task_id=task_id,
            bash_command=f"{DBT} {args} --project-dir /opt/project/dbt",
        )

    staging = dbt("dbt_staging", "build --select staging")
    intermediate = dbt("dbt_intermediate", "build --select intermediate")
    marts = dbt("dbt_marts", "build --select marts")
    docs = dbt("dbt_docs", "docs generate")

    ingest >> staging >> intermediate >> marts >> docs
