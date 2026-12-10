# Fluiinga  — Apprendre l'anglais avec l'IA et la gamification

Application d'apprentissage de l'anglais développée avec **Flutter** et **Firebase**, connectée à un backend **FastAPI** (LLM + RAG, Whisper, Azure AI Speech).

## Prérequis

- **Flutter SDK** et **Dart** installés (`flutter doctor` sans erreur)
- **Python 3.10+** et **FFmpeg** installés sur la machine
- **Android Studio / Émulateur Android** (ou **Google Chrome** pour le web)
- **Firebase** : projet configuré (`firebase_options.dart` côté app et `serviceAccountKey.json` côté backend)

---

## Arborescence

```text
Fluiinga/
├── lib/                              # Application Flutter
│   ├── main.dart                     # Initialisation Firebase + AuthGate (connexion → test de niveau → accueil)
│   ├── firebase_options.dart
│   ├── core/constants.dart           # URL de l'API, niveaux, XP
│   ├── theme/                        # Couleurs, dimensions, styles
│   ├── models/                       # UserProfile, Question, Lesson, Unit
│   ├── data/
│   │   ├── seed_content.dart         # Contenu pédagogique local (A1 → C1)
│   │   └── learning_units.dart       # 10 unités (2 par niveau A1 → C1), écoute, quiz et shadowing
│   ├── services/
│   │   ├── firestore_service.dart    # Profil, XP, série (streak), historique
│   │   ├── api_service.dart          # Appels FastAPI (token Firebase, réseau)
│   │   ├── audio_service.dart        # Micro, lecture audio, cache local
│   │   ├── notification_service.dart # Rappels quotidiens
│   │   ├── path_logic.dart           # Unités ouvertes / recommandées selon le niveau CECRL
│   │   └── shadowing_evaluator.dart  # Comparaison mot à mot de la prononciation
│   ├── screens/
│   │   ├── welcome / signup / login  # Authentification + création du profil Firestore
│   │   ├── placement_test_screen     # Test de positionnement CECRL
│   │   ├── home_shell + dashboard    # Navigation + statistiques en temps réel
│   │   ├── learning_path_screen      # Parcours selon le niveau CECRL
│   │   ├── lesson_screen             # Leçons + quiz + explication IA
│   │   ├── listening_screen          # Compréhension orale / remise en ordre des mots
│   │   ├── shadowing_screen          # Prononciation / shadowing (micro → API ou appareil)
│   │   ├── games_screen              # Mini-jeu Memory
│   │   └── profile_screen            # Badges, rappels, cache audio
│   └── widgets/app_button.dart
├── assets/
│   ├── images/
│   └── avatars/
├── backend/                          # API Python (FastAPI)
│   ├── app/
│   │   ├── main.py
│   │   ├── config.py, auth.py, schemas.py
│   │   ├── routers/                  # audio, feedback, placement
│   │   ├── services/                 # speech, pronunciation, llm, rag
│   │   └── data/grammar_rules/core_grammar.json
│   ├── requirements.txt
│   ├── Dockerfile
│   └── .env.example
└── firestore.rules

1. Lancer le backend (FastAPI)
Depuis la racine du projet :

cd backend
python -m venv .venv

Windows (PowerShell) :

.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
copy .env.example .env


uvicorn app.main:app --reload --host 0.0.0.0 --port 8000


2. Configurer Firebase
Dans la console Firebase :

Activer Authentication (méthode E-mail / Mot de passe).

Créer une base Cloud Firestore et publier firestore.rules.

Placer serviceAccountKey.json dans backend/ (ou pointer GOOGLE_APPLICATION_CREDENTIALS vers son chemin) et vérifier lib/firebase_options.dart.


3. Lancer l'application Flutter
flutter clean
flutter pub get
flutter devices

Émulateur Android

flutter run -d emulator-5554 

Navigateur Chrome (web)

flutter run -d chrome
