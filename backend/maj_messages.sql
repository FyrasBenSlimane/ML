USE fulla;

-- Messages du médecin à la patiente (proposés par le modèle, validés par le médecin)
CREATE TABLE IF NOT EXISTS messages (
  id          INT AUTO_INCREMENT PRIMARY KEY,
  uid         CHAR(8) NOT NULL,
  text        VARCHAR(1000) NOT NULL,
  seen        TINYINT(1) DEFAULT 0,
  created_at  TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (uid) REFERENCES patients(uid) ON DELETE CASCADE
);
