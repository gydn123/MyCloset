package com.mycloset.domain.auth.dto.request;

import com.fasterxml.jackson.annotation.JsonIgnore;
import com.fasterxml.jackson.annotation.JsonProperty;
import com.mycloset.domain.auth.support.EmailNormalizer;
import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record SignupRequest(
        @NotBlank @Email @Size(max = 320) String email,
        @NotBlank @JsonProperty(access = JsonProperty.Access.WRITE_ONLY) String password,
        @NotBlank @Size(max = 50) String nickname
) {
    // record의 기본 생성자에서 필드에 값이 할당되기 전에 입력을 정리한다.
    public SignupRequest {
        email = EmailNormalizer.normalize(email);
        nickname = nickname == null ? null : nickname.strip();
    }

    @JsonIgnore
    @AssertTrue(message = "비밀번호는 15~128자로 입력해 주세요.")
    public boolean isPasswordLengthValid() {
        if (password == null) {
            return true; // null 여부는 @NotBlank가 판단한다.
        }
        int length = password.codePointCount(0, password.length());
        return length >= 15 && length <= 128;
    }

    // record가 자동 생성하는 toString()에는 기본적으로 비밀번호도 포함된다.
    @Override
    public String toString() {
        return "SignupRequest[redacted]";
    }
}
