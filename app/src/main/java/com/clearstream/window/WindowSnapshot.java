package com.clearstream.window;
public record WindowSnapshot(String symbol,String kind,long startMs,long endMs,long count,long volume,double vwap,long p99Size){}
