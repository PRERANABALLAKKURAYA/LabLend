"""Creates the lablend database by running the SQL files in sql/ in order.
Handles DELIMITER lines, so triggers and procedures load correctly.

    python setup_db.py
"""
import glob, os, sys
import mysql.connector
import config


def statements(text):
    """Split a SQL script into statements, honouring DELIMITER commands."""
    delim, buf = ";", []
    for line in text.splitlines():
        s = line.strip()
        if s.upper().startswith("DELIMITER "):
            delim = s.split(None, 1)[1].strip()
            continue
        if not buf and (not s or s.startswith("--")):
            continue
        buf.append(line)
        joined = "\n".join(buf).rstrip()
        if joined.endswith(delim):
            yield joined[: -len(delim)].strip()
            buf = []
    tail = "\n".join(buf).strip()
    if tail:
        yield tail


def main():
    try:
        conn = mysql.connector.connect(host=config.DB_HOST, port=config.DB_PORT,
                                       user=config.DB_USER, password=config.DB_PASSWORD,
                                       autocommit=True)
    except mysql.connector.Error as e:
        if e.errno == 1045:
            raise SystemExit(
                "MySQL rejected the credentials for "
                f"{config.DB_USER}@{config.DB_HOST}. Set LABLEND_DB_PASSWORD to "
                "your MySQL password in this terminal and try again."
            ) from e
        raise
    cur = conn.cursor()
    base = os.path.join(os.path.dirname(os.path.abspath(__file__)), "sql")
    for path in sorted(glob.glob(os.path.join(base, "0[1-5]_*.sql"))):
        n = 0
        with open(path, encoding="utf-8") as f:
            for stmt in statements(f.read()):
                try:
                    cur.execute(stmt)
                    while cur.nextset():
                        pass
                    n += 1
                except mysql.connector.Error as e:
                    print(f"\nERROR in {os.path.basename(path)}:\n{stmt[:300]}\n-> {e}")
                    sys.exit(1)
        print(f"ok  {os.path.basename(path):28s} ({n} statements)")
    print("\nDatabase 'lablend' is ready. Now run:  python app.py")


if __name__ == "__main__":
    main()
