"""Load the demo accounts so the app has something to show.

    python backend/seed_demo.py            # create or restore the demo accounts
    python backend/seed_demo.py --reset    # wipe the WHOLE database first (local only!)

Without --reset only the two demo accounts are touched, so it is safe to run
against a database with real users. Set DATABASE_URL to target Postgres.

Demo logins (password for both: demo1234):
    student@demo.app   - owns notes and subjects
    teacher@demo.app   - shares a note with the student
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from app import create_app, db  # noqa: E402
from app.demo import DEMO_PASSWORD, STUDENT_EMAIL, reset_demo_data  # noqa: E402

if __name__ == "__main__":
    app = create_app()
    with app.app_context():
        if "--reset" in sys.argv:
            db.drop_all()
            db.create_all()
        summary = reset_demo_data()
        print(f"Demo data ready: {summary['notes']} notes, {summary['subjects']} subjects.")
        print(f"Sign in as {STUDENT_EMAIL} / {DEMO_PASSWORD}")
