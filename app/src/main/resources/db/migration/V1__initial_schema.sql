CREATE TABLE positions (
  account_id VARCHAR(120) NOT NULL,
  symbol VARCHAR(32) NOT NULL,
  net_qty BIGINT NOT NULL,
  PRIMARY KEY (account_id, symbol)
);
CREATE TABLE processed_events (
  event_id VARCHAR(160) PRIMARY KEY,
  fingerprint VARCHAR(64) NOT NULL,
  decision VARCHAR(32) NOT NULL,
  processed_at TIMESTAMPTZ NOT NULL,
  account_id VARCHAR(120) NOT NULL,
  symbol VARCHAR(32) NOT NULL,
  qty BIGINT NOT NULL,
  side VARCHAR(1) NOT NULL
  ,payload TEXT NOT NULL,
  kafka_partition INTEGER,
  kafka_offset BIGINT
);
CREATE TABLE audit_log (
  id BIGSERIAL PRIMARY KEY,
  event_id VARCHAR(160) NOT NULL,
  decision VARCHAR(48) NOT NULL,
  reason VARCHAR(500),
  kafka_partition INTEGER,
  kafka_offset BIGINT,
  decided_at TIMESTAMPTZ NOT NULL
);
CREATE INDEX idx_audit_event_time ON audit_log(event_id, decided_at);
CREATE TABLE dead_letters (
  event_id VARCHAR(160) PRIMARY KEY,
  account_id VARCHAR(120) NOT NULL,
  symbol VARCHAR(32) NOT NULL,
  original_payload TEXT NOT NULL,
  conflicting_payload TEXT NOT NULL,
  received_at TIMESTAMPTZ NOT NULL
);
CREATE TABLE reconciliation_breaks (
  id BIGSERIAL PRIMARY KEY,
  run_at TIMESTAMPTZ NOT NULL,
  account_id VARCHAR(120) NOT NULL,
  symbol VARCHAR(32) NOT NULL,
  expected_qty BIGINT NOT NULL,
  actual_qty BIGINT NOT NULL
);
