/*
    Banking ETL — regression verification for the reference-aligned procedure.
    Run AFTER DE25_Assignment_1_Ghane_Jahanshahi_ReferenceAligned.sql
    and Banking_ETL_Reference_Validation.sql have passed.

    This is a TEST script, not part of Stefan's three-section submission.

    Effects:
      - Reprocesses May 2025 and November 2026, replacing their result tables.
      - Adds two success logs and one deliberately failed log.
      - Can queue two success emails and one failure email if email is enabled.
      - Does not change the source tables, Agent job or email settings.
      - Does not start the SQL Server Agent job.
*/
USE BankingEtlDb;
GO
SET NOCOUNT ON;

-- Protect the existing successful test data from accidental misuse.
IF OBJECT_ID(N'dbo.usp_GenerateLoanProfitEstimates', N'P') IS NULL
    THROW 51100, 'STOP: Monthly ETL stored procedure is missing.', 1;
IF NOT EXISTS (
    SELECT 1 FROM sys.sql_modules
    WHERE object_id = OBJECT_ID(N'dbo.usp_GenerateLoanProfitEstimates')
      AND definition LIKE N'%@SamplePaymentMonths%'
      AND definition LIKE N'%@SampleDepreciationRate%'
)
    THROW 51101, 'STOP: The reference-aligned stored procedure is not installed.', 1;
IF OBJECT_ID(N'dbo.LoanProfitEstimates_202505', N'U') IS NULL
   OR OBJECT_ID(N'dbo.LoanProfitEstimates_202611', N'U') IS NULL
    THROW 51102, 'STOP: Both previously validated output tables must exist.', 1;
IF OBJECT_ID(N'dbo.CarInformation_202505', N'U') IS NULL
   OR OBJECT_ID(N'dbo.CarInformation_202611', N'U') IS NULL
    THROW 51103, 'STOP: Both monthly source tables must exist.', 1;
IF OBJECT_ID(N'dbo.CarInformation_209912', N'U') IS NOT NULL
   OR OBJECT_ID(N'dbo.LoanProfitEstimates_209912', N'U') IS NOT NULL
    THROW 51104, 'STOP: The controlled-failure month is already in use.', 1;
IF (SELECT COUNT_BIG(*) FROM dbo.LoanProfitEstimates_202505) <> 5
   OR (SELECT COUNT_BIG(*) FROM dbo.LoanProfitEstimates_202611) <> 5
    THROW 51105, 'STOP: Expected five existing rows in each monthly output table.', 1;

-- Capture every column, not only the row count, before reprocessing.
SELECT * INTO #BeforeMay FROM dbo.LoanProfitEstimates_202505;
SELECT * INTO #BeforeNovember FROM dbo.LoanProfitEstimates_202611;
DECLARE @StartingRunId BIGINT = ISNULL(
    (SELECT MAX(RunId) FROM dbo.EtlExecutionLog), 0
);

-- These two reruns intentionally append logs and may queue two emails.
EXEC dbo.usp_GenerateLoanProfitEstimates @YearMonth = '202505';
EXEC dbo.usp_GenerateLoanProfitEstimates @YearMonth = '202611';

-- EXCEPT both ways checks changed values, removed rows and added rows.
-- COUNT additionally detects duplicate rows, which EXCEPT alone cannot.
IF (SELECT COUNT_BIG(*) FROM dbo.LoanProfitEstimates_202505) <> 5
   OR (SELECT COUNT_BIG(*) FROM dbo.LoanProfitEstimates_202611) <> 5
   OR EXISTS (SELECT * FROM #BeforeMay EXCEPT SELECT * FROM dbo.LoanProfitEstimates_202505)
   OR EXISTS (SELECT * FROM dbo.LoanProfitEstimates_202505 EXCEPT SELECT * FROM #BeforeMay)
   OR EXISTS (SELECT * FROM #BeforeNovember EXCEPT SELECT * FROM dbo.LoanProfitEstimates_202611)
   OR EXISTS (SELECT * FROM dbo.LoanProfitEstimates_202611 EXCEPT SELECT * FROM #BeforeNovember)
    THROW 51106, 'FAIL: Rerunning the procedure changed or duplicated monthly output rows.', 1;

IF (SELECT COUNT(*) FROM dbo.EtlExecutionLog
    WHERE RunId > @StartingRunId AND YearMonth = '202505') <> 1
    THROW 51107, 'FAIL: The May rerun did not create exactly one execution log.', 1;
IF (SELECT COUNT(*) FROM dbo.EtlExecutionLog
    WHERE RunId > @StartingRunId AND YearMonth = '202611') <> 1
    THROW 51108, 'FAIL: The November rerun did not create exactly one execution log.', 1;
IF NOT EXISTS (
    SELECT 1 FROM dbo.EtlExecutionLog
    WHERE RunId > @StartingRunId AND YearMonth = '202505'
      AND Status = 'Succeeded' AND StagedRows = 5
      AND OutputRows = 5 AND FallbackRateRows = 0
)
    THROW 51109, 'FAIL: May rerun success log is incorrect.', 1;
IF NOT EXISTS (
    SELECT 1 FROM dbo.EtlExecutionLog
    WHERE RunId > @StartingRunId AND YearMonth = '202611'
      AND Status = 'Succeeded' AND StagedRows = 5
      AND OutputRows = 5 AND FallbackRateRows = 5
      AND WarningMessage IS NOT NULL
)
    THROW 51110, 'FAIL: November rerun or fallback warning is incorrect.', 1;

SELECT 'PASS: Both reruns preserved all original output values and row counts' AS RerunTest;

-- Controlled failure: capture the thrown error and verify the persistent log.
DECLARE @CaughtError INT = NULL;
DECLARE @CaughtMessage NVARCHAR(2048) = NULL;
BEGIN TRY
    EXEC dbo.usp_GenerateLoanProfitEstimates @YearMonth = '209912';
END TRY
BEGIN CATCH
    SELECT @CaughtError = ERROR_NUMBER(), @CaughtMessage = ERROR_MESSAGE();
END CATCH;

IF @CaughtError IS NULL OR @CaughtError <> 50002
    THROW 51111, 'FAIL: Missing-source test did not raise error 50002.', 1;
IF @CaughtMessage NOT LIKE N'%CarInformation_209912%'
    THROW 51112, 'FAIL: Missing-source error did not name the missing source table.', 1;
IF (SELECT COUNT(*) FROM dbo.EtlExecutionLog
    WHERE RunId > @StartingRunId AND YearMonth = '209912') <> 1
    THROW 51113, 'FAIL: Missing-source test did not create exactly one execution log.', 1;
IF NOT EXISTS (
    SELECT 1 FROM dbo.EtlExecutionLog
    WHERE RunId > @StartingRunId AND YearMonth = '209912'
      AND Status = 'Failed' AND ErrorNumber = 50002
      AND ErrorMessage LIKE N'%CarInformation_209912%'
      AND ISNULL(StagedRows, 0) = 0 AND ISNULL(OutputRows, 0) = 0
)
    THROW 51114, 'FAIL: Persistent missing-source failure log is incorrect.', 1;
IF OBJECT_ID(N'dbo.LoanProfitEstimates_209912', N'U') IS NOT NULL
    THROW 51115, 'FAIL: Missing-source test unexpectedly created an output table.', 1;
IF (SELECT COUNT_BIG(*) FROM dbo.LoanProfitEstimates_202505) <> 5
   OR (SELECT COUNT_BIG(*) FROM dbo.LoanProfitEstimates_202611) <> 5
   OR EXISTS (SELECT * FROM #BeforeMay EXCEPT SELECT * FROM dbo.LoanProfitEstimates_202505)
   OR EXISTS (SELECT * FROM dbo.LoanProfitEstimates_202505 EXCEPT SELECT * FROM #BeforeMay)
   OR EXISTS (SELECT * FROM #BeforeNovember EXCEPT SELECT * FROM dbo.LoanProfitEstimates_202611)
   OR EXISTS (SELECT * FROM dbo.LoanProfitEstimates_202611 EXCEPT SELECT * FROM #BeforeNovember)
    THROW 51116, 'FAIL: Controlled failure affected the existing monthly results.', 1;

SELECT 'PASS: Missing-source error 50002 logged without changing existing outputs' AS FailureTest;

-- Verify configuration only; do not launch the Agent job.
DECLARE @JobId UNIQUEIDENTIFIER = NULL;
SELECT @JobId = job_id
FROM msdb.dbo.sysjobs
WHERE name = N'Banking ETL - Monthly Loan Profit' AND enabled = 1;
IF @JobId IS NULL
    THROW 51117, 'FAIL: The expected SQL Server Agent job is missing or disabled.', 1;
IF NOT EXISTS (
    SELECT 1 FROM msdb.dbo.sysjobsteps
    WHERE job_id = @JobId
      AND step_name = N'Generate loan profit estimates'
      AND subsystem = N'TSQL'
      AND database_name = N'BankingEtlDb'
      AND LTRIM(RTRIM(command)) = N'EXEC dbo.usp_GenerateLoanProfitEstimates;'
)
    THROW 51118, 'FAIL: Agent job step does not invoke the current-month procedure.', 1;
IF NOT EXISTS (
    SELECT 1
    FROM msdb.dbo.sysjobschedules AS js
    JOIN msdb.dbo.sysschedules AS s ON s.schedule_id = js.schedule_id
    WHERE js.job_id = @JobId
      AND s.name = N'Banking ETL - Day 2 at 08:00'
      AND s.enabled = 1
      AND s.freq_type = 16
      AND s.freq_interval = 2
      AND s.freq_recurrence_factor = 1
      AND s.active_start_time = 80000
)
    THROW 51119, 'FAIL: Enabled day-2 08:00 Agent schedule is not attached as expected.', 1;
IF NOT EXISTS (
    SELECT 1 FROM msdb.dbo.sysjobservers WHERE job_id = @JobId
)
    THROW 51120, 'FAIL: Agent job is not assigned to a server.', 1;

SELECT 'PASS: Enabled Agent job, procedure step and day-2 08:00 schedule' AS AgentConfigurationTest;

-- Final evidence: the three new log rows and their email queue status.
SELECT RunId, YearMonth, Status, StagedRows, OutputRows,
       FallbackRateRows, ErrorNumber, ErrorMessage,
       WarningMessage, EmailStatus, EmailErrorMessage
FROM dbo.EtlExecutionLog
WHERE RunId > @StartingRunId
ORDER BY RunId;

SELECT
    'PASS: Rerun safety, controlled failure and Agent configuration verified' AS FinalRegressionResult;
GO
