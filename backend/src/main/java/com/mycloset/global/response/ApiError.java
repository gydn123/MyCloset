package com.mycloset.global.response;

public record ApiError(
        String code,
        String message
) {
}