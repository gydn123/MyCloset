package com.mycloset.domain.auth.service;

import java.sql.SQLException;

// v0.16의 SQL Server UNIQUE 제약 한 개만 이메일 중복으로 해석한다.
final class EmailUniqueViolation {

    private static final String EMAIL_CONSTRAINT = "'UQ_LOGIN_ACCOUNT_0'";

    private EmailUniqueViolation() {
    }

    static boolean matches(Throwable failure) {
        for (Throwable cause = failure; cause != null; cause = cause.getCause()) {
            if (cause instanceof SQLException sql) {
                for (SQLException current = sql; current != null; current = current.getNextException()) {
                    String message = current.getMessage();
                    if (current.getErrorCode() == 2627 && message != null
                            && message.contains(EMAIL_CONSTRAINT)) {
                        return true;
                    }
                }
            }
        }
        return false;
    }
}
