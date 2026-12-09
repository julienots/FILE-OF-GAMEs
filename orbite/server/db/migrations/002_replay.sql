-- Replay : alertes propres à la session et index de soumission des ordres (aucune exécution sur une bougie antérieure ou courante).
ALTER TABLE replay_sessions ADD COLUMN alerts jsonb NOT NULL DEFAULT '[]';
ALTER TABLE replay_sessions ADD COLUMN source jsonb NOT NULL DEFAULT '{}';
ALTER TABLE sim_orders ADD COLUMN replay_idx int;
