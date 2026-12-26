package com.mycloset.global.config;

import com.mycloset.domain.member.repository.MemberRepository;
import com.mycloset.global.exception.ErrorCode;
import com.mycloset.global.response.ApiResponse;
import com.mycloset.global.security.jwt.ActiveMemberConverter;
import jakarta.servlet.DispatcherType;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.annotation.Order;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.csrf.CsrfException;
import org.springframework.security.web.servlet.util.matcher.PathPatternRequestMatcher;
import org.springframework.security.web.util.matcher.OrRequestMatcher;
import tools.jackson.databind.json.JsonMapper;

import java.io.IOException;
import java.nio.charset.StandardCharsets;

/**
 * 로그인과 갱신 요청을 분리하고 나머지 요청에서는 Bearer JWT를 검증한다.
 * 작성일 2026-12-26
 */
@Configuration(proxyBeanMethods = false)
@EnableWebSecurity
public class SecurityConfig {

    /**
     * 공개 경로 다섯 개에서 만료된 Access Token이 갱신을 막지 않게 한다.
     * 작성일 2026-12-26
     * @param http 공개 경로에 사용할 보안 설정
     * @param json 공통 오류 응답 변환기
     * @return CSRF 검사를 유지하는 공개 인증 필터 체인
     * @throws Exception 필터 체인을 구성할 수 없는 경우
     */
    @Bean
    @Order(1)
    SecurityFilterChain authEndpoints(HttpSecurity http, JsonMapper json) throws Exception {
        var path = PathPatternRequestMatcher.withDefaults();

        // HTTP 메서드와 경로가 모두 일치해야 이 체인을 사용한다.
        http.securityMatcher(new OrRequestMatcher(
                path.matcher(HttpMethod.GET, "/api/auth/csrf"),
                path.matcher(HttpMethod.POST, "/api/auth/signup"),
                path.matcher(HttpMethod.POST, "/api/auth/login"),
                path.matcher(HttpMethod.POST, "/api/auth/refresh"),
                path.matcher(HttpMethod.POST, "/api/auth/logout")
        ));
        common(http, json);

        // POST는 CSRF 필터를 거친다. 갱신 쿠키 검증은 서비스에서 진행한다.
        http.authorizeHttpRequests(auth -> auth.anyRequest().permitAll());
        return http.build();
    }

    /**
     * 공개 목록에 없는 요청에 기존 JWT 검증기와 활성 회원 확인을 적용한다.
     * 작성일 2026-12-26
     * @param http 보호 경로에 사용할 보안 설정
     * @param json 공통 오류 응답 변환기
     * @param decoder JwtConfig에서 생성한 검증기
     * @param members 회원 저장소
     * @return 보호 API 필터 체인
     * @throws Exception 필터 체인을 구성할 수 없는 경우
     */
    @Bean
    @Order(2)
    SecurityFilterChain securityFilterChain(HttpSecurity http, JsonMapper json,
                                            JwtDecoder decoder, MemberRepository members) throws Exception {
        // 공통 보안 설정을 적용한다.
        common(http, json);
        // 요청별 접근 권한을 설정한다.
        http.authorizeHttpRequests(auth -> auth
                // 서버 내부 오류 처리 요청의 기존 상태 코드를 유지한다.
                .dispatcherTypeMatchers(DispatcherType.ERROR).permitAll()
                // 나머지 요청은 인증된 사용자만 접근할 수 있도록 한다.
                .anyRequest().authenticated());

        // Bearer Token 기반 인증 기능을 활성화한다.
        http.oauth2ResourceServer(resource -> resource
                // 인증 실패 시 공통 401 응답을 생성한다.
                .authenticationEntryPoint((request, response, exception) -> unauthorized(response, json))
                // 접근 권한이 없는 경우 공통 403 응답을 생성한다.
                .accessDeniedHandler((request, response, exception) ->
                        writeError(response, json, ErrorCode.ACCESS_DENIED))
                // JWT 인증 방식을 지정한다.
                .jwt(jwt -> jwt
                        // 서명, 발급자, 대상, 시간, 용도와 회원 번호를 검증한다.
                        .decoder(decoder)
                        // 검증을 통과한 토큰에 한해 현재 회원 상태를 조회한다.
                        .jwtAuthenticationConverter(new ActiveMemberConverter(members))));
        return http.build();
    }

    /**
     * 두 필터 체인의 세션 정책과 CSRF 및 오류 처리 형식을 통일한다.
     * 작성일 2026-12-26
     * @param http 적용할 보안 설정
     * @param json 공통 오류 응답 변환기
     * @throws Exception 보안 설정에 실패한 경우
     */
    private static void common(
            HttpSecurity http,
            JsonMapper json
    ) throws Exception {

        // Spring Security 기본 로그인 화면을 비활성화한다.
        http.formLogin(AbstractHttpConfigurer::disable)
                // HTTP Basic 인증 방식을 비활성화한다.
                .httpBasic(AbstractHttpConfigurer::disable)
                // Spring Security 기본 로그아웃 기능을 비활성화한다.
                .logout(AbstractHttpConfigurer::disable)
                // HTTP 세션에 인증 정보를 저장하지 않도록 설정한다.
                .sessionManagement(session ->
                        session.sessionCreationPolicy(
                                SessionCreationPolicy.STATELESS
                        )
                )
                // React와 같은 SPA 환경에 맞는 CSRF 보호를 적용한다.
                .csrf(csrf -> csrf.spa())
                // Spring Security에서 발생한 인증 및 접근 거부 예외를 처리한다.
                .exceptionHandling(errors -> errors
                        // 인증되지 않은 사용자의 접근을 처리한다.
                        .authenticationEntryPoint(
                                (request, response, exception) ->
                                        unauthorized(response, json)
                        )
                        // 접근 권한 부족 또는 CSRF 검증 실패를 처리한다.
                        .accessDeniedHandler(
                                (request, response, exception) ->
                                        writeError(
                                                response,
                                                json,
                                                exception instanceof CsrfException
                                                        ? ErrorCode.CSRF_INVALID
                                                        : ErrorCode.ACCESS_DENIED
                                        )
                        )
                );
    }

    /**
     * 토큰이 없거나 인증이 거절된 경우 동일한 401을 반환한다.
     * 작성일 2026-12-26
     *
     * @param response HTTP 응답 객체
     * @param json JSON 변환 객체
     * @throws IOException 응답 출력 실패
     */
    private static void unauthorized(HttpServletResponse response, JsonMapper json) throws IOException {
        // Bearer 인증이 필요하다는 정보를 응답 헤더에 설정한다.
        response.setHeader(
                HttpHeaders.WWW_AUTHENTICATE,
                "Bearer"
        );
        // 프로젝트 공통 인증 실패 응답을 작성한다.
        writeError(response, json, ErrorCode.AUTH_REQUIRED);
    }

    /**
     * Spring Security에서 발생한 오류를
     * 프로젝트 공통 JSON 응답 형식으로 변환한다.
     * 작성일 2026-12-26
     *
     * @param response HTTP 응답 객체
     * @param json JSON 변환 객체
     * @param error 프로젝트 공통 오류 코드
     * @throws IOException 응답 출력 실패
     */
    private static void writeError(
            HttpServletResponse response,
            JsonMapper json,
            ErrorCode error
    ) throws IOException {
        // ErrorCode에 정의된 HTTP 상태 코드를 설정한다.
        response.setStatus(error.getStatus().value());
        // 응답 데이터 형식을 JSON으로 설정한다.
        response.setContentType(
                MediaType.APPLICATION_JSON_VALUE
        );
        // 한글 메시지가 깨지지 않도록 UTF-8로 설정한다.
        response.setCharacterEncoding(
                StandardCharsets.UTF_8.name()
        );
        // 공통 실패 응답 객체를 JSON 문자열로 변환하여 출력한다.
        response.getWriter().write(
                // Java 객체를 JSON 문자열로 직렬화한다.
                json.writeValueAsString(
                        // 프로젝트 공통 실패 응답 객체를 생성한다.
                        ApiResponse.fail(
                                error.name(),
                                error.getMessage()
                        )
                )
        );
    }
}
