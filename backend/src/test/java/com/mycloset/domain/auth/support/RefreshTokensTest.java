package com.mycloset.domain.auth.support;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class RefreshTokensTest {
    /**
     * Refresh Token 생성 및 해시값의 정상 여부를 검증한다.
     *
     * 작성일 2026-12-24
     */
    @Test
    void randomCookieAndStableLookupHash() {

        // 새로운 Refresh Token을 생성한다.
        String raw = RefreshTokens.generate();

        // 생성된 토큰이 정해진 형식에 맞는지 검증한다.
        assertTrue(RefreshTokens.wellFormed(raw));

        // Base64 URL 인코딩 결과가 43글자인지 검증한다.
        assertEquals(43, raw.length());

        // SHA-512 해싱 결과가 64바이트인지 검증한다.
        assertEquals(64, RefreshTokens.hash(raw).length);

        // 동일한 토큰을 해싱하면 동일한 결과가 반환되는지 검증한다.
        assertArrayEquals(
                RefreshTokens.hash(raw),
                RefreshTokens.hash(raw)
        );

        // 새로 생성한 토큰이 기존 토큰과 다른지 검증한다.
        assertFalse(raw.equals(RefreshTokens.generate()));
    }

    /**
     * 잘못된 형식의 Refresh Token을 거절하는지 검증한다.
     *
     * 작성일 2026-12-24
     */
    @Test
    void rejectsMalformedCookieBeforeLookup() {

        // null인 토큰을 거절하는지 확인한다.
        assertFalse(RefreshTokens.wellFormed(null));

        // 공백만 포함된 토큰을 거절하는지 확인한다.
        assertFalse(RefreshTokens.wellFormed(" "));

        // 42글자로 길이가 부족한 토큰을 검증한다.
        assertFalse(RefreshTokens.wellFormed("a".repeat(42)));

        // 44글자로 길이를 초과한 토큰을 검증한다.
        assertFalse(RefreshTokens.wellFormed("a".repeat(44)));

        // 길이는 43글자이지만 허용되지 않은 문자가 포함된 경우를 검증한다.
        assertFalse(
                RefreshTokens.wellFormed("a".repeat(42) + "=")
        );

        // 잘못된 토큰을 해싱하면 지정한 예외가 발생하는지 검증한다.
        assertThrows(
                IllegalArgumentException.class,
                () -> RefreshTokens.hash("bad")
        );
    }
}
