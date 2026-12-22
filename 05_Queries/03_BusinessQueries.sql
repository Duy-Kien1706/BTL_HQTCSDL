/* ============================================================================
   HỆ THỐNG QUẢN LÝ NHÀ THUỐC - BỘ CÂU TRUY VẤN SQL NGHIỆP VỤ (SQL SERVER)
   Yêu cầu: Chạy sau 01_CreateDatabase.sql và 02_InsertSampleData.sql.
   Cấu trúc: 8 nhóm nghiệp vụ, 16 truy vấn thực tế tương thích 100% schema.
   ============================================================================ */

USE PharmacyManagementDB;
GO

-- ============================================================================
-- NHÓM 1: TRUY VẤN CƠ BẢN
-- ============================================================================

-- Q1.1: Liệt kê các thuốc kê đơn (Rx) đang kinh doanh
SELECT
    DrugCode,
    DrugName,
    ActiveIngredient,
    Strength,
    DosageForm,
    MinStockQty
FROM dbo.Drugs
WHERE IsPrescription = 1
  AND IsActive = 1
ORDER BY DrugName ASC;
GO

-- Q1.2: Danh sách khách hàng có tiền sử dị ứng thuốc (ưu tiên điểm tích lũy cao)
SELECT
    CustomerCode,
    FullName,
    Phone,
    AllergyNote,
    LoyaltyPoints
FROM dbo.Customers
WHERE AllergyNote IS NOT NULL
  AND IsActive = 1
ORDER BY LoyaltyPoints DESC;
GO

-- ============================================================================
-- NHÓM 2: TRUY VẤN JOIN NHIỀU BẢNG
-- ============================================================================

-- Q2.1: Thông tin đầy đủ danh mục thuốc kèm nhóm, hãng SX, nước SX, ĐVT cơ bản & giá bán mặc định
SELECT
    d.DrugCode,
    d.DrugName,
    c.CategoryName,
    m.ManufacturerName,
    m.Country,
    ub.UnitName AS BaseUnit,
    us.UnitName AS DefaultSaleUnit,
    du.SellingPrice AS DefaultSellingPrice,
    CASE WHEN d.IsPrescription = 1 THEN N'Kê đơn (Rx)' ELSE N'Không kê đơn (OTC)' END AS DrugType
FROM dbo.Drugs d
INNER JOIN dbo.DrugCategories c ON d.CategoryID = c.CategoryID
INNER JOIN dbo.Manufacturers m  ON d.ManufacturerID = m.ManufacturerID
INNER JOIN dbo.Units ub         ON d.BaseUnitID = ub.UnitID
LEFT JOIN dbo.DrugUnits du      ON d.DrugID = du.DrugID AND du.IsDefaultSale = 1
LEFT JOIN dbo.Units us          ON du.UnitID = us.UnitID
WHERE d.IsActive = 1
ORDER BY c.CategoryName, d.DrugName;
GO

-- Q2.2: Xem chi tiết hóa đơn bán hàng 'HD202612002' (kèm thuốc, số lô xuất, ĐVT, NV, KH)
SELECT
    si.InvoiceCode,
    si.InvoiceDate,
    ISNULL(cu.FullName, N'Khách vãng lai') AS CustomerName,
    e.FullName AS CashierName,
    si.DoctorName,
    si.HospitalName,
    d.DrugName,
    b.BatchNumber,
    b.ExpiryDate,
    u.UnitName AS SaleUnit,
    sid.Quantity,
    sid.UnitPrice,
    sid.LineTotal,
    si.DiscountAmount,
    si.FinalAmount
FROM dbo.SalesInvoices si
LEFT JOIN dbo.Customers cu            ON si.CustomerID = cu.CustomerID
INNER JOIN dbo.Employees e            ON si.EmployeeID = e.EmployeeID
INNER JOIN dbo.SalesInvoiceDetails sid ON si.InvoiceID = sid.InvoiceID
INNER JOIN dbo.DrugBatches b          ON sid.BatchID = b.BatchID
INNER JOIN dbo.Drugs d                ON b.DrugID = d.DrugID
INNER JOIN dbo.Units u                ON sid.UnitID = u.UnitID
WHERE si.InvoiceCode = 'HD202612002';
GO

-- ============================================================================
-- NHÓM 3: TRUY VẤN GROUP BY VÀ HAVING
-- ============================================================================

-- Q3.1: Thống kê doanh thu theo nhân viên (chỉ lấy NV có doanh thu >= 200.000đ)
SELECT
    e.EmployeeCode,
    e.FullName,
    COUNT(si.InvoiceID) AS TotalInvoices,
    SUM(si.FinalAmount) AS TotalRevenue
FROM dbo.Employees e
INNER JOIN dbo.SalesInvoices si ON e.EmployeeID = si.EmployeeID
WHERE si.Status = 'COMPLETED'
GROUP BY e.EmployeeCode, e.FullName
HAVING SUM(si.FinalAmount) >= 200000
ORDER BY TotalRevenue DESC;
GO

-- Q3.2: Danh sách nhà cung cấp còn công nợ phải trả (> 0) từ phiếu nhập CONFIRMED
SELECT
    s.SupplierCode,
    s.SupplierName,
    COUNT(ir.ImportReceiptID) AS ConfirmedReceipts,
    SUM(ir.TotalAmount) AS TotalImported,
    SUM(ir.PaidAmount) AS TotalPaid,
    SUM(ir.TotalAmount - ir.PaidAmount) AS OutstandingDebt
FROM dbo.Suppliers s
INNER JOIN dbo.ImportReceipts ir ON s.SupplierID = ir.SupplierID
WHERE ir.Status = 'CONFIRMED'
GROUP BY s.SupplierCode, s.SupplierName
HAVING SUM(ir.TotalAmount - ir.PaidAmount) > 0
ORDER BY OutstandingDebt DESC;
GO

-- ============================================================================
-- NHÓM 4: TRUY VẤN SỬ DỤNG SUBQUERY
-- ============================================================================

-- Q4.1: Các thuốc có giá bán đơn vị mặc định cao hơn giá bán trung bình
SELECT
    d.DrugCode,
    d.DrugName,
    u.UnitName AS DefaultSaleUnit,
    du.SellingPrice
FROM dbo.Drugs d
INNER JOIN dbo.DrugUnits du ON d.DrugID = du.DrugID AND du.IsDefaultSale = 1
INNER JOIN dbo.Units u      ON du.UnitID = u.UnitID
WHERE du.SellingPrice > (
    SELECT AVG(SellingPrice)
    FROM dbo.DrugUnits
    WHERE IsDefaultSale = 1
)
ORDER BY du.SellingPrice DESC;
GO

-- Q4.2: Các khách hàng chưa từng phát sinh hóa đơn mua hàng (dùng NOT EXISTS)
SELECT
    c.CustomerCode,
    c.FullName,
    c.Phone,
    c.LoyaltyPoints
FROM dbo.Customers c
WHERE c.IsActive = 1
  AND NOT EXISTS (
      SELECT 1
      FROM dbo.SalesInvoices si
      WHERE si.CustomerID = c.CustomerID
  );
GO

-- ============================================================================
-- NHÓM 5: TRUY VẤN THỐNG KÊ DOANH THU & LỢI NHUẬN
-- ============================================================================

-- Q5.1: Báo cáo doanh thu theo ngày (chỉ tính hóa đơn COMPLETED)
SELECT
    CAST(InvoiceDate AS DATE) AS SaleDate,
    COUNT(InvoiceID) AS InvoiceCount,
    SUM(SubTotal) AS GrossSales,
    SUM(DiscountAmount) AS TotalDiscount,
    SUM(FinalAmount) AS NetRevenue
FROM dbo.SalesInvoices
WHERE Status = 'COMPLETED'
GROUP BY CAST(InvoiceDate AS DATE)
ORDER BY SaleDate DESC;
GO

-- Q5.2: Báo cáo lợi nhuận gộp ước tính theo từng loại thuốc
SELECT
    d.DrugCode,
    d.DrugName,
    SUM(sid.Quantity * sid.ConversionRate) AS BaseUnitsSold,
    SUM(sid.LineTotal) AS GrossRevenue,
    CONVERT(DECIMAL(18,2), SUM(sid.Quantity * sid.ConversionRate * sid.UnitCostSnapshot)) AS CostOfGoodsSold,
    CONVERT(DECIMAL(18,2), SUM(sid.LineTotal) - SUM(sid.Quantity * sid.ConversionRate * sid.UnitCostSnapshot)) AS GrossProfit
FROM dbo.SalesInvoiceDetails sid
INNER JOIN dbo.SalesInvoices si ON sid.InvoiceID = si.InvoiceID
INNER JOIN dbo.DrugBatches b    ON sid.BatchID = b.BatchID
INNER JOIN dbo.Drugs d          ON b.DrugID = d.DrugID
WHERE si.Status = 'COMPLETED'
GROUP BY d.DrugCode, d.DrugName
ORDER BY GrossProfit DESC;
GO

-- ============================================================================
-- NHÓM 6: TRUY VẤN QUẢN LÝ TỒN KHO
-- ============================================================================

-- Q6.1: Cảnh báo thuốc có tồn kho khả dụng (lô ACTIVE còn hạn) <= MinStockQty
SELECT
    d.DrugCode,
    d.DrugName,
    u.UnitName AS BaseUnit,
    d.MinStockQty,
    ISNULL(SUM(
        CASE
            WHEN b.Status = 'ACTIVE' AND b.ExpiryDate > CAST(SYSDATETIME() AS DATE)
            THEN b.QuantityOnHand
            ELSE 0
        END
    ), 0) AS AvailableStock
FROM dbo.Drugs d
INNER JOIN dbo.Units u     ON d.BaseUnitID = u.UnitID
LEFT JOIN dbo.DrugBatches b ON d.DrugID = b.DrugID
WHERE d.IsActive = 1
GROUP BY d.DrugCode, d.DrugName, u.UnitName, d.MinStockQty
HAVING ISNULL(SUM(
    CASE
        WHEN b.Status = 'ACTIVE' AND b.ExpiryDate > CAST(SYSDATETIME() AS DATE)
        THEN b.QuantityOnHand
        ELSE 0
    END
), 0) <= d.MinStockQty
ORDER BY AvailableStock ASC;
GO

-- Q6.2: Gợi ý thứ tự xuất lô theo nguyên tắc FEFO cho thuốc 'Hapacol 500mg'
SELECT
    ROW_NUMBER() OVER (ORDER BY b.ExpiryDate ASC, b.BatchID ASC) AS PickOrder,
    d.DrugCode,
    d.DrugName,
    b.BatchNumber,
    b.ExpiryDate,
    DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), b.ExpiryDate) AS DaysRemaining,
    b.QuantityOnHand,
    u.UnitName AS BaseUnit
FROM dbo.DrugBatches b
INNER JOIN dbo.Drugs d ON b.DrugID = d.DrugID
INNER JOIN dbo.Units u ON d.BaseUnitID = u.UnitID
WHERE d.DrugName = N'Hapacol 500mg'
  AND b.Status = 'ACTIVE'
  AND b.QuantityOnHand > 0
  AND b.ExpiryDate > CAST(SYSDATETIME() AS DATE)
ORDER BY b.ExpiryDate ASC, b.BatchID ASC;
GO

-- ============================================================================
-- NHÓM 7: TRUY VẤN QUẢN LÝ THUỐC HẾT HẠN
-- ============================================================================

-- Q7.1: Danh sách lô thuốc ĐÃ HẾT HẠN nhưng vẫn còn tồn kho (cần lập phiếu xuất hủy)
SELECT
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
  AND (b.ExpiryDate <= CAST(SYSDATETIME() AS DATE) OR b.Status = 'EXPIRED')
ORDER BY b.ExpiryDate ASC;
GO

-- Q7.2: Danh sách lô thuốc SẮP HẾT HẠN trong 30 ngày tới (còn tồn > 0)
SELECT
    d.DrugCode,
    d.DrugName,
    b.BatchNumber,
    b.ExpiryDate,
    DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), b.ExpiryDate) AS DaysLeft,
    b.QuantityOnHand,
    b.Status
FROM dbo.DrugBatches b
INNER JOIN dbo.Drugs d ON b.DrugID = d.DrugID
WHERE b.QuantityOnHand > 0
  AND b.ExpiryDate > CAST(SYSDATETIME() AS DATE)
  AND b.ExpiryDate <= DATEADD(DAY, 30, CAST(SYSDATETIME() AS DATE))
ORDER BY b.ExpiryDate ASC;
GO

-- ============================================================================
-- NHÓM 8: TRUY VẤN TÌM KIẾM VÀ LỌC DỮ LIỆU
-- ============================================================================

-- Q8.1: Tìm kiếm thuốc đa điều kiện (tên/hoạt chất, nhóm thuốc, kê đơn)
DECLARE @Keyword        NVARCHAR(100) = N'Paracetamol'; -- NULL để bỏ qua
DECLARE @CategoryID     INT           = NULL;           -- NULL để bỏ qua
DECLARE @IsPrescription BIT           = NULL;           -- NULL để bỏ qua

SELECT
    d.DrugCode,
    d.DrugName,
    d.ActiveIngredient,
    d.Strength,
    c.CategoryName,
    CASE WHEN d.IsPrescription = 1 THEN N'Rx' ELSE N'OTC' END AS DrugType,
    ISNULL(SUM(
        CASE
            WHEN b.Status = 'ACTIVE' AND b.ExpiryDate > CAST(SYSDATETIME() AS DATE)
            THEN b.QuantityOnHand
            ELSE 0
        END
    ), 0) AS AvailableStock
FROM dbo.Drugs d
INNER JOIN dbo.DrugCategories c ON d.CategoryID = c.CategoryID
LEFT JOIN dbo.DrugBatches b     ON d.DrugID = b.DrugID
WHERE d.IsActive = 1
  AND (@Keyword IS NULL OR d.DrugName LIKE N'%' + @Keyword + N'%' OR d.ActiveIngredient LIKE N'%' + @Keyword + N'%')
  AND (@CategoryID IS NULL OR d.CategoryID = @CategoryID)
  AND (@IsPrescription IS NULL OR d.IsPrescription = @IsPrescription)
GROUP BY d.DrugCode, d.DrugName, d.ActiveIngredient, d.Strength, c.CategoryName, d.IsPrescription
ORDER BY d.DrugName;
GO

-- Q8.2: Tra cứu hóa đơn kê đơn (Rx) trong 30 ngày gần nhất kèm thông tin bác sĩ/bệnh viện
SELECT
    si.InvoiceCode,
    si.InvoiceDate,
    cu.FullName AS CustomerName,
    e.FullName AS PharmacistName,
    si.DoctorName,
    si.HospitalName,
    si.PrescriptionRef,
    si.FinalAmount
FROM dbo.SalesInvoices si
LEFT JOIN dbo.Customers cu ON si.CustomerID = cu.CustomerID
INNER JOIN dbo.Employees e ON si.EmployeeID = e.EmployeeID
WHERE si.Status = 'COMPLETED'
  AND si.InvoiceDate >= DATEADD(DAY, -30, SYSDATETIME())
  AND (si.DoctorName IS NOT NULL OR si.PrescriptionRef IS NOT NULL)
ORDER BY si.InvoiceDate DESC;
GO

PRINT N'Chạy hoàn tất bộ 16 câu truy vấn nghiệp vụ!';
GO
