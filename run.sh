#!/bin/sh
# Linux/Mac helper:  ./run.sh   (Windows users: see README)
pip install -r requirements.txt && python setup_db.py && python app.py
