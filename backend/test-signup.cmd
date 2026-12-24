@echo off
setlocal
cd /d "%~dp0" || exit /b 1
if not exist "gradlew.bat" (
    echo Place test-signup.cmd in the backend folder next to gradlew.bat.
    exit /b 1
)
if not exist ".env" (
    echo Missing backend\.env. Follow README.md first.
    exit /b 1
)
git check-ignore -q -- .env
if errorlevel 1 (
    echo Stop: backend\.env must be untracked and ignored by Git.
    exit /b 1
)
if defined SPRING_DATASOURCE_URL (
    echo Stop: SPRING_DATASOURCE_URL overrides the local datasource. Check your terminal.
    exit /b 1
)
if defined SPRING_APPLICATION_JSON (
    echo Stop: SPRING_APPLICATION_JSON can override the local datasource. Check your terminal.
    exit /b 1
)
rem Only this command uses the local file in preference to old DB variables.
for %%V in (DB_HOST DB_PORT DB_NAME DB_USERNAME DB_PASSWORD DB_USER DB_PASS SPRING_DATASOURCE_USERNAME SPRING_DATASOURCE_PASSWORD) do set "%%V="
set "MYCLOSET_TEST_DB=MyCloset"
call ".\gradlew.bat" test --tests "*SignupHttpTest" --rerun-tasks
if errorlevel 1 exit /b 1
rem A skipped test can still return success. Check the test report as well.
powershell.exe -NoProfile -NonInteractive -Command "$ErrorActionPreference = 'Stop'; $report = 'build/test-results/test/TEST-com.mycloset.domain.auth.SignupHttpTest.xml'; [xml]$r = Get-Content -LiteralPath $report -Raw -Encoding UTF8; $s = $r.testsuite; if ($s.tests -ne '1' -or $s.skipped -ne '0' -or $s.failures -ne '0' -or $s.errors -ne '0') { throw 'SignupHttpTest did not pass exactly once.' }; Write-Host 'PASS: SignupHttpTest (1 test, 0 skipped)'"
exit /b %errorlevel%
