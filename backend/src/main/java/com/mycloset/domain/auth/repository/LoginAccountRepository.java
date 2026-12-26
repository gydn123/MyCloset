package com.mycloset.domain.auth.repository;

import com.mycloset.domain.auth.entity.LoginAccount;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface LoginAccountRepository extends JpaRepository<LoginAccount, Long> {

    boolean existsByProviderAndSubject(String provider, String subject);

    Optional<LoginAccount> findByProviderAndSubject(String provider, String subject);
}
