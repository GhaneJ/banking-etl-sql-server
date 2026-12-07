-- Assignment 1 - Real-World Banking ETL

-- 1. Saker som behöver köras innan jag skapar ditt jobbsteg:

IF DB_ID(N'BankingEtlDb') IS NULL
    CREATE DATABASE BankingEtlDb;
GO

USE BankingEtlDb;
GO

IF OBJECT_ID(N'dbo.InterestRates', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.InterestRates (
        RateId INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        EffectiveDate DATE NOT NULL,
        BaseInterestRate DECIMAL(5,2) NOT NULL
    );
END;

IF OBJECT_ID(N'dbo.EnergyClassMargin', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.EnergyClassMargin (
        EnergyClass VARCHAR(20) NOT NULL PRIMARY KEY,
        MarginRate DECIMAL(5,2) NOT NULL
    );
END;

IF OBJECT_ID(N'dbo.DepreciationRates', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.DepreciationRates (
        MinYear INT,
        MaxYear INT,
        DepreciationRate DECIMAL(5,2)
    );
END;

IF OBJECT_ID(N'dbo.CreditRiskTier', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.CreditRiskTier (
        RiskTier VARCHAR(20) NOT NULL PRIMARY KEY,
        RiskAdjustment DECIMAL(5,2) NOT NULL
    );
END;

IF OBJECT_ID(N'dbo.CarInformation_202505', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.CarInformation_202505 (
        RecordID INT NOT NULL PRIMARY KEY,
        CarModel VARCHAR(100),
        EnergyClass VARCHAR(20),
        ManufactureYear INT,
        BasePrice DECIMAL(10,2),
        FileMonth DATE,
        CustomerRiskTier VARCHAR(20),
        FOREIGN KEY (EnergyClass) REFERENCES dbo.EnergyClassMargin(EnergyClass),
        FOREIGN KEY (CustomerRiskTier) REFERENCES dbo.CreditRiskTier(RiskTier)
    );
END;

-- Index for the latest applicable interest-rate lookup.
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID(N'dbo.InterestRates')
      AND name = N'IX_InterestRates_EffectiveDate'
)
BEGIN
    CREATE INDEX IX_InterestRates_EffectiveDate
    ON dbo.InterestRates (EffectiveDate DESC, RateId DESC)
    INCLUDE (BaseInterestRate);
END;

-- Reference and sample records are added when absent.
INSERT INTO dbo.InterestRates (EffectiveDate, BaseInterestRate)
SELECT v.EffectiveDate, v.BaseInterestRate
FROM (VALUES
    (CONVERT(DATE, '2025-04-01'), 11.50),
    (CONVERT(DATE, '2025-05-01'), 11.75)
) AS v(EffectiveDate, BaseInterestRate)
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.InterestRates AS t
    WHERE t.EffectiveDate = v.EffectiveDate
);

INSERT INTO dbo.CreditRiskTier (RiskTier, RiskAdjustment)
SELECT v.RiskTier, v.RiskAdjustment
FROM (VALUES
    ('Average', 0.25), ('Excellent', -0.40),
    ('Good', -0.15), ('Poor', 0.60)
) AS v(RiskTier, RiskAdjustment)
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.CreditRiskTier AS t WHERE t.RiskTier = v.RiskTier
);

INSERT INTO dbo.EnergyClassMargin (EnergyClass, MarginRate)
SELECT v.EnergyClass, v.MarginRate
FROM (VALUES
    ('Diesel', 0.90), ('Electric', 0.35),
    ('Gasoline', 0.70), ('Hybrid', 0.50)
) AS v(EnergyClass, MarginRate)
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.EnergyClassMargin AS t
    WHERE t.EnergyClass = v.EnergyClass
);

INSERT INTO dbo.DepreciationRates (MinYear, MaxYear, DepreciationRate)
SELECT v.MinYear, v.MaxYear, v.DepreciationRate
FROM (VALUES
    (0, 1, 0.10), (2, 3, 0.20),
    (4, 6, 0.35), (7, 99, 0.50)
) AS v(MinYear, MaxYear, DepreciationRate)
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.DepreciationRates AS t
    WHERE t.MinYear = v.MinYear AND t.MaxYear = v.MaxYear
);

INSERT INTO dbo.CarInformation_202505 (
    RecordID, CarModel, EnergyClass, ManufactureYear,
    BasePrice, FileMonth, CustomerRiskTier
)
SELECT v.RecordID, v.CarModel, v.EnergyClass, v.ManufactureYear,
       v.BasePrice, v.FileMonth, v.CustomerRiskTier
FROM (VALUES
    (1, 'EcoCar X1', 'Electric', 2023, 35000.00, CONVERT(DATE, '2025-05-01'), 'Excellent'),
    (2, 'Speedster G2', 'Gasoline', 2020, 27000.00, CONVERT(DATE, '2025-05-01'), 'Good'),
    (3, 'FamilyVan D3', 'Diesel', 2018, 22000.00, CONVERT(DATE, '2025-05-01'), 'Average'),
    (4, 'Compact EV4', 'Electric', 2024, 32000.00, CONVERT(DATE, '2025-05-01'), 'Poor'),
    (5, 'Hybrid Cruiser', 'Hybrid', 2021, 31000.00, CONVERT(DATE, '2025-05-01'), 'Good')
) AS v(RecordID, CarModel, EnergyClass, ManufactureYear,
       BasePrice, FileMonth, CustomerRiskTier)
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.CarInformation_202505 AS t
    WHERE t.RecordID = v.RecordID
);

-- November 2026 sample data reuses the five May records.
IF OBJECT_ID(N'dbo.CarInformation_202611', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.CarInformation_202611 (
        RecordID INT NOT NULL PRIMARY KEY,
        CarModel VARCHAR(100),
        EnergyClass VARCHAR(20),
        ManufactureYear INT,
        BasePrice DECIMAL(10,2),
        FileMonth DATE,
        CustomerRiskTier VARCHAR(20),
        CONSTRAINT FK_CarInfo_202611_Energy FOREIGN KEY (EnergyClass)
            REFERENCES dbo.EnergyClassMargin(EnergyClass),
        CONSTRAINT FK_CarInfo_202611_Risk FOREIGN KEY (CustomerRiskTier)
            REFERENCES dbo.CreditRiskTier(RiskTier)
    );
END;

INSERT INTO dbo.CarInformation_202611 (
    RecordID, CarModel, EnergyClass, ManufactureYear,
    BasePrice, FileMonth, CustomerRiskTier
)
SELECT
    m.RecordID, m.CarModel, m.EnergyClass, m.ManufactureYear,
    m.BasePrice, CONVERT(DATE, '2026-11-01'), m.CustomerRiskTier
FROM dbo.CarInformation_202505 AS m
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.CarInformation_202611 AS t
    WHERE t.RecordID = m.RecordID
);

-- Key constraints for an existing November source table.
IF NOT EXISTS (
    SELECT 1 FROM sys.key_constraints
    WHERE parent_object_id = OBJECT_ID(N'dbo.CarInformation_202611') AND type = 'PK'
)
BEGIN
    ALTER TABLE dbo.CarInformation_202611
        ADD CONSTRAINT PK_CarInfo_202611 PRIMARY KEY (RecordID);
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_key_columns AS fkc
    WHERE fkc.parent_object_id = OBJECT_ID(N'dbo.CarInformation_202611')
      AND fkc.parent_column_id = COLUMNPROPERTY(
          OBJECT_ID(N'dbo.CarInformation_202611'), 'EnergyClass', 'ColumnId')
)
BEGIN
    ALTER TABLE dbo.CarInformation_202611
        ADD CONSTRAINT FK_CarInfo_202611_Energy FOREIGN KEY (EnergyClass)
        REFERENCES dbo.EnergyClassMargin(EnergyClass);
END;

IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_key_columns AS fkc
    WHERE fkc.parent_object_id = OBJECT_ID(N'dbo.CarInformation_202611')
      AND fkc.parent_column_id = COLUMNPROPERTY(
          OBJECT_ID(N'dbo.CarInformation_202611'), 'CustomerRiskTier', 'ColumnId')
)
BEGIN
    ALTER TABLE dbo.CarInformation_202611
        ADD CONSTRAINT FK_CarInfo_202611_Risk FOREIGN KEY (CustomerRiskTier)
        REFERENCES dbo.CreditRiskTier(RiskTier);
END;

IF OBJECT_ID(N'dbo.EtlExecutionLog', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.EtlExecutionLog (
        RunId BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        YearMonth CHAR(6) NOT NULL,
        SourceTable SYSNAME NOT NULL,
        TargetTable SYSNAME NOT NULL,
        StartedAt DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
        FinishedAt DATETIME2(0) NULL,
        Status VARCHAR(16) NOT NULL,
        StagedRows INT NULL,
        OutputRows INT NULL,
        FallbackRateRows INT NULL,
        WarningMessage NVARCHAR(2000) NULL,
        ErrorNumber INT NULL,
        ErrorMessage NVARCHAR(2048) NULL,
        EmailStatus VARCHAR(20) NOT NULL DEFAULT 'NotConfigured',
        EmailErrorMessage NVARCHAR(2048) NULL
    );
END;

-- Email notifications are initially disabled until configured.
IF OBJECT_ID(N'dbo.EtlEmailSettings', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.EtlEmailSettings (
        SettingsId INT NOT NULL PRIMARY KEY CHECK (SettingsId = 1),
        Enabled BIT NOT NULL,
        MailProfile SYSNAME NULL,
        Recipients NVARCHAR(4000) NULL
    );
END;

IF NOT EXISTS (SELECT 1 FROM dbo.EtlEmailSettings WHERE SettingsId = 1)
BEGIN
    INSERT INTO dbo.EtlEmailSettings (SettingsId, Enabled, MailProfile, Recipients)
    VALUES (1, 0, NULL, NULL);
END;
GO

-- 2. Ditt jobbsteg (Stored Procedure):
CREATE OR ALTER PROCEDURE dbo.usp_NotifyEtlRun
    @RunId BIGINT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Enabled BIT;
    DECLARE @Profile SYSNAME;
    DECLARE @Recipients NVARCHAR(4000);
    DECLARE @Subject NVARCHAR(255);
    DECLARE @Body NVARCHAR(MAX);

    SELECT @Enabled = Enabled, @Profile = MailProfile, @Recipients = Recipients
    FROM dbo.EtlEmailSettings
    WHERE SettingsId = 1;

    IF ISNULL(@Enabled, 0) = 0
       OR NULLIF(@Profile, N'') IS NULL
       OR NULLIF(LTRIM(RTRIM(@Recipients)), N'') IS NULL
    BEGIN
        UPDATE dbo.EtlExecutionLog
        SET EmailStatus = 'NotConfigured'
        WHERE RunId = @RunId;
        RETURN;
    END;

    SELECT
        @Subject = CONCAT(N'Banking ETL ', Status, N' - ', YearMonth),
        @Body = CONCAT(
            N'Status: ', Status, CHAR(13), CHAR(10),
            N'Month: ', YearMonth, CHAR(13), CHAR(10),
            N'Source table: dbo.', SourceTable, CHAR(13), CHAR(10),
            N'Output table: dbo.', TargetTable, CHAR(13), CHAR(10),
            N'Staged rows: ', COALESCE(CONVERT(NVARCHAR(20), StagedRows), N'Unavailable'), CHAR(13), CHAR(10),
            N'Processed rows: ', COALESCE(CONVERT(NVARCHAR(20), OutputRows), N'Unavailable'), CHAR(13), CHAR(10),
            N'Previous-rate fallback rows: ', COALESCE(CONVERT(NVARCHAR(20), FallbackRateRows), N'Unavailable'), CHAR(13), CHAR(10),
            N'Warning: ', COALESCE(WarningMessage, N'None'), CHAR(13), CHAR(10),
            N'Error: ', COALESCE(ErrorMessage, N'None')
        )
    FROM dbo.EtlExecutionLog
    WHERE RunId = @RunId;

    BEGIN TRY
        EXEC msdb.dbo.sp_send_dbmail
            @profile_name = @Profile,
            @recipients = @Recipients,
            @subject = @Subject,
            @body = @Body;

        UPDATE dbo.EtlExecutionLog
        SET EmailStatus = 'Queued', EmailErrorMessage = NULL
        WHERE RunId = @RunId;
    END TRY
    BEGIN CATCH
        UPDATE dbo.EtlExecutionLog
        SET EmailStatus = 'Failed', EmailErrorMessage = ERROR_MESSAGE()
        WHERE RunId = @RunId;
    END CATCH;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_GenerateLoanProfitEstimates
    @YearMonth CHAR(6) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @SourceTable SYSNAME;
    DECLARE @TargetTable SYSNAME;
    DECLARE @SQL NVARCHAR(MAX);
    DECLARE @RunId BIGINT;
    DECLARE @LockName NVARCHAR(255);
    DECLARE @LockResult INT;
    DECLARE @StagedRows INT = 0;
    DECLARE @OutputRows INT = 0;
    DECLARE @FallbackRows INT = 0;
    DECLARE @Warning NVARCHAR(2000);
    DECLARE @ErrorMessage NVARCHAR(2048);
    -- Reference example: 36 monthly payments and 10% depreciation.
    DECLARE @SamplePaymentMonths INT = 36;
    DECLARE @SampleDepreciationRate DECIMAL(5,2) = 0.10;

    IF @YearMonth IS NULL
        SET @YearMonth = CONVERT(CHAR(6), GETDATE(), 112);

    SET @SourceTable = N'CarInformation_' + @YearMonth;
    SET @TargetTable = N'LoanProfitEstimates_' + @YearMonth;
    SET @LockName = N'BankingETL_' + @YearMonth;

    INSERT INTO dbo.EtlExecutionLog (YearMonth, SourceTable, TargetTable, Status)
    VALUES (@YearMonth, @SourceTable, @TargetTable, 'Running');
    SET @RunId = SCOPE_IDENTITY();

    BEGIN TRY
        IF TRY_CONVERT(DATE, @YearMonth + '01', 112) IS NULL
            THROW 50001, 'Invalid month. Expected YYYYMM.', 1;

        IF OBJECT_ID(N'dbo.' + @SourceTable, N'U') IS NULL
        BEGIN
            SET @ErrorMessage = N'Source table dbo.' + @SourceTable + N' was not found.';
            THROW 50002, @ErrorMessage, 1;
        END;

        IF EXISTS (
            SELECT 1 FROM (VALUES
                (N'RecordID'), (N'CarModel'), (N'EnergyClass'),
                (N'ManufactureYear'), (N'BasePrice'), (N'FileMonth'),
                (N'CustomerRiskTier')
            ) AS needed(ColumnName)
            WHERE NOT EXISTS (
                SELECT 1 FROM sys.columns AS sc
                WHERE sc.object_id = OBJECT_ID(N'dbo.' + @SourceTable)
                  AND sc.name = needed.ColumnName
            )
        )
            THROW 50014, 'The monthly source table is missing required columns.', 1;

        BEGIN TRANSACTION;

        -- An exclusive monthly lock and transaction protect each load.
        EXEC @LockResult = sys.sp_getapplock
            @Resource = @LockName,
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 30000;

        IF @LockResult < 0
            THROW 50011, 'Could not acquire the monthly ETL lock.', 1;

        -- NVARCHAR(MAX) prevents truncation of the dynamic SQL.
        SET @SQL = CAST(N'' AS NVARCHAR(MAX)) + N'
SELECT
    TRY_CONVERT(INT, RecordID) AS RecordID,
    NULLIF(LTRIM(RTRIM(TRY_CONVERT(VARCHAR(100), CarModel))), '''') AS CarModel,
    NULLIF(LTRIM(RTRIM(TRY_CONVERT(VARCHAR(20), EnergyClass))), '''') AS EnergyClass,
    TRY_CONVERT(INT, ManufactureYear) AS ManufactureYear,
    TRY_CONVERT(DECIMAL(18,2), BasePrice) AS BasePrice,
    TRY_CONVERT(DATE, FileMonth) AS FileMonth,
    NULLIF(LTRIM(RTRIM(TRY_CONVERT(VARCHAR(20), CustomerRiskTier))), '''') AS CustomerRiskTier
INTO #CarInformation_Staging
FROM dbo.' + QUOTENAME(@SourceTable) + N';

SELECT @StagedRows = COUNT(*) FROM #CarInformation_Staging;

IF @StagedRows = 0
    THROW 50003, ''The staging table contains no records.'', 1;

IF EXISTS (
    SELECT 1 FROM #CarInformation_Staging
    WHERE RecordID IS NULL
       OR CarModel IS NULL OR LTRIM(RTRIM(CarModel)) = ''''
       OR EnergyClass IS NULL OR CustomerRiskTier IS NULL
       OR ManufactureYear IS NULL OR BasePrice IS NULL
       OR BasePrice <= 0 OR FileMonth IS NULL
       OR ManufactureYear > YEAR(FileMonth)
)
    THROW 50004, ''Invalid required values in staging data.'', 1;

IF EXISTS (
    SELECT 1 FROM #CarInformation_Staging
    GROUP BY RecordID HAVING COUNT(*) > 1
)
    THROW 50010, ''Duplicate RecordID in staging data.'', 1;

IF EXISTS (
    SELECT 1 FROM #CarInformation_Staging AS s
    LEFT JOIN dbo.EnergyClassMargin AS e ON e.EnergyClass = s.EnergyClass
    LEFT JOIN dbo.CreditRiskTier AS c ON c.RiskTier = s.CustomerRiskTier
    WHERE e.EnergyClass IS NULL OR c.RiskTier IS NULL
)
    THROW 50005, ''Missing energy class or credit risk reference.'', 1;

IF EXISTS (
    SELECT 1 FROM #CarInformation_Staging AS s
    WHERE (
        SELECT COUNT(*) FROM dbo.DepreciationRates AS d
        WHERE YEAR(s.FileMonth) - s.ManufactureYear BETWEEN d.MinYear AND d.MaxYear
    ) <> 1
)
    THROW 50006, ''Invalid or ambiguous depreciation rate match.'', 1;

IF EXISTS (
    SELECT 1 FROM #CarInformation_Staging AS s
    WHERE NOT EXISTS (
        SELECT 1 FROM dbo.InterestRates AS i
        WHERE i.EffectiveDate <= s.FileMonth
    )
)
    THROW 50007, ''No applicable interest rate found.'', 1;

IF EXISTS (
    SELECT 1 FROM #CarInformation_Staging
    WHERE CONVERT(CHAR(6), FileMonth, 112) <> @ExpectedYearMonth
)
    THROW 50009, ''Staging records do not match the requested month.'', 1;

-- Interest rates are stored as percentage values (e.g., 11.75).
SELECT
    s.RecordID,
    s.CarModel,
    s.EnergyClass,
    s.ManufactureYear,
    s.BasePrice,
    s.CustomerRiskTier,
    (rate.BaseInterestRate + e.MarginRate + c.RiskAdjustment) AS FinalInterestRate,
    CAST(
        s.BasePrice * (1 + ((rate.BaseInterestRate + e.MarginRate + c.RiskAdjustment) / 100.0))
            / @SamplePaymentMonths
        AS DECIMAL(18,2)
    ) AS EstimatedMonthlyPayment,
    CAST(s.BasePrice * @SampleDepreciationRate AS DECIMAL(18,2)) AS DepreciatedValue,
    CAST(
        s.BasePrice * ((rate.BaseInterestRate + e.MarginRate + c.RiskAdjustment) / 100.0)
            - s.BasePrice * (1 - @SampleDepreciationRate)
        AS DECIMAL(18,2)
    ) AS EstimatedProfit,
    s.FileMonth AS DataMonth,
    rate.BaseInterestRate,
    rate.EffectiveDate AS EffectiveRateDate
INTO #LoanProfitEstimates
FROM #CarInformation_Staging AS s
INNER JOIN dbo.EnergyClassMargin AS e ON s.EnergyClass = e.EnergyClass
INNER JOIN dbo.CreditRiskTier AS c ON s.CustomerRiskTier = c.RiskTier
OUTER APPLY (
    SELECT TOP (1) i.BaseInterestRate, i.EffectiveDate
    FROM dbo.InterestRates AS i
    WHERE i.EffectiveDate <= s.FileMonth
    ORDER BY i.EffectiveDate DESC, i.RateId DESC
) AS rate;

SELECT @OutputRows = COUNT(*) FROM #LoanProfitEstimates;
IF @OutputRows <> @StagedRows
    THROW 50012, ''Staged and transformed row counts do not match.'', 1;

SELECT @FallbackRows = COUNT(*)
FROM #LoanProfitEstimates
WHERE CONVERT(CHAR(6), EffectiveRateDate, 112) < @ExpectedYearMonth;

-- The monthly result table is replaced within the transaction.
IF OBJECT_ID(N''dbo.' + @TargetTable + N''', N''U'') IS NOT NULL
    DROP TABLE dbo.' + QUOTENAME(@TargetTable) + N';

SELECT * INTO dbo.' + QUOTENAME(@TargetTable) + N'
FROM #LoanProfitEstimates;

IF @@ROWCOUNT <> @OutputRows
    THROW 50013, ''The output table row count does not match.'', 1;
';

        EXEC sys.sp_executesql
            @SQL,
            N'@ExpectedYearMonth CHAR(6), @StagedRows INT OUTPUT,
              @OutputRows INT OUTPUT, @FallbackRows INT OUTPUT,
              @SamplePaymentMonths INT, @SampleDepreciationRate DECIMAL(5,2)',
            @ExpectedYearMonth = @YearMonth,
            @StagedRows = @StagedRows OUTPUT,
            @OutputRows = @OutputRows OUTPUT,
            @FallbackRows = @FallbackRows OUTPUT,
            @SamplePaymentMonths = @SamplePaymentMonths,
            @SampleDepreciationRate = @SampleDepreciationRate;

        COMMIT TRANSACTION;

        IF @FallbackRows > 0
            SET @Warning = CONCAT(
                N'Base interest rate for ', @YearMonth,
                N' was missing for ', @FallbackRows,
                N' record(s); the most recent previous rate was used.'
            );

        UPDATE dbo.EtlExecutionLog
        SET FinishedAt = SYSDATETIME(),
            Status = 'Succeeded',
            StagedRows = @StagedRows,
            OutputRows = @OutputRows,
            FallbackRateRows = @FallbackRows,
            WarningMessage = @Warning
        WHERE RunId = @RunId;

        EXEC dbo.usp_NotifyEtlRun @RunId = @RunId;

        SELECT @RunId AS RunId,
               @YearMonth AS YearMonth,
               @StagedRows AS StagedRows,
               @OutputRows AS OutputRows,
               @FallbackRows AS FallbackRateRows,
               @TargetTable AS OutputTable;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        UPDATE dbo.EtlExecutionLog
        SET FinishedAt = SYSDATETIME(),
            Status = 'Failed',
            StagedRows = @StagedRows,
            OutputRows = @OutputRows,
            FallbackRateRows = @FallbackRows,
            ErrorNumber = ERROR_NUMBER(),
            ErrorMessage = ERROR_MESSAGE()
        WHERE RunId = @RunId;

        EXEC dbo.usp_NotifyEtlRun @RunId = @RunId;
        THROW;
    END CATCH;
END;
GO

-- 3. Ditt SQL Agent-jobb:
-- Monthly schedule: day 2 at 08:00 server time.
IF CONVERT(INT, SERVERPROPERTY('EngineEdition')) IN (4, 5)
BEGIN
    PRINT N'SQL Server Agent is unavailable on this engine. Job creation skipped.';
END
ELSE
BEGIN
    BEGIN TRY
        DECLARE @JobName SYSNAME = N'Banking ETL - Monthly Loan Profit';
        DECLARE @ScheduleName SYSNAME = N'Banking ETL - Day 2 at 08:00';
        DECLARE @JobId UNIQUEIDENTIFIER;

        IF NOT EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE name = @JobName)
        BEGIN
            EXEC msdb.dbo.sp_add_job
                @job_name = @JobName,
                @enabled = 1,
                @description = N'Runs monthly BankingEtlDb loan-profit ETL and writes audit/email status.';
        END;

        SELECT @JobId = job_id FROM msdb.dbo.sysjobs WHERE name = @JobName;

        IF NOT EXISTS (
            SELECT 1 FROM msdb.dbo.sysjobsteps
            WHERE job_id = @JobId AND step_name = N'Generate loan profit estimates'
        )
        BEGIN
            EXEC msdb.dbo.sp_add_jobstep
                @job_name = @JobName,
                @step_name = N'Generate loan profit estimates',
                @subsystem = N'TSQL',
                @database_name = N'BankingEtlDb',
                @command = N'EXEC dbo.usp_GenerateLoanProfitEstimates;',
                @on_success_action = 1,
                @on_fail_action = 2;
        END;

        IF NOT EXISTS (SELECT 1 FROM msdb.dbo.sysschedules WHERE name = @ScheduleName)
        BEGIN
            EXEC msdb.dbo.sp_add_schedule
                @schedule_name = @ScheduleName,
                @enabled = 1,
                @freq_type = 16,
                @freq_interval = 2,
                @freq_recurrence_factor = 1,
                @active_start_time = 80000;
        END;

        IF NOT EXISTS (
            SELECT 1 FROM msdb.dbo.sysjobschedules AS js
            JOIN msdb.dbo.sysschedules AS s ON s.schedule_id = js.schedule_id
            WHERE js.job_id = @JobId AND s.name = @ScheduleName
        )
        BEGIN
            EXEC msdb.dbo.sp_attach_schedule
                @job_name = @JobName,
                @schedule_name = @ScheduleName;
        END;

        IF NOT EXISTS (SELECT 1 FROM msdb.dbo.sysjobservers WHERE job_id = @JobId)
        BEGIN
            EXEC msdb.dbo.sp_add_jobserver @job_name = @JobName;
        END;

        PRINT N'SQL Server Agent job is configured (check that the Agent service is running).';
    END TRY
    BEGIN CATCH
        PRINT CONCAT(N'Agent job creation was unavailable: ', ERROR_MESSAGE());
    END CATCH;
END;
GO
