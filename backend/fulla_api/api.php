<?php
// =====================================================================
// API FULLA — relie l'app Flutter à la base MySQL de XAMPP.
// URL : http://localhost/fulla_api/api.php?action=...
// Réponses en JSON. Une seule porte d'entrée, une action par besoin.
// =====================================================================
header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');                       // l'app web tourne sur un autre port
header('Access-Control-Allow-Headers: Content-Type');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') { http_response_code(204); exit; }

require __DIR__ . '/config.php';

function out($data, int $code = 200): void {
    http_response_code($code);
    echo json_encode($data, JSON_UNESCAPED_UNICODE);
    exit;
}
function body(): array {
    $b = json_decode(file_get_contents('php://input') ?: '[]', true);
    return is_array($b) ? $b : [];
}
function need(array $b, array $keys): void {
    foreach ($keys as $k) if (!isset($b[$k]) || $b[$k] === '') out(['ok' => false, 'error' => "champ manquant : $k"], 400);
}

try {
    $db = new PDO("mysql:host=" . DB_HOST . ";dbname=" . DB_NAME . ";charset=utf8mb4", DB_USER, DB_PASS,
        [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC]);
} catch (PDOException $e) {
    out(['ok' => false, 'error' => 'Base injoignable : lance MySQL dans XAMPP et importe fulla.sql'], 500);
}

/** Mise à jour automatique d'une base d'avant décembre 2026 (= maj_auth.sql) : personne n'a rien à importer.
 *  Une petite vérification par appel ; les colonnes ne sont ajoutées qu'une fois. MariaDB et MySQL. */
function ensure_schema(PDO $db): void {
    $has = fn(string $table, string $col) => (bool)$db->query("SHOW COLUMNS FROM `$table` LIKE '$col'")->fetch();
    if (!$has('patients', 'pin_hash')) {
        $db->query('ALTER TABLE patients ADD COLUMN pin_hash VARCHAR(255) NULL, ADD COLUMN pin_fails INT NOT NULL DEFAULT 0, ADD COLUMN pin_locked_until DATETIME NULL');
    }
    // bilans sanguins (partie de Fyras), à part des réponses du questionnaire
    $db->query('CREATE TABLE IF NOT EXISTS bilans (
        id INT AUTO_INCREMENT PRIMARY KEY, uid CHAR(8) NOT NULL, date_key VARCHAR(40) NOT NULL, data VARCHAR(255) NOT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, FOREIGN KEY (uid) REFERENCES patients(uid) ON DELETE CASCADE)');
    if (!$has('users', 'service')) {
        $db->query("ALTER TABLE users ADD COLUMN service VARCHAR(120) NOT NULL DEFAULT ''");
    }
}
try {
    ensure_schema($db);
} catch (Throwable $e) {
    out(['ok' => false, 'error' => 'Base Fulla incomplète : importe backend/fulla.sql dans phpMyAdmin'], 500);
}

/** Dossier complet d'une patiente (les 3 parties). */
function patient_full(PDO $db, string $uid): ?array {
    $st = $db->prepare('SELECT * FROM patients WHERE uid = ?'); $st->execute([$uid]);
    $p = $st->fetch(); if (!$p) return null;
    unset($p['pin_hash'], $p['pin_fails'], $p['pin_locked_until']);      // le code secret ne sort jamais

    $st = $db->prepare('SELECT question, answer, created_at FROM answers WHERE uid = ? ORDER BY id'); $st->execute([$uid]);
    $p['answers'] = $st->fetchAll();

    $st = $db->prepare('SELECT * FROM analyses WHERE uid = ? ORDER BY id DESC LIMIT 1'); $st->execute([$uid]);
    $p['analysis'] = $st->fetch() ?: null;

    $st = $db->prepare('SELECT date_label, hour, transport, created_at FROM appointments WHERE uid = ? ORDER BY id DESC LIMIT 1'); $st->execute([$uid]);
    $p['appointment'] = $st->fetch() ?: null;

    $st = $db->prepare('SELECT steps, risk, threshold, seen_by_patient, sent_at FROM care_plans WHERE uid = ? ORDER BY id DESC LIMIT 1'); $st->execute([$uid]);
    $cp = $st->fetch();
    if ($cp) { $cp['steps'] = json_decode($cp['steps'], true); $cp['seen_by_patient'] = (bool)$cp['seen_by_patient']; }
    $p['care_plan'] = $cp ?: null;

    $st = $db->prepare('SELECT text, created_at FROM patient_questions WHERE uid = ? ORDER BY id'); $st->execute([$uid]);
    $p['questions'] = $st->fetchAll();

    $st = $db->prepare('SELECT date_key, data FROM bilans WHERE uid = ? ORDER BY id'); $st->execute([$uid]);
    $p['bilans'] = $st->fetchAll();

    try {   // table ajoutée par maj_prelevements.sql
        $st = $db->prepare('SELECT * FROM prelevements WHERE uid = ? ORDER BY id'); $st->execute([$uid]);
        $p['samples'] = $st->fetchAll();
    } catch (Throwable $e) { $p['samples'] = []; }
    try {   // table ajoutée par maj_messages.sql
        $st = $db->prepare('SELECT text, seen, created_at FROM messages WHERE uid = ? ORDER BY id'); $st->execute([$uid]);
        $p['messages'] = $st->fetchAll();
    } catch (Throwable $e) { $p['messages'] = []; }
    return $p;
}

$action = $_GET['action'] ?? '';
$b = body();

switch ($action) {

    case 'ping':
        out(['ok' => true, 'message' => 'Fulla API en ligne']);

    // ------------------------------------------------------------ COMMUN
    case 'login_patient':                    // { uid, phone, first_name?, village?, language? }
        need($b, ['uid', 'phone']);
        $st = $db->prepare('INSERT INTO patients (uid, phone, first_name, village, language) VALUES (?, ?, ?, ?, ?)
                            ON DUPLICATE KEY UPDATE
                              first_name = IF(VALUES(first_name) = "", first_name, VALUES(first_name)),
                              village    = IF(VALUES(village) = "", village, VALUES(village)),
                              language   = IF(? = "", language, VALUES(language))');
        $lang = $b['language'] ?? '';
        $st->execute([$b['uid'], $b['phone'], $b['first_name'] ?? '', $b['village'] ?? '', $lang ?: 'Arabe tunisien', $lang]);
        out(['ok' => true, 'patient' => patient_full($db, $b['uid'])]);

    case 'patient_signup':                   // { uid, phone, first_name, village?, language?, pin }
        need($b, ['uid', 'phone', 'first_name', 'pin']);
        if (!preg_match('/^\d{4}$/', (string)$b['pin'])) out(['ok' => false, 'code' => 'invalid', 'error' => 'Le code secret a 4 chiffres.'], 400);
        $st = $db->prepare('SELECT uid, pin_hash FROM patients WHERE uid = ? OR phone = ?'); $st->execute([$b['uid'], $b['phone']]);
        $old = $st->fetch();
        if ($old && $old['pin_hash'] !== null)
            out(['ok' => false, 'code' => 'exists', 'error' => 'Ce numéro a déjà un espace Fulla : connecte-toi.'], 409);
        $hash = password_hash((string)$b['pin'], PASSWORD_DEFAULT);
        $lang = ($b['language'] ?? '') ?: 'Arabe tunisien';
        if ($old) {                          // fiche créée avant (par l'agente, ou avant les codes secrets)
            $st = $db->prepare('UPDATE patients SET first_name = ?, village = ?, language = ?, pin_hash = ?, pin_fails = 0 WHERE uid = ?');
            $st->execute([$b['first_name'], $b['village'] ?? '', $lang, $hash, $old['uid']]);
            $uid = $old['uid'];
        } else {
            $st = $db->prepare('INSERT INTO patients (uid, phone, first_name, village, language, pin_hash) VALUES (?, ?, ?, ?, ?, ?)');
            $st->execute([$b['uid'], $b['phone'], $b['first_name'], $b['village'] ?? '', $lang, $hash]);
            $uid = $b['uid'];
        }
        out(['ok' => true, 'patient' => patient_full($db, $uid)]);

    case 'patient_login':                    // { uid, pin } — uid calculé depuis le téléphone
        need($b, ['uid', 'pin']);
        $st = $db->prepare('SELECT uid, pin_hash, pin_fails, TIMESTAMPDIFF(SECOND, NOW(), pin_locked_until) AS wait
                            FROM patients WHERE uid = ?');
        $st->execute([$b['uid']]);
        $p = $st->fetch();
        if (!$p) out(['ok' => false, 'code' => 'unknown', 'error' => 'Aucun espace Fulla avec ce numéro.'], 404);
        if ($p['wait'] !== null && (int)$p['wait'] > 0)
            out(['ok' => false, 'code' => 'locked', 'error' => 'Trop d’essais. Réessaie dans ' . intdiv((int)$p['wait'] + 59, 60) . ' minutes.'], 423);
        if ($p['pin_hash'] === null) {       // fiche d'avant les codes secrets : ce code devient le sien
            if (!preg_match('/^\d{4}$/', (string)$b['pin'])) out(['ok' => false, 'code' => 'invalid', 'error' => 'Le code secret a 4 chiffres.'], 400);
            $db->prepare('UPDATE patients SET pin_hash = ?, pin_fails = 0 WHERE uid = ?')->execute([password_hash((string)$b['pin'], PASSWORD_DEFAULT), $p['uid']]);
            out(['ok' => true, 'new_pin' => true, 'patient' => patient_full($db, $p['uid'])]);
        }
        if (!password_verify((string)$b['pin'], $p['pin_hash'])) {
            $fails = (int)$p['pin_fails'] + 1;
            if ($fails >= 5) {
                $db->prepare('UPDATE patients SET pin_fails = 0, pin_locked_until = DATE_ADD(NOW(), INTERVAL 15 MINUTE) WHERE uid = ?')->execute([$p['uid']]);
                out(['ok' => false, 'code' => 'locked', 'error' => 'Trop d’essais. Réessaie dans 15 minutes.'], 423);
            }
            $db->prepare('UPDATE patients SET pin_fails = ? WHERE uid = ?')->execute([$fails, $p['uid']]);
            out(['ok' => false, 'code' => 'wrong', 'left' => 5 - $fails,
                 'error' => 'Code secret incorrect. Encore ' . (5 - $fails) . ' essai' . (5 - $fails > 1 ? 's' : '') . '.'], 401);
        }
        $db->prepare('UPDATE patients SET pin_fails = 0, pin_locked_until = NULL WHERE uid = ?')->execute([$p['uid']]);
        out(['ok' => true, 'patient' => patient_full($db, $p['uid'])]);

    case 'patient_pin_reset':                // { uid } — code secret oublié : le personnel le remet à zéro
        need($b, ['uid']);
        $st = $db->prepare('UPDATE patients SET pin_hash = NULL, pin_fails = 0, pin_locked_until = NULL WHERE uid = ?');
        $st->execute([$b['uid']]);
        $st->rowCount() ? out(['ok' => true]) : out(['ok' => false, 'error' => 'Code inconnu'], 404);

    case 'staff_signup':                     // { role, identifiant, password, nom, service? }
        need($b, ['role', 'identifiant', 'password', 'nom']);
        if (!in_array($b['role'], ['agente', 'medecin'], true)) out(['ok' => false, 'code' => 'invalid', 'error' => 'Rôle inconnu.'], 400);
        if (!filter_var($b['identifiant'], FILTER_VALIDATE_EMAIL)) out(['ok' => false, 'code' => 'invalid', 'error' => 'E-mail invalide.'], 400);
        if (strlen((string)$b['password']) < 8) out(['ok' => false, 'code' => 'invalid', 'error' => 'Mot de passe : 8 caractères au moins.'], 400);
        $st = $db->prepare('SELECT id FROM users WHERE identifiant = ?'); $st->execute([$b['identifiant']]);
        if ($st->fetch()) out(['ok' => false, 'code' => 'exists', 'error' => 'Un compte existe déjà avec cet e-mail : connecte-toi.'], 409);
        $db->prepare('INSERT INTO users (role, identifiant, password_hash, nom, service) VALUES (?, ?, ?, ?, ?)')
           ->execute([$b['role'], $b['identifiant'], password_hash((string)$b['password'], PASSWORD_DEFAULT), $b['nom'], $b['service'] ?? '']);
        out(['ok' => true, 'user' => ['id' => (int)$db->lastInsertId(), 'role' => $b['role'], 'identifiant' => $b['identifiant'],
                                      'nom' => $b['nom'], 'service' => $b['service'] ?? '']]);

    case 'login_staff':                      // { identifiant, password, role }
        need($b, ['identifiant', 'password', 'role']);
        $st = $db->prepare('SELECT id, role, identifiant, nom, password_hash FROM users WHERE identifiant = ? AND role = ?');
        $st->execute([$b['identifiant'], $b['role']]);
        $u = $st->fetch();
        if (!$u || !password_verify($b['password'], $u['password_hash'])) out(['ok' => false, 'error' => 'Identifiant ou mot de passe incorrect'], 401);
        unset($u['password_hash']);
        out(['ok' => true, 'user' => $u]);

    case 'patient':                          // ?uid=FUL-XXXX
        $p = patient_full($db, $_GET['uid'] ?? '');
        $p ? out(['ok' => true, 'patient' => $p]) : out(['ok' => false, 'error' => 'Code inconnu'], 404);

    case 'patients':                         // toutes les patientes (agente, médecin)
        $uids = $db->query('SELECT uid FROM patients ORDER BY created_at DESC')->fetchAll(PDO::FETCH_COLUMN);
        out(['ok' => true, 'patients' => array_map(fn($u) => patient_full($db, $u), $uids)]);

    // ------------------------------------------------------------ PARTIE EMNA
    case 'answers':                          // { uid, answers: [[question, réponse], ...] }
        need($b, ['uid', 'answers']);
        $db->beginTransaction();
        $db->prepare('DELETE FROM answers WHERE uid = ?')->execute([$b['uid']]);
        $st = $db->prepare('INSERT INTO answers (uid, question, answer) VALUES (?, ?, ?)');
        foreach ($b['answers'] as $qa) $st->execute([$b['uid'], $qa[0], $qa[1]]);
        $db->commit();
        out(['ok' => true]);

    // ------------------------------------------------------------ PARTIE FYRAS
    case 'bilans':                           // { uid, bilans: [[« Bilan sanguin · AAAA-MM-JJ », valeurs], ...] }
        need($b, ['uid', 'bilans']);
        $db->beginTransaction();
        $db->prepare('DELETE FROM bilans WHERE uid = ?')->execute([$b['uid']]);
        $db->prepare("DELETE FROM answers WHERE uid = ? AND question LIKE 'Bilan sanguin%'")->execute([$b['uid']]); // anciens emplacements
        $st = $db->prepare('INSERT INTO bilans (uid, date_key, data) VALUES (?, ?, ?)');
        foreach ($b['bilans'] as $kv) $st->execute([$b['uid'], $kv[0], $kv[1]]);
        $db->commit();
        out(['ok' => true]);

    case 'analysis':                         // { uid, values: [5 mesures], score, triage, agent_id? }
        need($b, ['uid', 'values', 'score', 'triage']);
        $v = $b['values'];
        $st = $db->prepare('INSERT INTO analyses (uid, agent_id, worst_perimeter, worst_smoothness, worst_texture, radius_error, worst_concavity, score, triage)
                            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)');
        $st->execute([$b['uid'], $b['agent_id'] ?? null, $v[0], $v[1], $v[2], $v[3], $v[4], $b['score'], $b['triage']]);
        out(['ok' => true]);

    case 'sample':                           // { code, uid, side, date, values: [5 mesures], score, triage }
        need($b, ['code', 'uid', 'side', 'date', 'values', 'score', 'triage']);
        $v = $b['values'];
        $st = $db->prepare('INSERT INTO prelevements (code, uid, side, date_label, worst_perimeter, worst_smoothness, worst_texture, radius_error, worst_concavity, score, triage)
                            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                            ON DUPLICATE KEY UPDATE score = VALUES(score), triage = VALUES(triage)');
        $st->execute([$b['code'], $b['uid'], $b['side'], $b['date'], $v[0], $v[1], $v[2], $v[3], $v[4], $b['score'], $b['triage']]);
        out(['ok' => true]);

    case 'sample_bin':                       // { code, bin: evitee | discuter | necessaire | null }
        need($b, ['code']);
        $st = $db->prepare('UPDATE prelevements SET doctor_bin = ? WHERE code = ?');
        $st->execute([$b['bin'] ?? null, $b['code']]);
        out(['ok' => true]);

    case 'message':                          // { uid, text } — message du médecin à la patiente
        need($b, ['uid', 'text']);
        $db->prepare('INSERT INTO messages (uid, text) VALUES (?, ?)')->execute([$b['uid'], $b['text']]);
        out(['ok' => true]);

    case 'messages_seen':                    // { uid }
        need($b, ['uid']);
        $db->prepare('UPDATE messages SET seen = 1 WHERE uid = ?')->execute([$b['uid']]);
        out(['ok' => true]);

    case 'appointment':                      // { uid, date, hour, transport }
        need($b, ['uid', 'date', 'hour', 'transport']);
        $db->prepare('INSERT INTO appointments (uid, date_label, hour, transport) VALUES (?, ?, ?, ?)')
           ->execute([$b['uid'], $b['date'], $b['hour'], $b['transport']]);
        out(['ok' => true]);

    // ------------------------------------------------------------ PARTIE FATMA
    case 'care_plan':                        // { uid, steps: [...], risk, threshold }
        need($b, ['uid', 'steps', 'risk', 'threshold']);
        $db->prepare('INSERT INTO care_plans (uid, steps, risk, threshold) VALUES (?, ?, ?, ?)')
           ->execute([$b['uid'], json_encode($b['steps'], JSON_UNESCAPED_UNICODE), $b['risk'], $b['threshold']]);
        out(['ok' => true]);

    case 'care_plan_seen':                   // { uid }
        need($b, ['uid']);
        $db->prepare('UPDATE care_plans SET seen_by_patient = 1 WHERE uid = ?')->execute([$b['uid']]);
        out(['ok' => true]);

    case 'question':                         // { uid, text }
        need($b, ['uid', 'text']);
        $db->prepare('INSERT INTO patient_questions (uid, text) VALUES (?, ?)')->execute([$b['uid'], $b['text']]);
        out(['ok' => true]);

    // ------------------------------------------------------------ PARTIE FAYÇAL
    case 'biopsy_review':                    // { case_code, doctor_opinion, ai_opinion, ai_score }
        need($b, ['case_code', 'doctor_opinion', 'ai_opinion', 'ai_score']);
        $agree = $b['doctor_opinion'] === $b['ai_opinion'] ? 1 : 0;
        $avoided = ($agree && $b['ai_opinion'] === 'benin') ? 1 : 0;
        $db->prepare('INSERT INTO biopsy_reviews (case_code, doctor_opinion, ai_opinion, ai_score, agreement, biopsy_avoided) VALUES (?, ?, ?, ?, ?, ?)')
           ->execute([$b['case_code'], $b['doctor_opinion'], $b['ai_opinion'], $b['ai_score'], $agree, $avoided]);
        out(['ok' => true, 'agreement' => (bool)$agree, 'biopsy_avoided' => (bool)$avoided]);

    case 'biopsy_stats':
        $r = $db->query('SELECT COUNT(*) AS reviews, COALESCE(SUM(agreement),0) AS agreements, COALESCE(SUM(biopsy_avoided),0) AS avoided FROM biopsy_reviews')->fetch();
        out(['ok' => true, 'stats' => array_map('intval', $r)]);

    default:
        out(['ok' => false, 'error' => "action inconnue : $action"], 404);
}
