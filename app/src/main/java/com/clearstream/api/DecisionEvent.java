package com.clearstream.api;
import java.time.Instant;
public record DecisionEvent(String eventId,String accountId,String symbol,Decision decision,long qty,double price,Instant timestamp,String reason){}
