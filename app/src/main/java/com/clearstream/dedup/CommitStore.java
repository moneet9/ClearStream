package com.clearstream.dedup;
public interface CommitStore { String putIfAbsent(String eventId,String fingerprint); }
