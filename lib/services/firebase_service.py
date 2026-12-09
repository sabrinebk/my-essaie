
import os
import firebase_admin
from firebase_admin import credentials, firestore


def get_firestore_client():
    """
    Initialise Firebase Admin une seule fois et retourne Firestore.
    GOOGLE_APPLICATION_CREDENTIALS doit pointer vers le fichier
    de service account Firebase.
    """

    if not firebase_admin._apps:
        credentials_path = os.getenv("GOOGLE_APPLICATION_CREDENTIALS")

        if not credentials_path:
            raise RuntimeError(
                "GOOGLE_APPLICATION_CREDENTIALS n'est pas configurée."
            )

        if not os.path.isfile(credentials_path):
            raise RuntimeError(
                f"Fichier Firebase introuvable : {credentials_path}"
            )

        credential = credentials.Certificate(credentials_path)
        firebase_admin.initialize_app(credential)

    return firestore.client()


db = get_firestore_client()
