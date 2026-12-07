# Banking ETL — SQL Server

A monthly ETL process for vehicle loan-profit estimates, built in SQL Server for a Data Engineering assignment at Nackademin.

The solution stages and validates monthly vehicle records, applies interest-rate and risk adjustments, and writes a separate result table for each month. It also records execution details and includes a SQL Server Agent job and optional Database Mail notifications.

## Project files

- `DE25_Assignment_1_Ghane_Jahanshahi.sql` — database setup, sample data, stored procedures, and monthly Agent job. This is the main entry point.
- `tests/Banking_ETL_Reference_Validation.sql` — checks May 2025 and November 2026 results against the assignment's five reference rows.
- `tests/Banking_ETL_ReferenceAligned_Regression_Test.sql` — checks reruns, missing-source error logging, and Agent job configuration.

## Running the project

Requires Microsoft SQL Server, SSMS (or an equivalent SQL client), permission to create database objects, and SQL Server Agent for job scheduling.

1. Execute the main SQL file in SSMS. It creates `BankingEtlDb`, loads sample data, defines the stored procedures, and configures the Agent job.
2. Run the reference-validation script, followed by the regression-test script, in that order. **These scripts execute the ETL, replace the relevant monthly result tables, add log entries, and can send emails if notifications are enabled.**

The monthly procedure can also be run directly:

```sql
USE BankingEtlDb;
GO
EXEC dbo.usp_GenerateLoanProfitEstimates @YearMonth = '202505';
EXEC dbo.usp_GenerateLoanProfitEstimates @YearMonth = '202611';
```

Without a month argument, the procedure uses the current month. The Agent job is configured for the **2nd of each month at 08:00 server time**. It requires a corresponding `CarInformation_YYYYMM` source table; if that table is absent, the run is logged as failed. The Agent schedule should be disabled in an unattended test environment until its monthly source data is available.

## Calculation reference

The assignment materials contain different calculation examples. This implementation follows the displayed *Resultattabell* and the workbook's `Calculated` sheet: the sample's estimated monthly payments use 36 periods, and the displayed depreciation amount uses 10% of vehicle price. These assumptions reproduce the five supplied reference rows; they are not independently confirmed as general business rules for arbitrary vehicle data.

## Verification

The May 2025 and November 2026 examples passed the five-row reference checks in SQL Server. Reruns preserved output rows, the previous-interest-rate fallback was exercised for November, and a missing source table produced a logged error (`50002`). The Agent job was started manually and completed successfully. These tests are separate from an unattended scheduled run.

## Email configuration

Notifications are disabled by default after a fresh database installation. They use an existing SQL Server Database Mail profile, configured separately on the server. No SMTP passwords or mail credentials are included in this repository.

```sql
USE BankingEtlDb;
GO
UPDATE dbo.EtlEmailSettings
SET Enabled = 1,
    MailProfile = N'YOUR_DATABASE_MAIL_PROFILE',
    Recipients = N'you@example.com'
WHERE SettingsId = 1;
```

The execution-evidence PDF is kept outside the repository because its screenshots contain a personal email address.
