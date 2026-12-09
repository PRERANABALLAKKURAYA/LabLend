import os

DB_HOST = os.environ.get("LABLEND_DB_HOST", "localhost")
DB_PORT = int(os.environ.get("LABLEND_DB_PORT", "3306"))
DB_USER = os.environ.get("LABLEND_DB_USER", "root")
DB_PASSWORD = os.environ.get("LABLEND_DB_PASSWORD", "")
DB_NAME = os.environ.get("LABLEND_DB_NAME", "lablend")