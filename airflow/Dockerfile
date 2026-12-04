FROM apache/airflow:2.10.5-python3.11
COPY ingestion/requirements.txt /tmp/req-ingestion.txt
COPY dbt/requirements.txt /tmp/req-dbt.txt
RUN python -m venv /home/airflow/venvs/ingestion \
 && PIP_USER=false /home/airflow/venvs/ingestion/bin/pip install -r /tmp/req-ingestion.txt \
 && python -m venv /home/airflow/venvs/dbt \
 && PIP_USER=false /home/airflow/venvs/dbt/bin/pip install -r /tmp/req-dbt.txt
