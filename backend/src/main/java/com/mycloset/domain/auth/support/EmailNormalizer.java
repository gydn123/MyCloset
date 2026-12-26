package com.mycloset.domain.auth.support;

import java.util.Locale;

public final class EmailNormalizer {

    private EmailNormalizer() {
    }

    // 가입과 로그인에 동일한 기준을 사용한다. null은 요청 DTO의 @NotBlank에서 처리한다.
    public static String normalize(String value) {
        return value == null ? null : value.strip().toLowerCase(Locale.ROOT);
    }
}
