package com.mycloset.global.config;

import com.mycloset.global.exception.ErrorCode;
import com.mycloset.global.response.ApiResponse;
import jakarta.servlet.DispatcherType;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.csrf.CsrfException;
import tools.jackson.databind.json.JsonMapper;

import java.io.IOException;
import java.nio.charset.StandardCharsets;

@Configuration(proxyBeanMethods = false)
@EnableWebSecurity
public class SecurityConfig {

    @Bean
    SecurityFilterChain securityFilterChain(HttpSecurity http, JsonMapper json) throws Exception {
        http //기본 로그인 방식 비활성화
            .formLogin(AbstractHttpConfigurer::disable) //	React에서 로그인 화면을 직접 구현
            .httpBasic(AbstractHttpConfigurer::disable) //	JWT 인증 방식 사용 예정
            .logout(AbstractHttpConfigurer::disable) // 갱신 토큰 폐기를 포함한 로그아웃 직접 구현
            .sessionManagement(session -> session
                .sessionCreationPolicy(SessionCreationPolicy.STATELESS)) // Spring Security가 HTTP 세션에 인증 정보를 저장하고 다음 요청에서 재사용하지 않도록 설정
            .csrf(csrf -> csrf.spa())
            .authorizeHttpRequests(auth -> auth
                // 서버 내부의 오류 처리 과정에서 원래 HTTP 상태가 401로 바뀌지 않게 한다.
                .dispatcherTypeMatchers(DispatcherType.ERROR).permitAll()
                .requestMatchers(HttpMethod.GET, "/api/auth/csrf").permitAll()
                .requestMatchers(HttpMethod.POST,
                    "/api/auth/signup", "/api/auth/login").permitAll()
                // 만료된 Access Token 없이 호출한다. 갱신 쿠키 검증은 인증 서비스에서 맡는다.
                .requestMatchers(HttpMethod.POST,
                    "/api/auth/refresh", "/api/auth/logout").permitAll()
                .anyRequest().authenticated())
            .exceptionHandling(errors -> errors
                .authenticationEntryPoint((request, response, exception) -> {
                    response.setHeader(HttpHeaders.WWW_AUTHENTICATE, "Bearer");
                    writeError(response, json, ErrorCode.AUTH_REQUIRED);
                })
                .accessDeniedHandler((request, response, exception) ->
                    writeError(response, json, exception instanceof CsrfException
                        ? ErrorCode.CSRF_INVALID : ErrorCode.ACCESS_DENIED)));

        return http.build();
    }

    private static void writeError(HttpServletResponse response, JsonMapper json,
                                   ErrorCode error) throws IOException {
        response.setStatus(error.getStatus().value());
        response.setContentType(MediaType.APPLICATION_JSON_VALUE);
        response.setCharacterEncoding(StandardCharsets.UTF_8.name());
        response.getWriter().write(json.writeValueAsString(
            ApiResponse.fail(error.name(), error.getMessage())));
    }
}
