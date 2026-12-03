package com.clearstream.ratelimit;
import static org.junit.jupiter.api.Assertions.*;import org.junit.jupiter.api.Test;
class TokenBucketTest{@Test void refillsByEventTimeAndCapsAtCapacity(){var b=new TokenBucket(2,1,0);assertTrue(b.tryConsume(0));assertTrue(b.tryConsume(0));assertFalse(b.tryConsume(0));assertTrue(b.tryConsume(1000));assertEquals(0,b.available());}@Test void outOfOrderTimestampDoesNotMoveClockBack(){var b=new TokenBucket(1,1,1000);assertTrue(b.tryConsume(1000));assertFalse(b.tryConsume(500));assertTrue(b.tryConsume(2000));}}
