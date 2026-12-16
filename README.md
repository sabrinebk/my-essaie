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

## Démarrage du projet en local (Windows / PowerShell)

Ouvre **deux terminaux** dans VS Code : un pour le backend FastAPI et un pour l'application Flutter. Les commandes ci-dessous sont à exécuter depuis la racine du dépôt, sauf indication contraire.

### 1. Configuration Firebase (à faire une seule fois)

Dans la console Firebase du projet :

1. Active **Authentication → E-mail / Mot de passe**.
2. Crée/active **Cloud Firestore** et publie les règles du dépôt avec `firestore.rules`.
3. Télécharge une clé de compte de service Firebase Admin depuis **Paramètres du projet → Comptes de service**.
4. Place le fichier téléchargé dans `backend/serviceAccountKey.json`. Ne le publie jamais sur GitHub.
5. Vérifie que `lib/firebase_options.dart` correspond au projet Firebase utilisé.

### 2. Préparer et démarrer le backend FastAPI

Dans le premier terminal PowerShell :

```powershell
cd backend
py -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
pip install -r requirements.txt
Copy-Item .env.example .env
```

Ouvre ensuite `backend/.env` et renseigne les valeurs nécessaires :

- `GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json` (clé Firebase Admin placée dans `backend/`).
- `GEMINI_API_KEY=...` pour utiliser Gemini, ou configure `LLM_PROVIDER=groq` et `GROQ_API_KEY=...` pour Groq.
- Les clés Azure Speech sont facultatives si tu n'utilises pas les fonctions Azure correspondantes.
- `DISABLE_AUTH=true` est réservé au développement local. En production, utilise `false`.

Démarre l'API depuis le dossier `backend/` :

```powershell
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Vérifie le backend dans le navigateur :

- Santé de l'API : http://localhost:8000/health
- Documentation interactive : http://localhost:8000/docs

Laisse ce terminal ouvert pendant l'utilisation de l'application.

### 3. Installer les dépendances Flutter

Dans un **deuxième terminal**, retourne à la racine du dépôt (le dossier qui contient `pubspec.yaml`) :

```powershell
cd ..
flutter doctor
flutter pub get
```

### 4. Préparer SQLite pour Flutter Web (une seule fois, puis après une mise à jour du paquet)

Cette étape génère les fichiers Web nécessaires à SQLite : `web/sqlite3.wasm` et `web/sqflite_sw.js`.

Depuis la racine du projet :

```powershell
dart run sqflite_common_ffi_web:setup
```

**Important :** cette commande est nécessaire pour lancer la version Web avec le carnet personnel de vocabulaire SQLite. Si le paquet SQLite Web est mis à jour, relance-la. Garde le même port Web entre les lancements pour retrouver la même base locale dans le navigateur.

### 5. Lancer l'application Flutter

Affiche d'abord les appareils disponibles :

```powershell
flutter devices
```

**Sur Chrome (Web)** — utilise un port fixe :

```powershell
flutter run -d chrome --web-port 8080
```

**Sur un émulateur Android** — démarre l'émulateur depuis Android Studio, puis remplace l'identifiant par celui affiché par `flutter devices` :

```powershell
flutter run -d emulator-5554
```

L'émulateur Android utilise automatiquement `http://10.0.2.2:8000` pour joindre le backend exécuté sur le PC.

**Sur un téléphone Android physique** — le téléphone et le PC doivent être sur le même réseau Wi-Fi. Remplace l'adresse IP ci-dessous par l'adresse locale du PC :

```powershell
flutter run -d <device_id> --dart-define=API_URL=http://192.168.1.10:8000
```

Pour Chrome ou un environnement bureau, l'URL par défaut du backend est `http://localhost:8000`. Si nécessaire, tu peux aussi la préciser avec `--dart-define=API_URL=http://localhost:8000`.

### 6. Relancer le projet les fois suivantes

Une fois les installations et configurations initiales effectuées :

- **Terminal 1 — backend :**

```powershell
cd backend
.\.venv\Scripts\Activate.ps1
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

- **Terminal 2 — Flutter, depuis la racine :**

```powershell
flutter pub get
flutter run -d chrome --web-port 8080
```

Pour Android, remplace la dernière commande par `flutter run -d <device_id>`.

### Dépannage rapide

- `flutter doctor` : vérifie l'installation Flutter et les outils de compilation.
- `flutter devices` : vérifie que Chrome ou l'émulateur est détecté.
- Erreur SQLite dans Chrome / worker introuvable : relance `dart run sqflite_common_ffi_web:setup` depuis la racine, puis redémarre Flutter.
- Erreur de connexion à l'API : vérifie que FastAPI tourne sur le port `8000` et que `API_URL` correspond à la plateforme utilisée.
- Erreur Firebase Admin : vérifie la présence de `backend/serviceAccountKey.json` et la valeur `GOOGLE_APPLICATION_CREDENTIALS` dans `backend/.env`.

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

La version du contenu est contrôlée par `LESSON_CONTENT_VERSION` (actuellement `4`).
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
