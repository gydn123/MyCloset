package com.mycloset.domain.auth.entity;

import jakarta.persistence.*;
import lombok.AccessLevel;
import lombok.Getter;
import lombok.NoArgsConstructor;
import org.hibernate.annotations.Nationalized;
import org.springframework.security.crypto.password.PasswordEncoder;

@Entity
@Table(name = "LOGIN_ACCOUNT", schema = "dbo")
@Getter
@NoArgsConstructor(access = AccessLevel.PROTECTED)
public class LoginAccount {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "member_id", nullable = false, updatable = false)
    private Long memberId;

    @Column(name = "provider", nullable = false, length = 20, updatable = false)
    private String provider;

    @Nationalized
    @Column(name = "subject", nullable = false, length = 320)
    private String subject;

    // 해시를 응답 DTO에 실수로 복사하지 않도록 getter를 만들지 않는다.
    @Getter(AccessLevel.NONE)
    @Column(name = "password_hash", nullable = false, length = 255)
    private String passwordHash;

    // 서비스가 가입과 로그인에 동일한 이메일 정규화 규칙을 적용한다.
    public static LoginAccount email(Long memberId, String normalizedEmail,
                                     CharSequence rawPassword, PasswordEncoder encoder) {
        if (memberId == null || memberId <= 0) {
            throw new IllegalArgumentException("저장된 회원 ID가 필요합니다.");
        }
        if (normalizedEmail == null || normalizedEmail.isBlank() || normalizedEmail.length() > 320) {
            throw new IllegalArgumentException("이메일을 확인해 주세요.");
        }
        if (rawPassword == null || rawPassword.isEmpty()) {
            throw new IllegalArgumentException("비밀번호를 입력해 주세요.");
        }
        LoginAccount account = new LoginAccount();
        account.memberId = memberId;
        account.provider = "EMAIL";
        account.subject = normalizedEmail;
        account.passwordHash = encoder.encode(rawPassword);
        return account;
    }

    public boolean matchesPassword(CharSequence rawPassword, PasswordEncoder encoder) {
        return encoder.matches(rawPassword, passwordHash);
    }
}
