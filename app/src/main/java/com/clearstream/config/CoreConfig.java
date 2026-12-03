package com.clearstream.config;
import com.clearstream.dedup.SlidingBloomFilter;import org.springframework.context.annotation.Bean;import org.springframework.context.annotation.Configuration;import org.springframework.core.env.Environment;
@Configuration public class CoreConfig{@Bean SlidingBloomFilter bloom(Environment e){return new SlidingBloomFilter(e.getProperty("clearstream.dedup.expected-items",Long.class,500000L),e.getProperty("clearstream.dedup.false-positive-rate",Double.class,.005),e.getProperty("clearstream.dedup.generation-ms",Long.class,300000L),System.currentTimeMillis());}}
