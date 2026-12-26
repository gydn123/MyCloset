package com.mycloset.global.security.jwt;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.*;

import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Base64;
import java.util.List;
import java.util.function.Consumer;

import static org.junit.jupiter.api.Assertions.*;

class JwtTokenServiceTest {

    private static final Instant NOW = Instant.parse("2026-12-24T00:00:00Z");
    private static final JwtProperties PROPS = new JwtProperties(
            "https://auth.mycloset.example", "mycloset-api", Duration.ofMinutes(30));
    private final JwtConfig config = new JwtConfig();
    private SecretKey key;
    private JwtEncoder encoder;
    private JwtTokenService tokens;

    @BeforeEach
    void init() throws Exception {
        key = newKey();
        encoder = config.jwtEncoder(key);
        Clock clock = Clock.fixed(NOW, ZoneOffset.UTC);
        tokens = config.jwtTokenService(encoder, config.jwtDecoder(key, PROPS, clock), PROPS, clock);
    }

    private static SecretKey newKey() throws Exception {
        KeyGenerator generator = KeyGenerator.getInstance("HmacSHA256");
        generator.init(256);
        return generator.generateKey();
    }

    private JwtDecoder at(Instant time) {
        return config.jwtDecoder(key, PROPS, Clock.fixed(time, ZoneOffset.UTC));
    }

    @Test
    void issuesOnlyRequiredIdentityAndTimeClaims() {
        String token = tokens.issueAccessToken(15L);
        Jwt verified = at(NOW).decode(token);
        assertEquals(15L, tokens.verifyAndGetMemberId(token));
        assertEquals("HS256", verified.getHeaders().get("alg"));
        assertEquals("JWT", verified.getHeaders().get("typ"));
        assertEquals(PROPS.issuer(), verified.getClaimAsString("iss"));
        assertEquals(List.of(PROPS.audience()), verified.getAudience());
        assertEquals("access", verified.getClaimAsString("token_use"));
        assertEquals(NOW, verified.getIssuedAt());
        assertEquals(NOW.plusSeconds(1800), verified.getExpiresAt());
        assertNotNull(verified.getId());
        assertFalse(verified.hasClaim("email"));
        assertFalse(verified.hasClaim("password"));
    }

    @Test
    void uniqueIdsEvenForTwoIssuesInOneSecond() {
        JwtDecoder decoder = at(NOW);
        String first = decoder.decode(tokens.issueAccessToken(15)).getId();
        String second = decoder.decode(tokens.issueAccessToken(15)).getId();
        assertNotEquals(first, second);
    }

    @Test
    void expiryBoundaryIsExclusive() {
        String token = tokens.issueAccessToken(15);
        assertEquals("15", at(NOW.plusSeconds(1799)).decode(token).getSubject());
        assertThrows(JwtException.class, () -> at(NOW.plusSeconds(1800)).decode(token));
        assertThrows(JwtException.class, () -> at(NOW.plusSeconds(1801)).decode(token));
    }

    @Test
    void rejectsTokenSignedWithAnotherKey() throws Exception {
        String token = tokens.issueAccessToken(15);
        JwtDecoder other = config.jwtDecoder(newKey(), PROPS, Clock.fixed(NOW, ZoneOffset.UTC));
        assertThrows(JwtException.class, () -> other.decode(token));
    }

    @Test
    void rejectsChangedSignature() {
        String token = tokens.issueAccessToken(15);
        int index = token.lastIndexOf('.') + 1;
        char replacement = token.charAt(index) == 'A' ? 'B' : 'A';
        String changed = token.substring(0, index) + replacement + token.substring(index + 1);
        assertThrows(JwtException.class, () -> tokens.verifyAndGetMemberId(changed));
    }

    @Test
    void rejectsEmptyOrMalformedInput() {
        assertThrows(JwtException.class, () -> tokens.verifyAndGetMemberId(null));
        assertThrows(JwtException.class, () -> tokens.verifyAndGetMemberId(" "));
        assertThrows(JwtException.class, () -> tokens.verifyAndGetMemberId("invalid"));
        assertThrows(IllegalArgumentException.class, () -> tokens.issueAccessToken(0));
    }

    @Test
    void rejectsWrongIssuerAudienceOrPurpose() {
        rejects(b -> b.issuer("https://another.example"));
        rejects(b -> b.audience(List.of("other-api")));
        rejects(b -> b.claim("token_use", "refresh"));
        rejects(b -> b.claims(c -> c.remove("token_use")));
    }

    @Test
    void rejectsMissingInvalidOrOversizedMemberId() {
        rejects(b -> b.claims(c -> c.remove("sub")));
        rejects(b -> b.subject("0"));
        rejects(b -> b.subject("user"));
        rejects(b -> b.subject("9223372036854775808"));
    }

    @Test
    void rejectsIncompleteOrInvalidLifetime() {
        rejects(b -> b.claims(c -> c.remove("exp")));
        rejects(b -> b.claims(c -> c.remove("iat")));
        rejects(b -> b.issuedAt(NOW.plusSeconds(1)));
        rejects(b -> b.notBefore(NOW.plusSeconds(1)));
        rejects(b -> b.expiresAt(NOW.plusSeconds(1801)));
    }

    @Test
    void rejectsMissingMalformedOrShortKey() {
        assertThrows(IllegalStateException.class, () -> config.jwtSigningKey(""));
        assertThrows(IllegalStateException.class, () -> config.jwtSigningKey("!"));
        String tooShort = Base64.getEncoder().encodeToString(new byte[31]);
        assertThrows(IllegalStateException.class, () -> config.jwtSigningKey(tooShort));
    }

    @Test
    void bindsPropertiesAndCreatesBeansWithoutDatabase() {
        new ApplicationContextRunner()
                .withUserConfiguration(JwtConfig.class)
                .withPropertyValues(
                        "mycloset.jwt.issuer=" + PROPS.issuer(),
                        "mycloset.jwt.audience=" + PROPS.audience(),
                        "mycloset.jwt.access-ttl=30m",
                        "mycloset.jwt.secret-base64=" + Base64.getEncoder().encodeToString(key.getEncoded()))
                .run(context -> {
                    assertNull(context.getStartupFailure());
                    assertEquals(PROPS, context.getBean(JwtProperties.class));
                    JwtTokenService service = context.getBean(JwtTokenService.class);
                    assertEquals(7L, service.verifyAndGetMemberId(service.issueAccessToken(7)));
                });
    }

    // 일부 클레임만 바꿔 정상 키로 서명한다. 서명 검증 이후의 정책을 확인하기 위한 테스트다.
    private void rejects(Consumer<JwtClaimsSet.Builder> change) {
        var claims = JwtClaimsSet.builder().issuer(PROPS.issuer()).audience(List.of(PROPS.audience()))
                .subject("15").issuedAt(NOW).expiresAt(NOW.plusSeconds(1800)).claim("token_use", "access");
        change.accept(claims);
        JwsHeader header = JwsHeader.with(MacAlgorithm.HS256).type("JWT").build();
        String token = encoder.encode(JwtEncoderParameters.from(header, claims.build())).getTokenValue();
        assertThrows(JwtException.class, () -> tokens.verifyAndGetMemberId(token));
    }
}
