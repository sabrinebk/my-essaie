"""Vérifie le token Firebase envoyé par l'app Flutter (Authorization: Bearer <idToken>)."""
from firebase_admin import auth as fb_auth
from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from .config import settings
from .services.firebase_admin import initialize_firebase

_bearer = HTTPBearer(auto_error=False)


def current_user(cred: HTTPAuthorizationCredentials = Depends(_bearer)) -> dict:
    if settings.disable_auth:
        return {"uid": "dev-user"}
    if cred is None:
        raise HTTPException(401, "Token manquant")
    try:
        initialize_firebase()
        return fb_auth.verify_id_token(cred.credentials)
    except HTTPException:
        raise
    except Exception:
        raise HTTPException(401, "Token Firebase invalide")
