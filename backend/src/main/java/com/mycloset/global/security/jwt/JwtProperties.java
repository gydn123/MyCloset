package com.mycloset.global.security.jwt;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.time.Duration;

// 키는 이 record에 넣지 않는다. toString()과 디버그 로그에 노출되지 않게 별도로 주입한다.
@ConfigurationProperties(prefix = "mycloset.jwt")
public record JwtProperties(String issuer, String audience, Duration accessTtl) {

    public JwtProperties {
        if (issuer == null || issuer.isBlank() || audience == null || audience.isBlank()) {
            throw new IllegalArgumentException("mycloset.jwt의 issuer와 audience를 확인해 주세요.");
        }
        if (accessTtl == null || accessTtl.getSeconds() < 1 || accessTtl.getNano() != 0
                || accessTtl.compareTo(Duration.ofMinutes(30)) > 0) {
            throw new IllegalArgumentException("access-ttl은 1초 이상 30분 이하의 정수 초 단위여야 합니다.");
        }
    }
}
