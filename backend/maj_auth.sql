USE fulla;

-- Connexion sécurisée (2026-12) : code secret à 4 chiffres pour la patiente (5 erreurs → bloqué 15 minutes),
-- service / centre pour le personnel qui crée son compte depuis l'app.
-- À importer une fois dans phpMyAdmin sur une base déjà créée (fulla.sql contient déjà ces colonnes).
ALTER TABLE patients
  ADD COLUMN IF NOT EXISTS pin_hash         VARCHAR(255) NULL,
  ADD COLUMN IF NOT EXISTS pin_fails        INT NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS pin_locked_until DATETIME NULL;

ALTER TABLE users
  ADD COLUMN IF NOT EXISTS service VARCHAR(120) NOT NULL DEFAULT '';
