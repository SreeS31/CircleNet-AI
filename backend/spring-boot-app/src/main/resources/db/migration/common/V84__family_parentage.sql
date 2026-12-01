ALTER TABLE relationships ADD COLUMN co_parent_user_id BIGINT REFERENCES users(id) ON DELETE SET NULL;
CREATE INDEX idx_relationships_parent_pair ON relationships(owner_user_id,relative_to_user_id,co_parent_user_id);
