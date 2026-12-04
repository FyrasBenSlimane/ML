USE fulla;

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
