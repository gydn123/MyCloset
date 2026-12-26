@echo off
setlocal
rem Run only the two HTTP-to-SQL tests and reject skipped results. 2026-12-26
cd /d "%~dp0" || exit /b 1
if not exist "gradlew.bat" (
    echo Place test-auth-flow.cmd in the backend folder next to gradlew.bat.
    exit /b 1
)
if not exist ".env" (
    echo Missing backend .env. Check the local database and JWT settings.
    exit /b 1
)
if defined SPRING_DATASOURCE_URL (
    echo Check the SPRING_DATASOURCE_URL override before running local tests.
    exit /b 1
)
if defined SPRING_APPLICATION_JSON (
    echo Check the SPRING_APPLICATION_JSON override before running local tests.
    exit /b 1
)
rem The original terminal environment is restored on exit. Use backend .env for DB settings.
for %%V in (DB_HOST DB_PORT DB_NAME DB_USERNAME DB_PASSWORD DB_USER DB_PASS SPRING_DATASOURCE_USERNAME SPRING_DATASOURCE_PASSWORD) do set "%%V="
set "MYCLOSET_TEST_DB=MyCloset"
call ".\gradlew.bat" test --tests "com.mycloset.domain.auth.AuthFlowHttpTest" --rerun-tasks
if errorlevel 1 exit /b 1
rem A successful Gradle build alone does not rule out skipped tests.
powershell.exe -NoProfile -NonInteractive -Command "$ErrorActionPreference = 'Stop'; $path = 'build/test-results/test/TEST-com.mycloset.domain.auth.AuthFlowHttpTest.xml'; [xml]$report = Get-Content -LiteralPath $path -Raw -Encoding UTF8; $s = $report.testsuite; if ($s.tests -ne '2' -or $s.skipped -ne '0' -or $s.failures -ne '0' -or $s.errors -ne '0') { throw 'Expected two passed AuthFlowHttpTest cases with no skips.' }; Write-Host 'PASS: AuthFlowHttpTest (2 tests, 0 skipped)'"
exit /b %errorlevel%
