package com.mycloset.domain.auth.service;

import com.mycloset.domain.auth.dto.request.SignupRequest;
import com.mycloset.domain.auth.dto.response.SignupResponse;
import com.mycloset.domain.auth.entity.LoginAccount;
import com.mycloset.domain.auth.repository.LoginAccountRepository;
import com.mycloset.domain.member.entity.Member;
import com.mycloset.domain.member.repository.MemberRepository;
import com.mycloset.global.exception.BusinessException;
import com.mycloset.global.exception.ErrorCode;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;

@Service
@RequiredArgsConstructor
public class SignupService {

    private final MemberRepository members;
    private final LoginAccountRepository accounts;
    private final PasswordEncoder encoder;

    @Transactional
    public SignupResponse signup(SignupRequest request) {

        // 1. 이메일 중복 확인
        if (accounts.existsByProviderAndSubject("EMAIL", request.email())) {
            throw new BusinessException(ErrorCode.EMAIL_EXISTS);
        }

        // 2. 회원 생성 및 저장
        Member member = members.save(Member.register(request.nickname(), Instant.now()));

        // 기존 email()에서 encode를 한 번 수행한다.
        // 3. 로그인 계정 생성
        LoginAccount account = LoginAccount.email(
                member.getId(), request.email(), request.password(), encoder);

        try {
            // 중복 확인 이후 동시에 가입한 요청의 UNIQUE 위반도 여기서 확인한다.
            // 4. 로그인 계정 저장
            accounts.saveAndFlush(account);
        } catch (DataIntegrityViolationException ex) {
            if (EmailUniqueViolation.matches(ex)) {
                throw new BusinessException(ErrorCode.EMAIL_EXISTS);
            }
            throw ex;
        }
        return new SignupResponse(member.getId());
    }
}
