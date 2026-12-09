# Pré-génération des leçons FluIngUA

Cette procédure prépare les contenus communs dans Firestore avant que les étudiants ouvrent les unités. L'application Flutter conserve le même parcours : elle récupère la leçon partagée déjà enregistrée, tandis que les exercices personnalisés restent propres à chaque étudiant.

## 1. Configurer Firebase Admin (obligatoire)

La pré-génération écrit dans Firestore. Une clé Gemini ou Groq ne remplace pas les identifiants Firebase Admin.

1. Dans Firebase Console, ouvre le projet utilisé par l'application.
2. Va dans **Project settings > Service accounts** et génère une clé privée Firebase Admin.
3. Place le fichier téléchargé dans `backend/serviceAccountKey.json`.
4. Dans `backend/.env`, ajoute :

```dotenv
GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json
```

Le fichier JSON et `.env` sont exclus de Git. Ne les partage pas et ne les ajoute jamais à un commit.

## 2. Choisir le fournisseur IA

Gemini reste le choix par défaut. Pour utiliser Groq, crée une clé API Groq puis configure dans `backend/.env` :

```dotenv
LLM_PROVIDER=groq
GROQ_API_KEY=ta_cle_groq
GROQ_MODEL=openai/gpt-oss-20b
```

Pour revenir à Gemini :

```dotenv
LLM_PROVIDER=gemini
GEMINI_API_KEY=ta_cle_gemini
LLM_MODEL=gemini-3.8-flash
LLM_FALLBACK_MODELS=gemini-3.1-flash-lite
```

Les quotas gratuits et les modèles disponibles peuvent changer. Vérifie les limites affichées dans ton compte fournisseur avant une génération importante.

## 3. Vérifier Firebase avant de lancer

Depuis le dossier `backend`, avec le venv activé :

```powershell
python -c "from app.services.firebase_admin import initialize_firebase; initialize_firebase(); print('Firebase Admin OK')"
```

Si cette commande échoue, vérifie le chemin du JSON, le projet Firebase et les autorisations Firestore. Ne lance pas la génération avant d'obtenir `Firebase Admin OK`.

## 4. Lancer la pré-génération

Toujours depuis `backend` :

```powershell
python scripts/pregenerate_lessons.py --level A1
```

Pour tous les niveaux gérés par le script :

```powershell
python scripts/pregenerate_lessons.py
```

Pour une seule unité :

```powershell
python scripts/pregenerate_lessons.py --level A1 --unit ID_EXACT_DE_L_UNITE
```

Le script ignore les leçons déjà valides. Pour forcer leur régénération, ajoute `--force`. Le script utilise les unités et modules déjà présents dans Firestore, avec leurs champs `type`, `topic` et `title`.

## 5. Vérifier le résultat

Le script affiche les leçons générées, celles déjà en cache et les échecs. Dans Firestore, vérifie les documents :

`levels/{level}/units/{unitId}/modules/{moduleId}`

Le champ `generationStatus` doit être `ready` et le champ `content` doit contenir la leçon.

Les exercices personnalisés restent dans :

`users/{uid}/personalizedExercises/{jobId}`

## Important

- Ne mets jamais `DISABLE_AUTH=true` dans un environnement exposé ou de production.
- La pré-génération consomme les quotas du fournisseur IA ; procède niveau par niveau.
- Le script ne crée pas les modules manquants.
