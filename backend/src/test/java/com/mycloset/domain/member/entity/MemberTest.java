package com.mycloset.domain.member.entity;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.time.LocalDateTime;

import static org.junit.jupiter.api.Assertions.*;

class MemberTest {
    private static final Instant NOW = Instant.parse("2026-12-23T03:04:05.123456Z");

    @Test
    @DisplayName("신규 회원은 활성 상태이며 가입 시각은 UTC 밀리초 단위로 저장한다")
    void newMember() {
        Member member = Member.register("  옷장지기  ", NOW);
        assertNull(member.getId());
        assertEquals("옷장지기", member.getNickname());
        assertEquals(MemberStatus.ACTIVE, member.getStatus());
        assertEquals(0L, member.getWardrobeVersion());
        assertNull(member.getPreferenceType());
        assertNull(member.getRegionCode());
        assertNull(member.getDeletedAt());
        assertEquals(LocalDateTime.parse("2026-12-23T03:04:05.123"), member.getCreatedAt());
        assertEquals(member.getCreatedAt(), member.getUpdatedAt());
    }

    @Test
    @DisplayName("빈 닉네임과 컬럼 길이를 초과하는 닉네임을 거절한다")
    void invalidNickname() {
        assertThrows(IllegalArgumentException.class, () -> Member.register("  ", NOW));
        assertThrows(IllegalArgumentException.class, () -> Member.register("가".repeat(51), NOW));
    }
}
