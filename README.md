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

---

## Génération hybride des leçons IA

Les modules utilisent maintenant deux niveaux de contenu :

- **Leçon commune** : le backend vérifie le cache Firestore dans
  `levels/{level}/units/{unitId}/modules/{moduleId}`. Si le contenu est absent,
  invalide ou d'une ancienne version, il lance sa génération et le partage entre
  les étudiants du même module.
- **Exercices personnalisés** : les exercices sont générés à partir de la leçon
  commune et du profil de compétences de l'étudiant. Ils sont enregistrés dans
  `users/{uid}/personalizedExercises/{jobId}` et ne modifient jamais la leçon commune.
- **Plan pédagogique d'unité** : un champ `curriculumPlan` sur le document de l'unité
  fournit le même thème, le même scénario et les mêmes personnages aux modules
  Grammar, Vocabulary, Listening et Speaking/Shadowing.
- **Préchargement** : l'ouverture d'une unité appelle `POST /generate-lesson/prefetch-unit`.
  Les leçons sont ensuite chargées à la demande et l'application suit leur état de génération.

### Configuration du backend

Dans `backend/`, copier `.env.example` vers `.env`, puis renseigner au minimum :

- `LLM_PROVIDER=gemini` (défaut) ou `groq`.
- `GEMINI_API_KEY` pour Gemini, ou `GROQ_API_KEY` et `GROQ_MODEL` pour Groq.
- `GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json` : chemin vers la clé de compte de service Firebase Admin. Le chemin est résolu depuis le dossier `backend/` même si le terminal est lancé ailleurs.
- Modèles Gemini par défaut : `gemini-3.8-flash` avec repli `gemini-3.1-flash-lite`.
- `DISABLE_AUTH=true` uniquement pour le développement local. En production, utiliser
  `DISABLE_AUTH=false` et conserver la vérification des jetons Firebase.

Le client Flutter doit aussi pointer vers l'URL du backend dans
`lib/core/constants.dart` (`kApiBaseUrl`).

### Cache et tâches en arrière-plan

La version du contenu est contrôlée par `LESSON_CONTENT_VERSION` (actuellement `3`).
Après une modification importante des prompts ou du format JSON, incrémenter cette
version pour invalider proprement les anciennes leçons partagées.

Les tâches sont actuellement exécutées avec les tâches d'arrière-plan FastAPI et leurs
états sont suivis dans Firestore. C'est adapté à une première mise en service avec un
backend toujours actif ; pour une production multi-instance ou nécessitant une file
durable, remplacer l'exécution en mémoire par Cloud Tasks, Celery ou une file équivalente.


### Pré-génération complète des leçons

Après avoir configuré Firebase Admin et le fournisseur IA dans `backend/.env`, depuis le dossier `backend/` :

```powershell
python scripts/pregenerate_lessons.py
```

Options :
- `python scripts/pregenerate_lessons.py --level A1` : un seul niveau.
- `python scripts/pregenerate_lessons.py --level A1 --unit <unit_id>` : une unité précise.
- `python scripts/pregenerate_lessons.py --force` : régénérer aussi les leçons déjà en cache.

Le script parcourt les modules Firestore existants et réutilise exactement le chemin de stockage partagé utilisé par l'application. Il ne crée pas de structure parallèle. Les exercices personnalisés restent générés séparément à la demande pour chaque étudiant.
