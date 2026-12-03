package com.clearstream.api;
import java.time.Instant;import java.util.*;import org.springframework.stereotype.Component;
@Component public class StatsHistory{public record Point(Instant time,double throughput,double latency){}private final Deque<Point>points=new ArrayDeque<>();public synchronized void append(Point p){points.addLast(p);while(points.size()>300)points.removeFirst();}public synchronized List<Point>latest(){return List.copyOf(points);}}
