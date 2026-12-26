package com.mycloset.domain.auth.support;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.util.Base64;
import java.util.regex.Pattern;

public final class RefreshTokens {
    private static final SecureRandom RANDOM = new SecureRandom();
    private static final Pattern FORMAT = Pattern.compile("[A-Za-z0-9_-]{43}");

    private RefreshTokens() {}

    public static String generate() {
        byte[] secret = new byte[32];
        RANDOM.nextBytes(secret);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(secret);
    }

    public static boolean wellFormed(String raw) {
        return raw != null && raw.length() == 43 && FORMAT.matcher(raw).matches();
    }

    // 고엔트로피 난수 토큰을 인덱스로 조회하기 위한 고정 길이 해시다.
    // 사람이 입력한 비밀번호는 기존 PasswordEncoder로 처리한다.
    public static byte[] hash(String raw) {
        if (!wellFormed(raw)) {
            throw new IllegalArgumentException("갱신 토큰 형식 오류");
        }
        try {
            return MessageDigest.getInstance("SHA-512")
                    .digest(raw.getBytes(StandardCharsets.US_ASCII));
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("SHA-512를 사용할 수 없습니다.", ex);
        }
    }
}
