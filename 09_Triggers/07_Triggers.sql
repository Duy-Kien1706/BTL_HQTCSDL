/* ============================================================================
   09_Triggers - CÁC TRIGGER RÀNG BUỘC TOÀN VẸN NGHIỆP VỤ (SQL SERVER / T-SQL)
   Chạy sau: 01_CreateDatabase.sql & 02_InsertSampleData.sql
   ============================================================================ */

USE PharmacyManagementDB;
GO

-- 1. Trigger chặn bán lô thuốc ĐÃ HẾT HẠN, ĐANG KHÓA hoặc ĐÃ HỦY (BR09)
CREATE OR ALTER TRIGGER dbo.trg_BlockExpiredBatchSale
ON dbo.SalesInvoiceDetails
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN dbo.DrugBatches b ON i.BatchID = b.BatchID
        WHERE b.Status <> 'ACTIVE'
           OR b.ExpiryDate <= CAST(SYSDATETIME() AS DATE)
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50001, N'Không thể bán lô thuốc đã hết hạn, đang khóa hoặc đã xuất hủy!', 1;
    END;
END;
GO

-- 2. Trigger chặn khách trả vượt quá số lượng đã mua ở dòng hóa đơn gốc (BR13)
CREATE OR ALTER TRIGGER dbo.trg_ValidateCustomerReturnQty
ON dbo.CustomerReturnDetails
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM (
            SELECT crd.InvoiceDetailID, SUM(crd.QuantityReturned) AS TotalReturned
            FROM dbo.CustomerReturnDetails crd
            WHERE crd.InvoiceDetailID IN (SELECT DISTINCT InvoiceDetailID FROM inserted)
            GROUP BY crd.InvoiceDetailID
        ) r
        INNER JOIN dbo.SalesInvoiceDetails sid ON r.InvoiceDetailID = sid.InvoiceDetailID
        WHERE r.TotalReturned > sid.Quantity
    )
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50002, N'Số lượng khách trả vượt quá số lượng đã mua trên hóa đơn gốc!', 1;
    END;
END;
GO

PRINT N'Tạo 2 Triggers thành công!';
GO
