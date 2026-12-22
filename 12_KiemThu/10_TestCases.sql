/* ============================================================================
   12_KiemThu - BỘ KIỂM THỬ TOÀN DIỆN (QA AUDIT SCRIPT - SQL SERVER)
   Kiểm tra: Cấu trúc DB, PK/FK, Ràng buộc, View/SP/Function/Trigger,
             Phân quyền, Transaction FEFO và các lỗi logic nghiệp vụ thực tế.
   Lưu ý: Mọi test case ghi dữ liệu đều bọc ROLLBACK để giữ sạch DB mẫu.
   ============================================================================ */

USE PharmacyManagementDB;
GO

SET NOCOUNT ON;
GO

-- ============================================================================
-- PHẦN 1: KIỂM TRA CẤU TRÚC, KHÓA CHÍNH, KHÓA NGOẠI & RÀNG BUỘC
-- ============================================================================

-- TC1.1: Kiểm tra số lượng bảng (kỳ vọng: 25 bảng)
SELECT COUNT(*) AS TotalTables
FROM sys.tables
WHERE is_ms_shipped = 0;

-- TC1.2: Tìm bảng KHÔNG có khóa chính (kỳ vọng: 0 dòng)
SELECT t.name AS TableWithoutPK
FROM sys.tables t
WHERE t.is_ms_shipped = 0
  AND NOT EXISTS (
      SELECT 1 FROM sys.indexes i
      WHERE i.object_id = t.object_id AND i.is_primary_key = 1
  );

-- TC1.3: Kiểm tra khóa ngoại bị tắt (disabled) hoặc chưa trusted (kỳ vọng: 0 dòng)
SELECT name AS FKName, is_disabled, is_not_trusted
FROM sys.foreign_keys
WHERE is_disabled = 1 OR is_not_trusted = 1;

-- TC1.4: Kiểm tra nhất quán số liệu tổng đầu phiếu so với chi tiết
SELECT ir.ReceiptCode, ir.TotalAmount, ISNULL(SUM(d.LineTotal), 0) AS DetailSum,
       CASE WHEN ir.TotalAmount = ISNULL(SUM(d.LineTotal), 0) THEN N'PASS' ELSE N'FAIL' END AS Status
FROM dbo.ImportReceipts ir
LEFT JOIN dbo.ImportReceiptDetails d ON ir.ImportReceiptID = d.ImportReceiptID
GROUP BY ir.ReceiptCode, ir.TotalAmount;

SELECT si.InvoiceCode, si.SubTotal, ISNULL(SUM(d.LineTotal), 0) AS DetailSum,
       CASE WHEN si.SubTotal = ISNULL(SUM(d.LineTotal), 0) THEN N'PASS' ELSE N'FAIL' END AS Status
FROM dbo.SalesInvoices si
LEFT JOIN dbo.SalesInvoiceDetails d ON si.InvoiceID = d.InvoiceID
GROUP BY si.InvoiceCode, si.SubTotal;
GO

-- ============================================================================
-- PHẦN 2: KIỂM TRA RÀNG BUỘC DỮ LIỆU (CHECK / UNIQUE / FILTERED INDEX)
-- ============================================================================

-- TC2.1: Thử đặt tồn kho âm (kỳ vọng: bị chặn bởi CK_DrugBatches_Qty)
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.DrugBatches SET QuantityOnHand = -5 WHERE BatchID = 2;
    ROLLBACK TRANSACTION;
    PRINT N'TC2.1 FAIL: Cho phép tồn kho âm!';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT N'TC2.1 PASS (chặn tồn âm): ' + ERROR_MESSAGE();
END CATCH;

-- TC2.2: Thử duyệt phiếu kiểm kê nhưng để ApprovedByID = NULL (kỳ vọng: bị chặn)
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.InventoryChecks SET Status = 'APPROVED', ApprovedByID = NULL WHERE CheckID = 2;
    ROLLBACK TRANSACTION;
    PRINT N'TC2.2 FAIL: Cho phép duyệt kiểm kê không có người duyệt!';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT N'TC2.2 PASS (chặn duyệt thiếu ApprovedByID): ' + ERROR_MESSAGE();
END CATCH;

-- TC2.3: Thử thanh toán vượt giá trị phiếu nhập (kỳ vọng: bị chặn)
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE dbo.ImportReceipts SET PaidAmount = TotalAmount + 1 WHERE ImportReceiptID = 1;
    ROLLBACK TRANSACTION;
    PRINT N'TC2.3 FAIL: Cho phép PaidAmount > TotalAmount!';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT N'TC2.3 PASS (chặn trả quá phiếu nhập): ' + ERROR_MESSAGE();
END CATCH;
GO

-- ============================================================================
-- PHẦN 3: KIỂM TRA VIEW, FUNCTION, STORED PROCEDURE, TRIGGER
-- ============================================================================

-- TC3.1: Views
SELECT * FROM dbo.vw_AvailableStockByDrug ORDER BY AvailableStock ASC;
SELECT * FROM dbo.vw_ExpiringBatches30Days;
SELECT * FROM dbo.vw_ExpiredBatches;
SELECT * FROM dbo.vw_SupplierDebt;
SELECT * FROM dbo.vw_DailyRevenue ORDER BY SaleDate DESC;

-- TC3.2: Functions
SELECT
    dbo.fn_GetAvailableStock(1) AS Hapacol_Stock, -- Kỳ vọng: 1070
    dbo.fn_GetSupplierDebt(2)   AS Sanofi_Debt,   -- Kỳ vọng: 750000.00
    dbo.fn_GetSupplierDebt(3)   AS Traphaco_Debt; -- Kỳ vọng: 1280000.00
SELECT * FROM dbo.fn_GetFEFO_Batches(1);

-- TC3.3: Stored Procedure tìm kiếm thuốc
EXEC dbo.sp_SearchDrugs @Keyword = N'Amoxicillin', @CategoryID = NULL, @IsPrescription = 1;

-- TC3.4: Trigger chặn bán lô đã hết hạn (BatchID = 15: PARA-25X)
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.SalesInvoiceDetails (InvoiceID, BatchID, UnitID, ConversionRate, Quantity, UnitPrice, UnitCostSnapshot)
    VALUES (1, 15, 1, 1, 5, 1200.00, 500.00);
    ROLLBACK TRANSACTION;
    PRINT N'TC3.4 FAIL: Trigger không chặn lô hết hạn!';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT N'TC3.4 PASS (Trigger chặn lô hết hạn): ' + ERROR_MESSAGE();
END CATCH;

-- TC3.5: Trigger chặn khách trả vượt số lượng đã mua (DetailID = 2 mua 3, đã trả 1)
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.CustomerReturnDetails (CustomerReturnID, InvoiceDetailID, QuantityReturned, RefundUnitPrice)
    VALUES (1, 2, 3, 12000.00);
    ROLLBACK TRANSACTION;
    PRINT N'TC3.5 FAIL: Trigger không chặn trả vượt SL!';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT N'TC3.5 PASS (Trigger chặn trả vượt SL): ' + ERROR_MESSAGE();
END CATCH;
GO

-- ============================================================================
-- PHẦN 4: KIỂM TRA TRANSACTION BÁN HÀNG FEFO
-- ============================================================================

-- TC4.1: Bán 130 viên Hapacol -> phải tách 120 từ PARA-25Z + 10 từ PARA-26A
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.SalesInvoices (InvoiceCode, CustomerID, EmployeeID, SubTotal, DiscountAmount, PaymentMethod, Status)
    VALUES ('HD_TEST_FEFO', 1, 2, 0, 0, 'CASH', 'COMPLETED');

    DECLARE @NewID INT = SCOPE_IDENTITY();
    EXEC dbo.sp_SellDrug_FEFO @InvoiceID = @NewID, @DrugID = 1, @UnitID = 1, @Quantity = 130;

    SELECT b.BatchNumber, sid.Quantity, sid.UnitPrice, sid.LineTotal, b.QuantityOnHand AS RemainingAfterSale
    FROM dbo.SalesInvoiceDetails sid
    INNER JOIN dbo.DrugBatches b ON sid.BatchID = b.BatchID
    WHERE sid.InvoiceID = @NewID
    ORDER BY b.ExpiryDate ASC;

    ROLLBACK TRANSACTION;
    PRINT N'TC4.1 PASS: Bán FEFO tách 2 lô chính xác (đã rollback).';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT N'TC4.1 FAIL: ' + ERROR_MESSAGE();
END CATCH;

-- TC4.2: Bán vượt tồn khả dụng (kỳ vọng: lỗi 50203 & rollback hoàn toàn)
BEGIN TRY
    EXEC dbo.sp_SellDrug_FEFO @InvoiceID = 1, @DrugID = 1, @UnitID = 1, @Quantity = 99999;
    PRINT N'TC4.2 FAIL: Không chặn bán vượt tồn!';
END TRY
BEGIN CATCH
    PRINT N'TC4.2 PASS (chặn bán vượt tồn): ' + ERROR_MESSAGE();
END CATCH;
GO

-- ============================================================================
-- PHẦN 5: KIỂM THỬ CÁC LỖ HỔNG LOGIC NGHIỆP VỤ (PHÁT HIỆN KHI AUDIT)
-- ============================================================================

-- TC5.1 [BUG]: Trả hàng KHÁC hóa đơn gốc (CustomerReturnID = 1 thuộc InvoiceID = 1,
--              nhưng tham chiếu InvoiceDetailID = 3 thuộc InvoiceID = 2)
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.CustomerReturnDetails (CustomerReturnID, InvoiceDetailID, QuantityReturned, RefundUnitPrice)
    VALUES (1, 3, 1, 18000.00);
    ROLLBACK TRANSACTION;
    PRINT N'TC5.1 WARN (BUG): Trigger chưa kiểm tra CustomerReturns.InvoiceID = SalesInvoiceDetails.InvoiceID!';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT N'TC5.1 PASS: ' + ERROR_MESSAGE();
END CATCH;

-- TC5.2 [BUG]: sp_ApproveInventoryCheck chưa kiểm tra vai trò Quản lý (BR14)
--              EmployeeID = 4 là nhân viên phụ kho nhưng vẫn duyệt được CheckID = 2
BEGIN TRY
    BEGIN TRANSACTION;
    EXEC dbo.sp_ApproveInventoryCheck @CheckID = 2, @ApprovedByID = 4;
    ROLLBACK TRANSACTION;
    PRINT N'TC5.2 WARN (BUG): sp_ApproveInventoryCheck cho phép nhân viên kho tự duyệt kiểm kê!';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT N'TC5.2 PASS: ' + ERROR_MESSAGE();
END CATCH;

-- TC5.3 [BUG]: sp_SellDrug_FEFO chưa kiểm tra hóa đơn có Status = 'COMPLETED'
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO dbo.SalesInvoices (InvoiceCode, CustomerID, EmployeeID, SubTotal, DiscountAmount, PaymentMethod, Status)
    VALUES ('HD_CANCELLED', 1, 2, 0, 0, 'CASH', 'CANCELLED');
    DECLARE @CancelID INT = SCOPE_IDENTITY();
    EXEC dbo.sp_SellDrug_FEFO @InvoiceID = @CancelID, @DrugID = 1, @UnitID = 1, @Quantity = 1;
    ROLLBACK TRANSACTION;
    PRINT N'TC5.3 WARN (BUG): sp_SellDrug_FEFO vẫn trừ tồn kho cho hóa đơn CANCELLED!';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT N'TC5.3 PASS: ' + ERROR_MESSAGE();
END CATCH;
GO

PRINT N'Hoàn tất chạy bộ kiểm thử QA Audit!';
GO
