CREATE EXTENSION IF NOT EXISTS vector;

CREATE TABLE IF NOT EXISTS items (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  source_url text,
  canonical_url text UNIQUE,
  source_type text NOT NULL,
  status text NOT NULL DEFAULT 'queued',
  title text,
  author text,
  note_text text,
  published_at timestamptz,
  saved_at timestamptz NOT NULL DEFAULT now(),
  read_at timestamptz,
  archived_at timestamptz,
  snoozed_until timestamptz,
  error text
);
CREATE INDEX IF NOT EXISTS items_saved_idx ON items (saved_at DESC, id DESC);

CREATE TABLE IF NOT EXISTS assets (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  item_id uuid NOT NULL REFERENCES items ON DELETE CASCADE,
  kind text NOT NULL,            -- image, video, audio, pdf, frame, thumbnail
  origin text NOT NULL,          -- upload (shared by the user), fetch, derived
  path text NOT NULL,            -- relative to MEDIA_DIR
  position int NOT NULL DEFAULT 0,
  mime text,
  bytes bigint
);
CREATE INDEX IF NOT EXISTS assets_item_idx ON assets (item_id, position);

CREATE TABLE IF NOT EXISTS contents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  item_id uuid NOT NULL REFERENCES items ON DELETE CASCADE,
  kind text NOT NULL,            -- body, caption, transcript, ocr
  label text NOT NULL,           -- origin shown to the model: CAPTION, SLIDE 3, FRAME 00:42 ...
  text text NOT NULL,
  position int NOT NULL DEFAULT 0,
  start_ms int
);
CREATE INDEX IF NOT EXISTS contents_item_idx ON contents (item_id, position);

CREATE TABLE IF NOT EXISTS cards (
  item_id uuid PRIMARY KEY REFERENCES items ON DELETE CASCADE,
  gist text NOT NULL,
  key_points jsonb NOT NULL DEFAULT '[]',
  steps jsonb NOT NULL DEFAULT '[]',
  read_time_s int NOT NULL DEFAULT 0,
  low_confidence boolean NOT NULL DEFAULT false,
  model text,
  prompt_version int
);

CREATE TABLE IF NOT EXISTS chunks (
  id bigserial PRIMARY KEY,
  item_id uuid NOT NULL REFERENCES items ON DELETE CASCADE,
  text text NOT NULL,
  embedding vector(384),
  tsv tsvector GENERATED ALWAYS AS (to_tsvector('english', text)) STORED
);
CREATE INDEX IF NOT EXISTS chunks_item_idx ON chunks (item_id);
CREATE INDEX IF NOT EXISTS chunks_tsv_idx ON chunks USING gin (tsv);
CREATE INDEX IF NOT EXISTS chunks_vec_idx ON chunks USING hnsw (embedding vector_cosine_ops);

CREATE TABLE IF NOT EXISTS tags (
  id serial PRIMARY KEY,
  name text UNIQUE NOT NULL
);
CREATE TABLE IF NOT EXISTS item_tags (
  item_id uuid NOT NULL REFERENCES items ON DELETE CASCADE,
  tag_id int NOT NULL REFERENCES tags ON DELETE CASCADE,
  PRIMARY KEY (item_id, tag_id)
);

CREATE TABLE IF NOT EXISTS jobs (
  id bigserial PRIMARY KEY,
  item_id uuid NOT NULL REFERENCES items ON DELETE CASCADE,
  stage text NOT NULL DEFAULT 'fetch',
  state text NOT NULL DEFAULT 'queued',   -- queued, running, done, failed
  attempts int NOT NULL DEFAULT 0,
  run_after timestamptz NOT NULL DEFAULT now(),
  last_error text
);
CREATE INDEX IF NOT EXISTS jobs_queue_idx ON jobs (run_after) WHERE state = 'queued';

CREATE TABLE IF NOT EXISTS digests (
  day date PRIMARY KEY,
  sent_at timestamptz NOT NULL DEFAULT now(),
  item_ids uuid[] NOT NULL
);

CREATE TABLE IF NOT EXISTS fetch_log (
  source text NOT NULL,
  at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS kv (
  key text PRIMARY KEY,
  value text
);

CREATE TABLE IF NOT EXISTS collections (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text UNIQUE NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS collection_items (
  collection_id uuid NOT NULL REFERENCES collections ON DELETE CASCADE,
  item_id uuid NOT NULL REFERENCES items ON DELETE CASCADE,
  added_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (collection_id, item_id)
);

-- Added for the design's server changes (docs/design/server-changes.md). Safe on every start.
ALTER TABLE digests ADD COLUMN IF NOT EXISTS why text[];
ALTER TABLE cards   ADD COLUMN IF NOT EXISTS step_src jsonb NOT NULL DEFAULT '[]';
ALTER TABLE cards   ADD COLUMN IF NOT EXISTS short_title text;
ALTER TABLE cards   ADD COLUMN IF NOT EXISTS question text;
ALTER TABLE items   ADD COLUMN IF NOT EXISTS retry_at timestamptz;
ALTER TABLE items   ADD COLUMN IF NOT EXISTS duration_s int;
ALTER TABLE jobs    ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();
-- Batches stored before "why" existed: keep the two arrays the same length.
UPDATE digests SET why = array_fill('new'::text, ARRAY[cardinality(item_ids)]) WHERE why IS NULL;

CREATE TABLE IF NOT EXISTS events (
  id uuid PRIMARY KEY,                               -- made on the phone, so a repeat is harmless
  at timestamptz NOT NULL,
  item_id uuid REFERENCES items ON DELETE SET NULL,
  action text NOT NULL,
  origin text,
  extra jsonb NOT NULL DEFAULT '{}'
);
CREATE INDEX IF NOT EXISTS events_at_idx ON events (at);
