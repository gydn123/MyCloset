package com.mycloset.domain.auth.controller;

import com.mycloset.domain.auth.dto.request.LoginRequest;
import com.mycloset.domain.auth.dto.response.AccessTokenResponse;
import com.mycloset.domain.auth.service.IssuedTokens;
import com.mycloset.domain.auth.service.LoginService;
import com.mycloset.domain.auth.service.RefreshSessionService;
import com.mycloset.global.exception.ErrorCode;
import com.mycloset.global.response.ApiResponse;
import com.mycloset.global.security.jwt.JwtProperties;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;

import java.time.Clock;
import java.time.Duration;
import java.util.Set;

/**
 * 로그인, 토큰 갱신, 로그아웃 API를 처리하는 Controller
 *
 * 작성일 2026-12-24
 */
// REST API 요청을 처리하고 응답 객체를 JSON 등으로 변환한다.
@RestController
@RequestMapping("/api/auth")
public class SessionController {
    private static final String COOKIE = "MC_REFRESH";

    // 로컬 환경에서 사용할 루프백 IP 주소를 정의한다.
    private static final Set<String> LOOPBACK = Set.of("127.0.0.1", "::1", "0:0:0:0:0:0:0:1");

    // 이메일과 비밀번호 인증을 담당하는 서비스
    private final LoginService loginService;

    // 토큰 갱신 및 로그아웃을 담당하는 서비스
    private final RefreshSessionService sessions;

    // JWT 설정 정보를 관리하는 객체
    private final JwtProperties jwt;

    // 현재 시간을 제공하는 객체
    private final Clock clock;

    // 로컬 HTTP 환경 허용 여부
    private final boolean localHttp;

    public SessionController(LoginService loginService, RefreshSessionService sessions,
                             JwtProperties jwt, Clock clock,
                             @Value("${MYCLOSET_LOCAL_HTTP:false}") boolean localHttp) {
        this.loginService = loginService;
        this.sessions = sessions;
        this.jwt = jwt;
        this.clock = clock;
        this.localHttp = localHttp;
    }

    /**
     * 이메일과 비밀번호로 로그인 요청을 처리한다.
     *
     * 작성일 2026-12-24
     *
     * @param input 로그인 요청 DTO
     * @param request HTTP 요청 정보
     * @return 로그인 성공 또는 실패 응답
     */
    @PostMapping("/login")
    public ResponseEntity<ApiResponse<AccessTokenResponse>> login(
            @Valid @RequestBody LoginRequest input, HttpServletRequest request) {
        // 이메일과 비밀번호를 검증한다.
        return loginService.login(input)

                // 인증에 성공하면 토큰과 쿠키를 포함한 응답을 생성한다.
                .map(tokens -> success(tokens, request))

                // 인증에 실패하면 401 응답을 생성한다.
                .orElseGet(() -> denied(request, false));
    }

    /**
     * Refresh Token을 검증하고 새로운 토큰을 발급한다.
     *
     * 작성일 2026-12-24
     *
     * @param raw 쿠키에서 전달받은 Refresh Token
     * @param request HTTP 요청 정보
     * @return 토큰 갱신 성공 또는 실패 응답
     */
    @PostMapping("/refresh")
    public ResponseEntity<ApiResponse<AccessTokenResponse>> refresh(

            // MC_REFRESH 쿠키를 읽고 쿠키가 없으면 null을 전달한다.
            @CookieValue(name = COOKIE, required = false) String raw,

            // 현재 HTTP 요청 정보를 전달받는다.
            HttpServletRequest request
    ) {

        // 기존 Refresh Token을 검증하고 새로운 토큰을 발급한다.
        return sessions.rotate(raw)

                // 갱신 성공 시 새로운 토큰과 쿠키를 반환한다.
                .map(tokens -> success(tokens, request))

                // 갱신 실패 시 기존 쿠키를 삭제하고 401을 반환한다.
                .orElseGet(() -> denied(request, true));
    }

    /**
     * 현재 로그인 세션을 폐기하고 브라우저의 쿠키를 제거한다.
     *
     * 작성일 2026-12-24
     *
     * @param raw Refresh Token 원본
     * @param request HTTP 요청 정보
     * @return 본문이 없는 로그아웃 성공 응답
     */
    @PostMapping("/logout")
    public ResponseEntity<Void> logout(

            // Refresh Token 쿠키를 가져온다.
            @CookieValue(name = COOKIE, required = false) String raw,

            // 현재 HTTP 요청 정보를 전달받는다.
            HttpServletRequest request
    ) {

        // DB에서 현재 로그인 묶음의 갱신 세션을 폐기한다.
        sessions.logout(raw);

        // HTTP 204 상태 코드를 설정한다.
        return ResponseEntity.noContent()

                // 응답 캐시 저장을 방지한다.
                .cacheControl(CacheControl.noStore())

                // 쿠키의 유효기간을 0초로 설정해 제거한다.
                .header(
                        HttpHeaders.SET_COOKIE,
                        cookie("", 0, request)
                )

                // 응답 본문 없이 HTTP 응답을 완성한다.
                .build();
    }

    /**
     * Access Token을 응답 본문에 담고 Refresh Token 쿠키를 생성한다.
     *
     * 작성일 2026-12-24
     *
     * @param tokens 발급된 토큰 정보
     * @param request HTTP 요청 정보
     * @return 토큰과 쿠키가 포함된 성공 응답
     */
    private ResponseEntity<ApiResponse<AccessTokenResponse>> success(
            IssuedTokens tokens, HttpServletRequest request) {

        // 현재 시간부터 Refresh Token 만료 시각까지 남은 초를 계산한다.
        long seconds = Math.max(0L, Duration.between(clock.instant(), tokens.refreshExpiresAt()).getSeconds());

        // 프론트엔드에 전달할 Access Token 응답 DTO를 생성한다.
        var data = new AccessTokenResponse(tokens.accessToken(), jwt.accessTtl().toSeconds());
        return ResponseEntity.ok().cacheControl(CacheControl.noStore())
                .header(HttpHeaders.SET_COOKIE, cookie(tokens.refreshToken(), seconds, request))
                .body(ApiResponse.ok(data));
    }

    /**
     * 인증 실패 응답을 생성하고 필요한 경우 쿠키를 제거한다.
     *
     * 작성일 2026-12-24
     *
     * @param request HTTP 요청 정보
     * @param clearCookie 기존 쿠키 삭제 여부
     * @return 인증 실패 응답
     */
    private ResponseEntity<ApiResponse<AccessTokenResponse>> denied(
            HttpServletRequest request,
            boolean clearCookie
    ) {

        // 프로젝트에서 정의한 인증 필요 에러 코드를 가져온다.
        ErrorCode error = ErrorCode.AUTH_REQUIRED;

        // HTTP 401 상태 코드와 캐시 방지 설정을 적용한다.
        var response = ResponseEntity
                .status(error.getStatus())
                .cacheControl(CacheControl.noStore());

        // 기존 Refresh Token 쿠키 삭제가 필요한지 확인한다.
        if (clearCookie) {

            // 빈 문자열과 유효기간 0을 설정해 쿠키를 제거한다.
            response.header(
                    HttpHeaders.SET_COOKIE,
                    cookie("", 0, request)
            );
        }

        // 프로젝트 공통 실패 응답을 반환한다.
        return response.body(
                ApiResponse.fail(
                        error.name(),
                        error.getMessage()
                )
        );
    }

    /**
     * Refresh Token 저장 및 삭제에 사용할 쿠키를 생성한다.
     *
     * 작성일 2026-12-24
     *
     * @param value 쿠키에 저장할 Refresh Token
     * @param seconds 쿠키 유효기간
     * @param request HTTP 요청 정보
     * @return Set-Cookie 헤더에 사용할 문자열
     */
    private String cookie(
            String value,
            long seconds,
            HttpServletRequest request
    ) {

        // 로컬 HTTP 개발 환경으로 명시적으로 설정했는지 확인한다.
        boolean development = localHttp

                // 현재 요청이 HTTPS가 아닌지 확인한다.
                && !request.isSecure()

                // 요청을 보낸 상대방이 로컬 주소인지 확인한다.
                && LOOPBACK.contains(request.getRemoteAddr())

                // 요청 대상 호스트도 로컬 주소인지 확인한다.
                && (
                LOOPBACK.contains(request.getServerName())
                        || "localhost".equalsIgnoreCase(request.getServerName())
                        || "[::1]".equals(request.getServerName())
        );

        // 쿠키 이름과 값을 설정한다.
        return ResponseCookie.from(COOKIE, value)

                // JavaScript에서 쿠키를 직접 읽지 못하도록 설정한다.
                .httpOnly(true)

                // 로컬 HTTP 개발 환경을 제외하고 Secure를 활성화한다.
                .secure(!development)

                // 다른 사이트에서 시작된 요청에 쿠키 전송을 제한한다.
                .sameSite("Strict")

                // 쿠키가 전송되는 요청 경로를 지정한다.
                .path("/api/auth")

                // 쿠키의 유효기간을 초 단위로 설정한다.
                .maxAge(seconds)

                // ResponseCookie 객체를 생성한다.
                .build()

                // HTTP 응답 헤더에 사용할 문자열로 변환한다.
                .toString();
    }
}
