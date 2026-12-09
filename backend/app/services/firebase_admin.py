"""Firebase Admin initialization shared by authentication and Firestore services."""
from pathlib import Path

import firebase_admin
from firebase_admin import credentials

from ..config import settings


def initialize_firebase():
    """Initialize the Admin SDK using the service-account path from backend/.env.

    On managed Google Cloud runtimes, an empty path deliberately falls back to
    Application Default Credentials.
    """
    try:
        return firebase_admin.get_app()
    except ValueError:
        pass

    configured_path = settings.google_application_credentials.strip()
    if configured_path:
        path = Path(configured_path).expanduser()
        if not path.is_absolute():
            # Resolve relative paths from the backend directory, not the shell CWD.
            path = Path(__file__).resolve().parents[2] / path
        if not path.is_file():
            raise RuntimeError(
                "Firebase service-account file not found. Set "
                "GOOGLE_APPLICATION_CREDENTIALS in backend/.env to the path "
                "of your Firebase Admin service-account JSON file."
            )
        return firebase_admin.initialize_app(credentials.Certificate(str(path)))

    try:
        return firebase_admin.initialize_app()
    except Exception as exc:
        raise RuntimeError(
            "Firebase Admin credentials are missing. For local development, "
            "download a Firebase Admin service-account JSON file and set "
            "GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json in backend/.env. "
            "On Google Cloud, configure Application Default Credentials."
        ) from exc
