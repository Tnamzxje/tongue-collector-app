import argparse
import getpass

from sqlalchemy import select

from app.database import get_session_factory
from app.models import User
from app.services.auth_service import hash_password


def main() -> None:
    parser = argparse.ArgumentParser(description="Create a TongueCollect backend user.")
    parser.add_argument("--email", required=True)
    parser.add_argument("--role", choices=["collector", "admin"], default="collector")
    args = parser.parse_args()

    password = getpass.getpass("Password: ")
    if not password:
        raise SystemExit("Password cannot be empty.")

    session_factory = get_session_factory()
    with session_factory() as db:
        existing_user = db.scalar(select(User).where(User.email == args.email.lower()))
        if existing_user is not None:
            raise SystemExit("A user with this email already exists.")

        user = User(email=args.email.lower(), password_hash=hash_password(password), role=args.role)
        db.add(user)
        db.commit()

    print(f"Created {args.role} user: {args.email.lower()}")


if __name__ == "__main__":
    main()
