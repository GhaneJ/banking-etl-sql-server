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
GO
