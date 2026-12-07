-- Run this validation separately from the submission script, in SSMS.
-- It executes the revised procedure twice and replaces the two monthly result tables.
-- It also writes execution logs and may queue two emails if email is configured.
USE BankingEtlDb;
GO

-- Recalculate the two supplied demonstration months.
EXEC dbo.usp_GenerateLoanProfitEstimates @YearMonth = '202505';
EXEC dbo.usp_GenerateLoanProfitEstimates @YearMonth = '202611';
GO

-- The values below come directly from Stefan's Resultattabell screenshot
-- and the Calculated worksheet for May 2025 (five rows).
DECLARE @Expected TABLE (
    RecordID INT PRIMARY KEY,
    FinalInterestRate DECIMAL(18,2),
    EstimatedMonthlyPayment DECIMAL(18,2),
    DepreciatedValue DECIMAL(18,2),
    EstimatedProfit DECIMAL(18,2)
);

INSERT INTO @Expected VALUES
(1, 11.70, 1085.97, 3500.00, -27405.00),
(2, 12.30,  842.25, 2700.00, -20979.00),
(3, 12.90,  689.94, 2200.00, -16962.00),
(4, 12.70, 1001.78, 3200.00, -24736.00),
(5, 12.10,  965.31, 3100.00, -24149.00);

-- EXCEPT in both directions checks every expected row and detects extra rows.
IF EXISTS (
    SELECT RecordID, FinalInterestRate, EstimatedMonthlyPayment,
           DepreciatedValue, EstimatedProfit FROM @Expected
    EXCEPT
    SELECT RecordID,
           CAST(FinalInterestRate AS DECIMAL(18,2)),
           CAST(EstimatedMonthlyPayment AS DECIMAL(18,2)),
           CAST(DepreciatedValue AS DECIMAL(18,2)),
           CAST(EstimatedProfit AS DECIMAL(18,2))
    FROM dbo.LoanProfitEstimates_202505
) OR EXISTS (
    SELECT RecordID,
           CAST(FinalInterestRate AS DECIMAL(18,2)),
           CAST(EstimatedMonthlyPayment AS DECIMAL(18,2)),
           CAST(DepreciatedValue AS DECIMAL(18,2)),
           CAST(EstimatedProfit AS DECIMAL(18,2))
    FROM dbo.LoanProfitEstimates_202505
    EXCEPT
    SELECT RecordID, FinalInterestRate, EstimatedMonthlyPayment,
           DepreciatedValue, EstimatedProfit FROM @Expected
)
    THROW 51020, 'FAIL: May 2025 values do not match the five Resultattabell rows.', 1;

IF EXISTS (
    SELECT RecordID, FinalInterestRate, EstimatedMonthlyPayment,
           DepreciatedValue, EstimatedProfit FROM @Expected
    EXCEPT
    SELECT RecordID,
           CAST(FinalInterestRate AS DECIMAL(18,2)),
           CAST(EstimatedMonthlyPayment AS DECIMAL(18,2)),
           CAST(DepreciatedValue AS DECIMAL(18,2)),
           CAST(EstimatedProfit AS DECIMAL(18,2))
    FROM dbo.LoanProfitEstimates_202611
) OR EXISTS (
    SELECT RecordID,
           CAST(FinalInterestRate AS DECIMAL(18,2)),
           CAST(EstimatedMonthlyPayment AS DECIMAL(18,2)),
           CAST(DepreciatedValue AS DECIMAL(18,2)),
           CAST(EstimatedProfit AS DECIMAL(18,2))
    FROM dbo.LoanProfitEstimates_202611
    EXCEPT
    SELECT RecordID, FinalInterestRate, EstimatedMonthlyPayment,
           DepreciatedValue, EstimatedProfit FROM @Expected
)
    THROW 51021, 'FAIL: November 2026 values differ from May sample values.', 1;

-- Both months must contain five rows from their own monthly source.
IF (SELECT COUNT(*) FROM dbo.LoanProfitEstimates_202505) <> 5
    THROW 51022, 'FAIL: May result has an unexpected number of rows.', 1;
IF (SELECT COUNT(*) FROM dbo.LoanProfitEstimates_202611) <> 5
    THROW 51023, 'FAIL: November result has an unexpected number of rows.', 1;
IF EXISTS (
    SELECT 1 FROM dbo.LoanProfitEstimates_202505
    WHERE DataMonth <> '2025-05-01'
       OR BaseInterestRate <> 11.75
       OR EffectiveRateDate <> '2025-05-01'
) OR EXISTS (
    SELECT 1 FROM dbo.LoanProfitEstimates_202611
    WHERE DataMonth <> '2026-11-01'
       OR BaseInterestRate <> 11.75
       OR EffectiveRateDate <> '2025-05-01'
)
    THROW 51024, 'FAIL: Month or effective interest-rate dates are incorrect.', 1;

DECLARE @MayRun BIGINT = (
    SELECT MAX(RunId) FROM dbo.EtlExecutionLog WHERE YearMonth = '202505'
);
DECLARE @NovemberRun BIGINT = (
    SELECT MAX(RunId) FROM dbo.EtlExecutionLog WHERE YearMonth = '202611'
);
IF NOT EXISTS (
    SELECT 1 FROM dbo.EtlExecutionLog
    WHERE RunId = @MayRun AND Status = 'Succeeded'
      AND StagedRows = 5 AND OutputRows = 5 AND FallbackRateRows = 0
)
    THROW 51025, 'FAIL: May execution log did not record expected success values.', 1;
IF NOT EXISTS (
    SELECT 1 FROM dbo.EtlExecutionLog
    WHERE RunId = @NovemberRun AND Status = 'Succeeded'
      AND StagedRows = 5 AND OutputRows = 5 AND FallbackRateRows = 5
      AND WarningMessage IS NOT NULL
)
    THROW 51026, 'FAIL: November execution log or fallback warning is incorrect.', 1;

SELECT 'PASS: All 5 reference rows for both months, dates and ETL logs' AS ValidationResult;
SELECT RecordID, CarModel, FinalInterestRate, EstimatedMonthlyPayment,
       DepreciatedValue, EstimatedProfit
FROM dbo.LoanProfitEstimates_202505 ORDER BY RecordID;
SELECT RunId, YearMonth, Status, StagedRows, OutputRows,
       FallbackRateRows, WarningMessage, EmailStatus
FROM dbo.EtlExecutionLog WHERE RunId IN (@MayRun, @NovemberRun)
ORDER BY YearMonth;
GO
