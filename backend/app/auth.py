"""Vérifie le token Firebase envoyé par l'app Flutter (Authorization: Bearer <idToken>)."""
import firebase_admin
from firebase_admin import auth as fb_auth
from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from .config import settings

_bearer = HTTPBearer(auto_error=False)
_initialized = False


def _init():
    global _initialized
    if not _initialized:
        firebase_admin.initialize_app()  # utilise GOOGLE_APPLICATION_CREDENTIALS
        _initialized = True


def current_user(cred: HTTPAuthorizationCredentials = Depends(_bearer)) -> dict:
    if settings.disable_auth:
        return {"uid": "dev-user"}
    if cred is None:
        raise HTTPException(401, "Token manquant")
    _init()
    try:
        return fb_auth.verify_id_token(cred.credentials)
    except Exception:
        raise HTTPException(401, "Token Firebase invalide")
