import os

DB_HOST = "localhost"
DB_PORT = 3306
DB_USER = "root"
DB_PASSWORD = os.environ.get("LABLEND_DB_PASSWORD", "")
DB_NAME = "lablend"