"""Generates sql/06_queries.sql and docs/QUERIES.md from queries.py"""
from queries import QUERIES

sql = ["-- =====================================================================",
       "--  The 10 complex queries (generated from queries.py)",
       "-- =====================================================================",
       "USE lablend;", ""]
md = ["# The 10 complex SQL queries", ""]
for q in QUERIES:
    sql += [f"-- Q{q['id']}. {q['title']}  [{q['concept']}]", f"-- {q['question']}", q["sql"], ""]
    md += [f"## Q{q['id']}. {q['title']}", f"*{q['question']}*  ",
           f"**Tables:** {', '.join(q['tables'])}  |  **Concept:** {q['concept']}", "",
           "```sql", q["sql"], "```", "", "**How it works**", ""]
    md += [f"{i}. {s}" for i, s in enumerate(q["explain"], 1)] + [""]
open("sql/06_queries.sql", "w", encoding="utf-8").write("\n".join(sql))
open("docs/QUERIES.md", "w", encoding="utf-8").write("\n".join(md))
print("exported", len(QUERIES), "queries")
