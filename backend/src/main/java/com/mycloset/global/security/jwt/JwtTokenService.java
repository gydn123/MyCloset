package com.mycloset.global.security.jwt;

import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.*;

import java.time.Clock;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;

public class JwtTokenService {

    private final JwtEncoder encoder;
    private final JwtDecoder decoder;
    private final JwtProperties properties;
    private final Clock clock;

    JwtTokenService(JwtEncoder encoder, JwtDecoder decoder, JwtProperties properties, Clock clock) {
        this.encoder = encoder;
        this.decoder = decoder;
        this.properties = properties;
        this.clock = clock;
    }

    // 로그인 서비스가 비밀번호와 ACTIVE 상태를 확인한 뒤 호출한다.
    public String issueAccessToken(long memberId) {
        if (memberId <= 0) {
            throw new IllegalArgumentException("저장된 회원 ID가 필요합니다.");
        }

        Instant now = clock.instant().truncatedTo(ChronoUnit.SECONDS);
        JwsHeader header = JwsHeader.with(MacAlgorithm.HS256).type("JWT").build();
        JwtClaimsSet claims = JwtClaimsSet.builder()
                .issuer(properties.issuer()) // 	발급자
                .audience(List.of(properties.audience()))// 사용 대상
                .subject(Long.toString(memberId)) // 회원 ID
                .issuedAt(now) // 	발급 시각
                .expiresAt(now.plus(properties.accessTtl())) // 만료 시각
                .id(UUID.randomUUID().toString()) // 토큰 고유 ID
                .claim("token_use", "access") // 토큰 용도
                .build();

        return encoder.encode(JwtEncoderParameters.from(header, claims)).getTokenValue();
    }

    // "Bearer " 접두어를 제외한 토큰을 받는다. 검증 실패 시 JwtException을 던진다.
    public long verifyAndGetMemberId(String accessToken) {
        if (accessToken == null || accessToken.isBlank()) {
            throw new BadJwtException("Access Token이 비어 있습니다.");
        }
        Jwt verified = decoder.decode(accessToken);
        return Long.parseLong(verified.getSubject());
    }
}
