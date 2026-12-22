/* ============================================================================
   06_Views - CÁC VIEW BÁO CÁO NGHIỆP VỤ (SQL SERVER / T-SQL)
   Chạy sau: 01_CreateDatabase.sql & 02_InsertSampleData.sql
   ============================================================================ */

USE PharmacyManagementDB;
GO

-- 1. View tồn kho khả dụng theo từng loại thuốc (chỉ tính lô ACTIVE còn hạn)
CREATE OR ALTER VIEW dbo.vw_AvailableStockByDrug
AS
SELECT
    d.DrugID,
    d.DrugCode,
    d.DrugName,
    c.CategoryName,
    u.UnitName AS BaseUnit,
    d.MinStockQty,
    ISNULL(SUM(
        CASE
            WHEN b.Status = 'ACTIVE' AND b.ExpiryDate > CAST(SYSDATETIME() AS DATE)
            THEN b.QuantityOnHand
            ELSE 0
        END
    ), 0) AS AvailableStock,
    CASE
        WHEN ISNULL(SUM(
            CASE
                WHEN b.Status = 'ACTIVE' AND b.ExpiryDate > CAST(SYSDATETIME() AS DATE)
                THEN b.QuantityOnHand
                ELSE 0
            END
        ), 0) <= d.MinStockQty THEN N'Cần nhập thêm'
        ELSE N'Ổn định'
    END AS StockStatus
FROM dbo.Drugs d
INNER JOIN dbo.DrugCategories c ON d.CategoryID = c.CategoryID
INNER JOIN dbo.Units u          ON d.BaseUnitID = u.UnitID
LEFT JOIN dbo.DrugBatches b     ON d.DrugID = b.DrugID
WHERE d.IsActive = 1
GROUP BY d.DrugID, d.DrugCode, d.DrugName, c.CategoryName, u.UnitName, d.MinStockQty;
GO

-- 2. View cảnh báo lô thuốc sắp hết hạn trong 30 ngày tới
CREATE OR ALTER VIEW dbo.vw_ExpiringBatches30Days
AS
SELECT
    b.BatchID,
    d.DrugCode,
    d.DrugName,
    b.BatchNumber,
    b.ExpiryDate,
    DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), b.ExpiryDate) AS DaysRemaining,
    b.QuantityOnHand,
    b.Status
FROM dbo.DrugBatches b
INNER JOIN dbo.Drugs d ON b.DrugID = d.DrugID
WHERE b.QuantityOnHand > 0
  AND b.ExpiryDate > CAST(SYSDATETIME() AS DATE)
  AND b.ExpiryDate <= DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE));
GO

-- 3. View lô thuốc đã hết hạn còn tồn kho
CREATE OR ALTER VIEW dbo.vw_ExpiredBatches
AS
SELECT
    b.BatchID,
    d.DrugCode,
    d.DrugName,
    b.BatchNumber,
    b.ExpiryDate,
    ABS(DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), b.ExpiryDate)) AS DaysExpired,
    b.QuantityOnHand,
    b.ImportUnitCost,
    CONVERT(DECIMAL(18,2), b.QuantityOnHand * b.ImportUnitCost) AS EstimatedLossValue,
    b.Status
FROM dbo.DrugBatches b
INNER JOIN dbo.Drugs d ON b.DrugID = d.DrugID
WHERE b.QuantityOnHand > 0
  AND (b.ExpiryDate <= CAST(SYSDATETIME() AS DATE) OR b.Status = 'EXPIRED');
GO

-- 4. View tổng hợp công nợ nhà cung cấp
CREATE OR ALTER VIEW dbo.vw_SupplierDebt
AS
SELECT
    s.SupplierID,
    s.SupplierCode,
    s.SupplierName,
    COUNT(ir.ImportReceiptID) AS ConfirmedReceipts,
    SUM(ir.TotalAmount) AS TotalImported,
    SUM(ir.PaidAmount) AS TotalPaid,
    SUM(ir.TotalAmount - ir.PaidAmount) AS OutstandingDebt
FROM dbo.Suppliers s
INNER JOIN dbo.ImportReceipts ir ON s.SupplierID = ir.SupplierID
WHERE ir.Status = 'CONFIRMED'
GROUP BY s.SupplierID, s.SupplierCode, s.SupplierName
HAVING SUM(ir.TotalAmount - ir.PaidAmount) > 0;
GO

-- 5. View doanh thu theo ngày
CREATE OR ALTER VIEW dbo.vw_DailyRevenue
AS
SELECT
    CAST(InvoiceDate AS DATE) AS SaleDate,
    COUNT(InvoiceID) AS InvoiceCount,
    SUM(SubTotal) AS GrossSales,
    SUM(DiscountAmount) AS TotalDiscount,
    SUM(FinalAmount) AS NetRevenue
FROM dbo.SalesInvoices
WHERE Status = 'COMPLETED'
GROUP BY CAST(InvoiceDate AS DATE);
GO

PRINT N'Tạo 5 Views thành công!';
GO
