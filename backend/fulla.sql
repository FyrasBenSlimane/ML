-- =====================================================================
-- Base de données FULLA (MySQL / MariaDB de XAMPP)
-- Import : phpMyAdmin → Importer → ce fichier
-- Une seule base, 3 parties séparées :
--   * commun   : comptes, patientes (reliées par leur code UID)
--   * Emna     : réponses au questionnaire, analyses de tri (5 mesures), rendez-vous
--   * Fatma    : plans de soin, questions de la patiente
--   * Fayçal   : avis biopsie (duel médecin / IA)
-- =====================================================================
DROP DATABASE IF EXISTS fulla;
CREATE DATABASE fulla CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE fulla;

-- ----------------------------------------------------------- COMMUN
CREATE TABLE users (
  id            INT AUTO_INCREMENT PRIMARY KEY,
  role          ENUM('agente','medecin') NOT NULL,
  identifiant   VARCHAR(80)  NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  nom           VARCHAR(120) NOT NULL,
  service       VARCHAR(120) NOT NULL DEFAULT '',  -- service / centre de santé
  created_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE patients (
  uid         CHAR(8) PRIMARY KEY,               -- ex. FUL-7K3P
  phone       VARCHAR(30)  NOT NULL UNIQUE,
  first_name  VARCHAR(80)  DEFAULT '',
  village     VARCHAR(120) DEFAULT '',
  language    VARCHAR(40)  DEFAULT 'Arabe tunisien',
  pin_hash    VARCHAR(255) NULL,                 -- code secret à 4 chiffres (haché)
  pin_fails   INT NOT NULL DEFAULT 0,            -- erreurs de suite (5 → bloqué 15 min)
  pin_locked_until DATETIME NULL,
  created_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ----------------------------------------------------------- PARTIE EMNA (dépistage + tri)
CREATE TABLE answers (
  id          INT AUTO_INCREMENT PRIMARY KEY,
  uid         CHAR(8) NOT NULL,
  question    VARCHAR(120) NOT NULL,
  answer      VARCHAR(120) NOT NULL,
  created_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (uid) REFERENCES patients(uid) ON DELETE CASCADE
);

CREATE TABLE analyses (                          -- calculées sur le téléphone de l'agente
  id              INT AUTO_INCREMENT PRIMARY KEY,
  uid             CHAR(8) NOT NULL,
  agent_id        INT NULL,
  worst_perimeter   DOUBLE, worst_smoothness DOUBLE, worst_texture DOUBLE,
  radius_error      DOUBLE, worst_concavity  DOUBLE,
  score           DOUBLE NOT NULL,               -- sortie sigmoïde (0 à 1)
  triage          ENUM('benin','doute','prioritaire') NOT NULL,
  sent_to_doctor  TINYINT(1) DEFAULT 1,
  created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (uid) REFERENCES patients(uid) ON DELETE CASCADE,
  FOREIGN KEY (agent_id) REFERENCES users(id) ON DELETE SET NULL
);

CREATE TABLE appointments (                      -- jamais de résultat médical dedans
  id          INT AUTO_INCREMENT PRIMARY KEY,
  uid         CHAR(8) NOT NULL,
  date_label  VARCHAR(40) NOT NULL,
  hour        VARCHAR(10) NOT NULL,
  transport   VARCHAR(60) NOT NULL,
  created_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (uid) REFERENCES patients(uid) ON DELETE CASCADE
);

-- ----------------------------------------------------------- PARTIE FATMA (plan de soin)
CREATE TABLE care_plans (
  id              INT AUTO_INCREMENT PRIMARY KEY,
  uid             CHAR(8) NOT NULL,
  steps           JSON NOT NULL,                 -- ex. ["Chirurgie","Hormonothérapie"]
  risk            DOUBLE NOT NULL,
  threshold       DOUBLE NOT NULL,
  seen_by_patient TINYINT(1) DEFAULT 0,
  sent_at         TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (uid) REFERENCES patients(uid) ON DELETE CASCADE
);

CREATE TABLE patient_questions (
  id          INT AUTO_INCREMENT PRIMARY KEY,
  uid         CHAR(8) NOT NULL,
  text        VARCHAR(500) NOT NULL,
  created_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (uid) REFERENCES patients(uid) ON DELETE CASCADE
);

-- ----------------------------------------------------------- PARTIE FAYÇAL (biopsie évitable)
CREATE TABLE biopsy_reviews (
  id              INT AUTO_INCREMENT PRIMARY KEY,
  case_code       VARCHAR(20) NOT NULL,
  doctor_opinion  ENUM('benin','malin') NOT NULL,
  ai_opinion      ENUM('benin','malin') NOT NULL,
  ai_score        DOUBLE NOT NULL,
  agreement       TINYINT(1) NOT NULL,
  biopsy_avoided  TINYINT(1) NOT NULL,
  created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ----------------------------------------------------------- comptes de démonstration
-- mot de passe des deux comptes : fulla2026
INSERT INTO users (role, identifiant, password_hash, nom) VALUES
 ('agente',  'agente@fulla.tn',  '$2y$10$/aMTHH41B02avVcsX8JmguUExFGtnFkl3zkuFxh5LlRp13N95Gtwe', 'Agente de démonstration'),
 ('medecin', 'medecin@fulla.tn', '$2y$10$/aMTHH41B02avVcsX8JmguUExFGtnFkl3zkuFxh5LlRp13N95Gtwe', 'Médecin de démonstration');

-- Prélèvements : plusieurs lames par patiente, triées par le médecin (partie d'Emna)
CREATE TABLE IF NOT EXISTS prelevements (
  id              INT AUTO_INCREMENT PRIMARY KEY,
  code            VARCHAR(20) NOT NULL UNIQUE,      -- ex. FUL-2HMF-1
  uid             CHAR(8) NOT NULL,
  side            ENUM('G','D') NOT NULL,           -- sein gauche / droit
  date_label      VARCHAR(20) NOT NULL,
  worst_perimeter   DOUBLE, worst_smoothness DOUBLE, worst_texture DOUBLE,
  radius_error      DOUBLE, worst_concavity  DOUBLE,
  score           DOUBLE NOT NULL,                  -- avis de l'IA (sortie sigmoïde)
  triage          ENUM('benin','doute','prioritaire') NOT NULL,
  doctor_bin      ENUM('evitee','discuter','necessaire') NULL,  -- tri du médecin sur la table lumineuse
  created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (uid) REFERENCES patients(uid) ON DELETE CASCADE
);

-- Messages du médecin à la patiente (proposés par le modèle, validés par le médecin)
CREATE TABLE IF NOT EXISTS messages (
  id          INT AUTO_INCREMENT PRIMARY KEY,
  uid         CHAR(8) NOT NULL,
  text        VARCHAR(1000) NOT NULL,
  seen        TINYINT(1) DEFAULT 0,
  created_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (uid) REFERENCES patients(uid) ON DELETE CASCADE
);

-- Bilans sanguins (partie de Fyras) : à part des réponses du questionnaire (api.php la crée aussi tout seul)
CREATE TABLE IF NOT EXISTS bilans (
  id          INT AUTO_INCREMENT PRIMARY KEY,
  uid         CHAR(8) NOT NULL,
  date_key    VARCHAR(40) NOT NULL,               -- « Bilan sanguin · AAAA-MM-JJ »
  data        VARCHAR(255) NOT NULL,              -- BMI=..;Glucose=..;Insulin=..;Resistin=..;score=..;programme=0|1
  created_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (uid) REFERENCES patients(uid) ON DELETE CASCADE
);
