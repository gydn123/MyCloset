package com.mycloset.global.security.jwt;

import org.springframework.security.oauth2.core.OAuth2Error;
import org.springframework.security.oauth2.core.OAuth2TokenValidator;
import org.springframework.security.oauth2.core.OAuth2TokenValidatorResult;
import org.springframework.security.oauth2.jwt.Jwt;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;

// 서명, 발급자, 대상 검증과 별도로 MyCloset의 Access Token 규칙을 검사한다.
final class AccessTokenValidator implements OAuth2TokenValidator<Jwt> {

    private final Duration maxTtl;
    private final Clock clock;

    AccessTokenValidator(Duration maxTtl, Clock clock) {
        this.maxTtl = maxTtl;
        this.clock = clock;
    }

    @Override
    public OAuth2TokenValidatorResult validate(Jwt jwt) {
        Instant now = clock.instant();
        Instant issuedAt = jwt.getIssuedAt();
        Instant expiresAt = jwt.getExpiresAt();

        if (!"JWT".equals(jwt.getHeaders().get("typ"))
                || !"access".equals(jwt.getClaims().get("token_use"))
                || !validMemberId(jwt.getSubject())
                || issuedAt == null || expiresAt == null
                || issuedAt.isAfter(now) || !now.isBefore(expiresAt)
                || Duration.between(issuedAt, expiresAt).compareTo(maxTtl) > 0) {
            return OAuth2TokenValidatorResult.failure(new OAuth2Error("invalid_token"));
        }
        return OAuth2TokenValidatorResult.success();
    }

    private static boolean validMemberId(String value) {
        if (value == null || !value.matches("[1-9][0-9]{0,18}")) {
            return false;
        }
        try {
            return Long.parseLong(value) > 0;
        } catch (NumberFormatException ex) {
            return false;
        }
    }
}
