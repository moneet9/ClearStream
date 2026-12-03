package com.clearstream.dedup;
import java.nio.charset.StandardCharsets;import java.security.*;import java.util.HexFormat;
public final class Fingerprints { private Fingerprints(){} public static String sha256(String s){try{return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(s.getBytes(StandardCharsets.UTF_8)));}catch(NoSuchAlgorithmException e){throw new IllegalStateException(e);}} }
