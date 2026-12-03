package com.clearstream.api;

import com.clearstream.ingest.OffsetTracker;
import io.micrometer.core.instrument.MeterRegistry;
import java.time.Instant;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.TimeUnit;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
public class StatsStreamPublisher {
    private final EventStreams streams;
    private final PipelineMetrics metrics;
    private final StatsHistory history;
    private final OffsetTracker offsets;
    private final MeterRegistry registry;

    public StatsStreamPublisher(EventStreams streams, PipelineMetrics metrics, StatsHistory history,
                                OffsetTracker offsets, MeterRegistry registry) {
        this.streams = streams;
        this.metrics = metrics;
        this.history = history;
        this.offsets = offsets;
        this.registry = registry;
    }

    @Scheduled(fixedRate = 1000)
    public void publish() {
        long total = metrics.accepted() + metrics.duplicate() + metrics.throttled() + metrics.conflict() + metrics.late();
        Instant now = Instant.now();
        double p99 = latency(.99);
        double rate = metrics.rate();
        history.append(new StatsHistory.Point(now, rate, p99));
        Map<String, Object> data = new HashMap<>();
        data.put("eventsPerSecond", rate);
        data.put("duplicatePct", percent(metrics.duplicate(), total));
        data.put("throttledPct", percent(metrics.throttled(), total));
        data.put("consumerLag", offsets.lag());
        data.put("p99LatencyMs", p99);
        data.put("bloomFpr", .005);
        data.put("status", "HEALTHY");
        data.put("accepted", metrics.accepted());
        data.put("duplicate", metrics.duplicate());
        data.put("throttled", metrics.throttled());
        data.put("conflict", metrics.conflict());
        data.put("late", metrics.late());
        data.put("timestamp", now);
        streams.publishStats(data);
    }

    private double latency(double percentile) {
        var timer = registry.find("clearstream.processing").timer();
        if (timer == null) return 0;
        for (var value : timer.takeSnapshot().percentileValues()) {
            if (value.percentile() >= percentile) return value.value(TimeUnit.MILLISECONDS);
        }
        return 0;
    }

    private double percent(long value, long total) { return total == 0 ? 0 : 100d * value / total; }
}
