import os
from sqlalchemy.orm import Session
from db_models import User
from security import hash_password


def seed_admin(db: Session):
    email = os.environ.get("ADMIN_EMAIL", "admin@aol.com")
    password = os.environ.get("ADMIN_PASSWORD", "password")

    existing = db.query(User).filter(User.email == email).first()
    if existing:
        return

    admin = User(
        email=email,
        password_hash=hash_password(password),
        display_name="Admin",
        role="admin",
        is_active=True,
    )
    db.add(admin)
    db.commit()
    print(f"Seeded admin user: {email}")
