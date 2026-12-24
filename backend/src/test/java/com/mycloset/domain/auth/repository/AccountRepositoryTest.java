package com.mycloset.domain.auth.repository;

import com.mycloset.domain.auth.entity.LoginAccount;
import com.mycloset.domain.member.entity.Member;
import com.mycloset.domain.member.entity.MemberStatus;
import com.mycloset.domain.member.repository.MemberRepository;
import com.mycloset.global.config.PasswordConfig;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.context.annotation.Import;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.time.Instant;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

@DataJpaTest(properties = {
    "spring.jpa.hibernate.ddl-auto=none",
    "spring.sql.init.mode=never",
    "spring.flyway.enabled=false",
    "spring.liquibase.enabled=false"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Import(PasswordConfig.class)
@EnabledIfEnvironmentVariable(named = "MYCLOSET_TEST_DB", matches = ".+")
class AccountRepositoryTest {

    private static final String PROVIDER = "EMAIL";
    private static final String SAMPLE = "테스트 전용 비밀번호 42!";
    private final String email = "repo-" + UUID.randomUUID() + "@example.com";

    @Autowired
    MemberRepository members;

    @Autowired
    LoginAccountRepository accounts;

    @Autowired
    PasswordEncoder encoder;

    @Autowired
    EntityManager em;

    @BeforeEach
    void verifyDatabaseName() {
        // 환경변수는 연결 주소를 바꾸지 않는다. 쓰기 전에 선택한 DB 이름과 대조한다.
        Object actual = em.createNativeQuery("SELECT DB_NAME()").getSingleResult();
        assertEquals(System.getenv("MYCLOSET_TEST_DB"), actual, "테스트 대상 DB 이름이 다릅니다.");
    }

    @Test
    @DisplayName("회원 저장 후 DB에서 닉네임, 상태, 가입 시각을 다시 읽는다")
    void saveAndReloadMember() {
        Member saved = members.saveAndFlush(Member.register("  옷장지기  ", Instant.now()));
        Long id = saved.getId();
        assertNotNull(id);
        em.clear(); // 1차 캐시에서 같은 객체를 돌려받지 않도록 한다.

        Member loaded = members.findById(id).orElseThrow();
        assertEquals("옷장지기", loaded.getNickname());
        assertEquals(MemberStatus.ACTIVE, loaded.getStatus());
        assertEquals(saved.getCreatedAt(), loaded.getCreatedAt());
        assertEquals(0L, loaded.getWardrobeVersion());
    }

    @Test
    @DisplayName("가입 전에는 동일 이메일이 없고 저장한 후에는 중복으로 판정한다")
    void emailExistsAfterSave() {
        assertFalse(accounts.existsByProviderAndSubject(PROVIDER, email));
        assertTrue(accounts.findByProviderAndSubject(PROVIDER, email).isEmpty());

        saveEmailAccount("신규회원");
        em.clear();

        assertTrue(accounts.existsByProviderAndSubject(PROVIDER, email));
        assertFalse(accounts.existsByProviderAndSubject("OTHER", email));
    }

    @Test
    @DisplayName("이메일로 계정을 찾고 해시와 회원 ID를 확인한다")
    void loadAccountAndMember() {
        Long memberId = saveEmailAccount("회원조회");
        em.clear();

        LoginAccount account = accounts.findByProviderAndSubject(PROVIDER, email).orElseThrow();
        assertEquals(memberId, account.getMemberId());
        assertTrue(account.matchesPassword(SAMPLE, encoder));
        assertFalse(account.matchesPassword(SAMPLE + "x", encoder));
        Member member = members.findById(account.getMemberId()).orElseThrow();
        assertEquals("회원조회", member.getNickname());
    }

    @Test
    @DisplayName("서로 다른 회원에게 같은 이메일을 등록하면 DB가 중복을 거절한다")
    void duplicateEmailViolatesUniqueConstraint() {
        saveEmailAccount("첫회원");
        Member another = members.saveAndFlush(Member.register("둘째회원", Instant.now()));
        LoginAccount duplicate = LoginAccount.email(another.getId(), email, SAMPLE, encoder);

        // UNIQUE 위반으로 트랜잭션이 실패하므로 이후에는 추가 쿼리를 실행하지 않는다.
        var error = assertThrows(DataIntegrityViolationException.class,
                () -> accounts.saveAndFlush(duplicate));
        assertTrue(error.getMostSpecificCause().getMessage().contains("UQ_LOGIN_ACCOUNT_0"),
                "provider와 subject의 UNIQUE 제약으로 거절되어야 합니다.");
    }

    private Long saveEmailAccount(String nickname) {
        Member member = members.saveAndFlush(Member.register(nickname, Instant.now()));
        LoginAccount account = LoginAccount.email(member.getId(), email, SAMPLE, encoder);
        accounts.saveAndFlush(account);
        return member.getId();
    }
}
