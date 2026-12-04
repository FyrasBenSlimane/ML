# Base de données Fulla (XAMPP)

1. Ouvre le **XAMPP Control Panel** → **Start** sur **Apache** et **MySQL**.
2. Va sur http://localhost/phpmyadmin → onglet **Importer** → choisis `fulla.sql` → **Exécuter**.
3. Copie le dossier `fulla_api` dans `C:\xampp\htdocs\`.
4. Test : ouvre http://localhost/fulla_api/api.php?action=ping → tu dois voir `{"ok":true,...}`.

Comptes de démonstration : `agente@fulla.tn` et `medecin@fulla.tn`, mot de passe `fulla2026`.
La patiente se connecte avec son numéro de téléphone (son code FUL-XXXX est créé automatiquement).
