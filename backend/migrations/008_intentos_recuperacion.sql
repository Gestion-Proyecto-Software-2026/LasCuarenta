-- Intentos fallidos de cada código de recuperación (PBI-24, #188).
-- Superado RECOVERY_MAX_ATTEMPTS, el código deja de valer: así un código de
-- 6 cifras no se puede adivinar probando combinaciones.

ALTER TABLE codigos_recuperacion
    ADD COLUMN intentos INTEGER NOT NULL DEFAULT 0;
