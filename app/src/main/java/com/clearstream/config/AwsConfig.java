package com.clearstream.config;
import org.springframework.context.annotation.*;import software.amazon.awssdk.regions.Region;import software.amazon.awssdk.services.s3.S3Client;
@Configuration public class AwsConfig{@Bean @Profile("aws")S3Client s3Client(org.springframework.core.env.Environment e){return S3Client.builder().region(Region.of(e.getProperty("AWS_REGION","ap-south-1"))).build();}}
