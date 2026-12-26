package com.mycloset.domain.auth.dto.response;

/**
 * 로그인 및 토큰 갱신 성공 시 전달하는 응답 DTO
 *
 * 작성일 2026-12-24
 */
public record AccessTokenResponse(String accessToken, long expiresIn) {

    /**
     * 로그 출력 시 Access Token 노출을 방지한다.
     *
     * 작성일 2026-12-24
     *
     * @return 민감한 정보가 제거된 문자열
     */
    @Override
    public String toString() {
        return "AccessTokenResponse[redacted]";
    }
}
