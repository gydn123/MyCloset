package com.mycloset.global.security.jwt;

import javax.crypto.SecretKey;
import javax.crypto.spec.SecretKeySpec;
import java.util.Arrays;
import java.util.Base64;

final class JwtSigningKey {

    private JwtSigningKey() {
    }

    static SecretKey decode(String base64) {
        if (base64 == null || base64.isBlank()) {
            throw new IllegalStateException("JWT_SECRET_BASE64 설정이 필요합니다. backend/.env를 확인해 주세요.");
        }
        byte[] bytes;
        try {
            bytes = Base64.getDecoder().decode(base64);
        } catch (IllegalArgumentException ex) {
            throw new IllegalStateException("JWT_SECRET_BASE64 값의 Base64 형식을 확인해 주세요.");
        }
        try {
            if (bytes.length < 32) {
                throw new IllegalStateException("JWT 서명 키는 최소 32바이트여야 합니다.");
            }
            return new SecretKeySpec(bytes, "HmacSHA256");
        } finally {
            Arrays.fill(bytes, (byte) 0);
        }
    }
}
