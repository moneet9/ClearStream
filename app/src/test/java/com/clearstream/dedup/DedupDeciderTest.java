package com.clearstream.dedup;
import static org.junit.jupiter.api.Assertions.*;import org.junit.jupiter.api.Test;
class DedupDeciderTest{@Test void distinguishesNewDuplicateAndConflict(){var d=new DedupDecider();assertEquals(DedupVerdict.NEW,d.decide(null,"a"));assertEquals(DedupVerdict.DUPLICATE,d.decide("a","a"));assertEquals(DedupVerdict.CONFLICT,d.decide("a","b"));}}
