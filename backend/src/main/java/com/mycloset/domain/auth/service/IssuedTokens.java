package com.mycloset.domain.auth.service;

import com.fasterxml.jackson.annotation.JsonIgnore;
import java.time.Instant;

// 서비스 내부 전달 전용. HTTP 응답에는 AccessTokenResponse만 사용한다.
public record IssuedTokens(@JsonIgnore String accessToken,
                           @JsonIgnore String refreshToken,
                           Instant refreshExpiresAt) {
    @Override
    public String toString() {
        return "IssuedTokens[redacted]";
    }
}
