package com.mycloset.domain.auth.service;

import com.mycloset.domain.auth.dto.request.LoginRequest;
import com.mycloset.domain.auth.entity.LoginAccount;
import com.mycloset.domain.auth.repository.LoginAccountRepository;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;

import java.util.Optional;
import java.util.UUID;

/**
 * 이메일 기반 로그인 인증을 처리하는 서비스
 *
 * 작성일 2026-12-24
 */
@Service
public class LoginService {
    // 회원 로그인 계정 조회를 담당하는 Repository
    private final LoginAccountRepository accounts;

    // 로그인 성공 후 토큰 발급 및 세션 생성을 담당하는 Service
    private final RefreshSessionService sessions;

    // 비밀번호 해싱 및 검증을 담당하는 객체
    private final PasswordEncoder encoder;

    // 미가입 이메일 요청에서도 비밀번호 검증 연산을 수행하기 위한 해시값
    private final String dummyHash;

    /**
     * 로그인 서비스의 의존성을 주입받고 검증용 해시값을 생성한다.
     *
     * 작성일 2026-12-24
     *
     * @param accounts 로그인 계정 Repository
     * @param sessions 갱신 세션 Service
     * @param encoder 비밀번호 인코더
     */
    public LoginService(LoginAccountRepository accounts, RefreshSessionService sessions,
                        PasswordEncoder encoder) {
        this.accounts = accounts;
        this.sessions = sessions;
        this.encoder = encoder;
        // 임의의 문자열 생성, Argon2를 이용해 해시값 생성
        this.dummyHash = encoder.encode(UUID.randomUUID().toString());
    }

    /**
     * 이메일과 비밀번호를 검증하고 로그인 세션을 생성한다.
     *
     * 작성일 2026-12-24
     *
     * @param input 로그인 요청 정보
     * @return 인증 성공 시 발급된 토큰 정보
     */
    // 느린 비밀번호 검사는 회원 잠금을 얻기 전에 수행한다.
    public Optional<IssuedTokens> login(LoginRequest input) {
        LoginAccount account = accounts.findByProviderAndSubject("EMAIL", input.email()).orElse(null);
        if (account == null) {
            // 미등록 이메일도 같은 종류의 비밀번호 검증 연산을 수행한다.
            encoder.matches(input.password(), dummyHash);
            return Optional.empty();
        }
        if (!account.matchesPassword(input.password(), encoder)) {
            return Optional.empty();
        }

        // 회원 상태를 확인하고 Access Token과 Refresh Token을 발급한다.
        return sessions.start(account.getMemberId());
    }
}
