package com.clearstream.dedup;
/** Pure decision logic. The Redis fingerprint is a durable hint; callers also compare the PostgreSQL record. */
public final class DedupDecider{public DedupVerdict decide(String priorFingerprint,String fingerprint){if(priorFingerprint==null)return DedupVerdict.NEW;return priorFingerprint.equals(fingerprint)?DedupVerdict.DUPLICATE:DedupVerdict.CONFLICT;}}
