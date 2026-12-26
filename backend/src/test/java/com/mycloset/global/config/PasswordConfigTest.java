package com.mycloset.global.config;

import com.mycloset.domain.auth.entity.LoginAccount;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.password.PasswordEncoder;

import static org.junit.jupiter.api.Assertions.*;

class PasswordConfigTest {

    private final PasswordEncoder encoder = new PasswordConfig().passwordEncoder();
    private static final String SAMPLE = "테스트 전용 비밀번호 42!";

    @Test
    @DisplayName("Argon2id 인코딩 결과는 DB의 VARCHAR(255)에 들어간다")
    void fitsColumn() {
        String encoded = encoder.encode(SAMPLE);
        assertTrue(encoded.startsWith("$argon2id$"));
        assertTrue(encoded.length() <= 255);
        assertNotEquals(SAMPLE, encoded);
    }

    @Test
    @DisplayName("같은 비밀번호도 매번 다른 솔트로 해시되며 두 값 모두 검증된다")
    void differentSalt() {
        String first = encoder.encode(SAMPLE);
        String second = encoder.encode(SAMPLE);
        assertNotEquals(first, second);
        assertTrue(encoder.matches(SAMPLE, first));
        assertTrue(encoder.matches(SAMPLE, second));
    }

    @Test
    @DisplayName("회원 ID와 이메일을 보관하고 정확한 비밀번호만 허용한다")
    void verifiesPassword() {
        LoginAccount account = LoginAccount.email(7L, "member@example.com", SAMPLE, encoder);
        assertEquals(Long.valueOf(7L), account.getMemberId());
        assertEquals("EMAIL", account.getProvider());
        assertEquals("member@example.com", account.getSubject());
        assertTrue(account.matchesPassword(SAMPLE, encoder));
        assertFalse(account.matchesPassword(SAMPLE + " ", encoder));
    }

    @Test
    @DisplayName("회원 ID가 없으면 로그인 계정을 만들 수 없다")
    void rejectsMissingMemberId() {
        assertThrows(IllegalArgumentException.class,
            () -> LoginAccount.email(null, "member@example.com", SAMPLE, encoder));
    }
}
