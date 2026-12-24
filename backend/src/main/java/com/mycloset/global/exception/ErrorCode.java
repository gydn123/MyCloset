package com.mycloset.global.exception;

import lombok.Getter;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;

@Getter
@RequiredArgsConstructor
public enum ErrorCode {

    INVALID_FIELD(HttpStatus.BAD_REQUEST, "요청 값을 확인해 주세요."),
    RESOURCE_NOT_FOUND(HttpStatus.NOT_FOUND, "요청한 정보를 찾을 수 없습니다."),
    METHOD_NOT_ALLOWED(HttpStatus.METHOD_NOT_ALLOWED, "지원하지 않는 요청 방식입니다."),
    EMAIL_EXISTS(HttpStatus.CONFLICT, "이미 사용 중인 이메일입니다."),
    INTERNAL_SERVER_ERROR(HttpStatus.INTERNAL_SERVER_ERROR, "서버 오류가 발생했습니다."),

    AUTH_REQUIRED(
            HttpStatus.UNAUTHORIZED,
    "로그인이 필요합니다."
    ),

    ACCESS_DENIED(
            HttpStatus.FORBIDDEN,
    "접근 권한이 없습니다."
    ),

    CSRF_INVALID(
            HttpStatus.FORBIDDEN,
    "CSRF 토큰을 확인해 주세요."
    );

    private final HttpStatus status;
    private final String message;
}
