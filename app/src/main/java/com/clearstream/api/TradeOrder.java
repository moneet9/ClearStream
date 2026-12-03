package com.clearstream.api;
import jakarta.validation.constraints.NotBlank;import jakarta.validation.constraints.Positive;import jakarta.validation.constraints.PositiveOrZero;
public record TradeOrder(@NotBlank String eventId,@NotBlank String accountId,@NotBlank String symbol,Side side,@Positive long qty,@Positive double price,@PositiveOrZero long eventTimeMs){public enum Side{B,S}}
