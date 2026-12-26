package com.mycloset.domain.auth.dto.request;

import com.fasterxml.jackson.annotation.JsonProperty;
import com.mycloset.domain.auth.support.EmailNormalizer;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record LoginRequest(
        @NotBlank @Email @Size(max = 320) String email,
        @NotBlank @Size(max = 256) @JsonProperty(access = JsonProperty.Access.WRITE_ONLY) String password
) {
    /**
     * 로그인 요청 객체 생성 시 이메일을 정규화한다.
     *
     * 작성일 2026-12-24
     */
    public LoginRequest {
        email = EmailNormalizer.normalize(email);
    }

    /**
     * 로그에 로그인 정보가 노출되는 것을 방지한다.
     *
     * 작성일 2026-12-24
     *
     * @return 민감한 정보가 제거된 문자열
     */
    @Override
    public String toString() {
        return "LoginRequest[redacted]";
    }
}
