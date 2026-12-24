package com.mycloset.domain.auth.service;

import com.mycloset.domain.auth.dto.request.SignupRequest;
import com.mycloset.domain.auth.entity.LoginAccount;
import com.mycloset.domain.auth.repository.LoginAccountRepository;
import com.mycloset.domain.member.entity.Member;
import com.mycloset.domain.member.repository.MemberRepository;
import com.mycloset.global.exception.BusinessException;
import com.mycloset.global.exception.ErrorCode;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.sql.SQLException;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class SignupServiceTest {

    private final MemberRepository members = mock(MemberRepository.class);
    private final LoginAccountRepository accounts = mock(LoginAccountRepository.class);
    private final PasswordEncoder encoder = mock(PasswordEncoder.class);
    private final SignupService service = new SignupService(members, accounts, encoder);
    private final SignupRequest request = new SignupRequest(
            " Member@Example.COM ", "test-only password 42!", "옷장지기");

    @Test
    void rejectsExistingAccountBeforeCreatingMember() {
        when(accounts.existsByProviderAndSubject("EMAIL", "member@example.com")).thenReturn(true);
        var error = assertThrows(BusinessException.class, () -> service.signup(request));
        assertEquals(ErrorCode.EMAIL_EXISTS, error.getErrorCode());
        verifyNoInteractions(members, encoder);
        verify(accounts, never()).saveAndFlush(any(LoginAccount.class));
    }

    @Test
    void mapsDuplicateIfAnotherSignupWinsTheRace() {
        failDuringAccountInsert("UQ_LOGIN_ACCOUNT_0");
        var error = assertThrows(BusinessException.class, () -> service.signup(request));
        assertEquals(ErrorCode.EMAIL_EXISTS, error.getErrorCode());
        verify(encoder, times(1)).encode(request.password());
    }

    @Test
    void otherConstraintsAreNotEmailConflicts() {
        var expected = failDuringAccountInsert("PK_LOGIN_ACCOUNT");
        var thrown = assertThrows(DataIntegrityViolationException.class, () -> service.signup(request));
        assertSame(expected, thrown);
    }

    private DataIntegrityViolationException failDuringAccountInsert(String constraint) {
        Member saved = mock(Member.class);
        when(saved.getId()).thenReturn(17L);
        when(members.save(any(Member.class))).thenReturn(saved);
        when(encoder.encode(request.password())).thenReturn("test-hash");
        SQLException sql = new SQLException("Violation of UNIQUE KEY constraint '" + constraint + "'.",
                "23000", 2627);
        var error = new DataIntegrityViolationException("test", sql);
        when(accounts.saveAndFlush(any(LoginAccount.class))).thenThrow(error);
        return error;
    }
}
