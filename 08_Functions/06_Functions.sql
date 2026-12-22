/* ============================================================================
   08_Functions - CÁC HÀM NGƯỜI DÙNG ĐỊNH NGHĨA (SQL SERVER / T-SQL)
   Chạy sau: 01_CreateDatabase.sql & 02_InsertSampleData.sql
   ============================================================================ */

USE PharmacyManagementDB;
GO

-- 1. Scalar Function: Trả về tổng tồn kho khả dụng (lô ACTIVE còn hạn) của 1 thuốc
CREATE OR ALTER FUNCTION dbo.fn_GetAvailableStock (@DrugID INT)
RETURNS INT
AS
BEGIN
    DECLARE @TotalStock INT;

    SELECT @TotalStock = ISNULL(SUM(QuantityOnHand), 0)
    FROM dbo.DrugBatches
    WHERE DrugID = @DrugID
      AND Status = 'ACTIVE'
      AND QuantityOnHand > 0
      AND ExpiryDate > CAST(SYSDATETIME() AS DATE);

    RETURN ISNULL(@TotalStock, 0);
END;
GO

-- 2. Scalar Function: Trả về tổng công nợ hiện tại của 1 nhà cung cấp
CREATE OR ALTER FUNCTION dbo.fn_GetSupplierDebt (@SupplierID INT)
RETURNS DECIMAL(18,2)
AS
BEGIN
    DECLARE @Debt DECIMAL(18,2);

    SELECT @Debt = ISNULL(SUM(TotalAmount - PaidAmount), 0)
    FROM dbo.ImportReceipts
    WHERE SupplierID = @SupplierID
      AND Status = 'CONFIRMED';

    RETURN ISNULL(@Debt, 0);
END;
GO

-- 3. Inline Table-Valued Function: Gợi ý danh sách lô xuất theo thứ tự FEFO
CREATE OR ALTER FUNCTION dbo.fn_GetFEFO_Batches (@DrugID INT)
RETURNS TABLE
AS
RETURN
(
    SELECT
        ROW_NUMBER() OVER (ORDER BY b.ExpiryDate ASC, b.BatchID ASC) AS PickOrder,
        b.BatchID,
        b.BatchNumber,
        b.ExpiryDate,
        DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), b.ExpiryDate) AS DaysRemaining,
        b.QuantityOnHand,
        b.ImportUnitCost
    FROM dbo.DrugBatches b
    WHERE b.DrugID = @DrugID
      AND b.Status = 'ACTIVE'
      AND b.QuantityOnHand > 0
      AND b.ExpiryDate > CAST(SYSDATETIME() AS DATE)
);
GO

PRINT N'Tạo 3 Functions thành công!';
GO
