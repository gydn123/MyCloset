package com.mycloset.domain.auth.service;

import com.mycloset.domain.auth.dto.request.SignupRequest;
import com.mycloset.domain.auth.entity.LoginAccount;
import com.mycloset.domain.auth.repository.LoginAccountRepository;
import com.mycloset.domain.member.repository.MemberRepository;
import com.mycloset.global.config.PasswordConfig;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

@DataJpaTest(properties = {
        "spring.jpa.hibernate.ddl-auto=none", "spring.sql.init.mode=never",
        "spring.flyway.enabled=false", "spring.liquibase.enabled=false"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Import({PasswordConfig.class, SignupService.class})
@EnabledIfEnvironmentVariable(named = "MYCLOSET_TEST_DB", matches = ".+")
class SignupDatabaseTest {

    @Autowired SignupService service;
    @Autowired MemberRepository members;
    @MockitoSpyBean LoginAccountRepository accounts;
    @Autowired EntityManager em;
    @Autowired JdbcTemplate jdbc;

    private final SignupRequest request = new SignupRequest(
            "signup-" + UUID.randomUUID() + "@example.com",
            "DB test password 42!", "가입테스트");

    @BeforeEach
    void checkDatabaseName() {
        assertEquals(System.getenv("MYCLOSET_TEST_DB"),
                jdbc.queryForObject("SELECT DB_NAME()", String.class));
    }

    @Test
    void savedAccountPointsToNewMember() {
        Long id = service.signup(request).memberId();
        em.clear();
        assertEquals(request.nickname(), members.findById(id).orElseThrow().getNickname());
        LoginAccount account = accounts.findByProviderAndSubject("EMAIL", request.email()).orElseThrow();
        assertEquals(id, account.getMemberId());
    }

    @Test
    @Transactional(propagation = Propagation.NOT_SUPPORTED)
    void rollbackIsProvidedByServiceWhenSecondInsertFails() {
        // 테스트가 별도 트랜잭션을 만들지 않아야 서비스의 롤백 자체를 검증할 수 있다.
        var id = new AtomicReference<Long>();
        var failure = new IllegalStateException("계정 저장 실패 모의 테스트");
        doAnswer(invocation -> {
            LoginAccount account = invocation.getArgument(0);
            id.set(account.getMemberId());
            assertEquals(1, countMember(id.get()));
            throw failure;
        }).when(accounts).saveAndFlush(any(LoginAccount.class));

        assertSame(failure, assertThrows(IllegalStateException.class, () -> service.signup(request)));
        assertNotNull(id.get());
        assertEquals(0, countMember(id.get()));
        assertFalse(accounts.existsByProviderAndSubject("EMAIL", request.email()));
    }

    private int countMember(Long id) {
        return jdbc.queryForObject("SELECT COUNT(*) FROM dbo.[MEMBER] WHERE id = ?", Integer.class, id);
    }
}
