package com.mycloset.domain.member.entity;

import jakarta.persistence.*;
import lombok.AccessLevel;
import lombok.Getter;
import lombok.NoArgsConstructor;
import org.hibernate.annotations.Nationalized;

import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;

@Entity
@Table(name = "`MEMBER`", schema = "dbo")
@Getter
@NoArgsConstructor(access = AccessLevel.PROTECTED)
public class Member {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Nationalized
    @Column(name = "nickname", nullable = false, length = 50)
    private String nickname;

    @Enumerated(EnumType.STRING)
    @Column(name = "preference_type", length = 20)
    private PreferenceType preferenceType;

    @Column(name = "region_code", length = 40)
    private String regionCode;

    // 옷장 변경 감지용 값이다. JPA의 낙관적 잠금 버전과 용도가 다르다.
    @Column(name = "wardrobe_version", nullable = false)
    private long wardrobeVersion;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 20)
    private MemberStatus status;

    @Column(name = "created_at", nullable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt;

    @Column(name = "deleted_at")
    private LocalDateTime deletedAt;

    public static Member register(String nickname, Instant now) {
        if (nickname == null || nickname.isBlank() || nickname.length() > 50) {
            throw new IllegalArgumentException("닉네임은 공백이 아닌 문자로 1~50자까지 입력해 주세요.");
        }
        Member member = new Member();
        member.nickname = nickname.strip();
        member.status = MemberStatus.ACTIVE;
        member.wardrobeVersion = 0L;
        member.createdAt = LocalDateTime.ofInstant(now, ZoneOffset.UTC)
                .truncatedTo(ChronoUnit.MILLIS);
        member.updatedAt = member.createdAt;
        return member;
    }
}
