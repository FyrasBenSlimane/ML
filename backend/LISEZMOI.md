# Base de données Fulla (XAMPP)

1. Ouvre le **XAMPP Control Panel** → **Start** sur **Apache** et **MySQL**.
2. Va sur http://localhost/phpmyadmin → onglet **Importer** → choisis `fulla.sql` → **Exécuter**.
3. Copie le dossier `fulla_api` dans `C:\xampp\htdocs\`.
4. Test : ouvre http://localhost/fulla_api/api.php?action=ping → tu dois voir `{"ok":true,...}`.

Comptes de démonstration : `agente@fulla.tn` et `medecin@fulla.tn`, mot de passe `fulla2026`.
La patiente crée son espace avec son numéro de téléphone et un **code secret à 4 chiffres** (son code FUL-XXXX est créé
automatiquement), puis se connecte avec numéro + code secret. 5 erreurs de suite → bloqué 15 minutes.
Un médecin ou une agente peut créer son compte directement depuis l'écran de connexion (« Créer un compte »).

**Base déjà installée avant décembre 2026 ?** Importe aussi `maj_auth.sql` (une fois) dans phpMyAdmin.
Une patiente créée avant n'a pas encore de code secret : elle le choisit à sa prochaine connexion.
