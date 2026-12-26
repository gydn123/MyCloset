package com.mycloset.domain.auth.entity;

import jakarta.persistence.*;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;

import java.time.LocalDateTime;
import java.util.UUID;

@Entity
@Table(name = "REFRESH_SESSION", schema = "dbo")
public class RefreshSession {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "member_id", nullable = false, updatable = false)
    private Long memberId;

    @JdbcTypeCode(SqlTypes.CHAR)
    @Column(name = "family_id", nullable = false, updatable = false, columnDefinition = "uniqueidentifier")
    private UUID familyId;

    @Column(name = "token_hash", nullable = false, updatable = false, length = 64)
    private byte[] tokenHash;

    @Column(name = "created_at", nullable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "expires_at", nullable = false, updatable = false)
    private LocalDateTime expiresAt;

    @Column(name = "revoked_at")
    private LocalDateTime revokedAt;

    protected RefreshSession() {}

    public static RefreshSession issue(long memberId, UUID familyId, byte[] hash,
                                       LocalDateTime now, LocalDateTime expiresAt) {
        if (memberId < 1 || familyId == null || hash == null || hash.length != 64
                || !expiresAt.isAfter(now) || expiresAt.isAfter(now.plusDays(14))) {
            throw new IllegalArgumentException("갱신 세션 생성 조건을 확인하세요.");
        }
        RefreshSession session = new RefreshSession();
        session.memberId = memberId;
        session.familyId = familyId;
        session.tokenHash = hash.clone();
        session.createdAt = now;
        session.expiresAt = expiresAt;
        return session;
    }

    public Long getId() { return id; }
    public Long getMemberId() { return memberId; }
    public UUID getFamilyId() { return familyId; }
    public LocalDateTime getExpiresAt() { return expiresAt; }
    public boolean isRevoked() { return revokedAt != null; }
}
