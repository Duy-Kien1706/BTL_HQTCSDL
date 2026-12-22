/* ============================================================================
   07_StoredProcedures - CÁC THỦ TỤC NGHIỆP VỤ (SQL SERVER / T-SQL)
   Chạy sau: 01_CreateDatabase.sql & 02_InsertSampleData.sql
   ============================================================================ */

USE PharmacyManagementDB;
GO

-- 1. Tìm kiếm thuốc đa điều kiện kèm tồn kho khả dụng
CREATE OR ALTER PROCEDURE dbo.sp_SearchDrugs
    @Keyword        NVARCHAR(100) = NULL,
    @CategoryID     INT           = NULL,
    @IsPrescription BIT           = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        d.DrugID,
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
    GROUP BY d.DrugID, d.DrugCode, d.DrugName, d.ActiveIngredient, d.Strength, c.CategoryName, d.IsPrescription
    ORDER BY d.DrugName;
END;
GO

-- 2. Xác nhận phiếu nhập kho: tự động tạo/cập nhật tồn lô & tính tổng tiền
CREATE OR ALTER PROCEDURE dbo.sp_ConfirmImportReceipt
    @ImportReceiptID INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.ImportReceipts WHERE ImportReceiptID = @ImportReceiptID AND Status = 'DRAFT')
            THROW 50101, N'Phiếu nhập không tồn tại hoặc không ở trạng thái DRAFT.', 1;

        DECLARE @DetailID INT, @DrugID INT, @BatchNumber VARCHAR(50),
                @MfgDate DATE, @ExpDate DATE, @Qty INT, @Rate INT,
                @UnitCost DECIMAL(18,2), @BatchID INT, @BaseCost DECIMAL(18,2);

        DECLARE cur_Import CURSOR LOCAL FAST_FORWARD FOR
            SELECT ImportDetailID, DrugID, BatchNumber, ManufactureDate, ExpiryDate, Quantity, ConversionRate, UnitCost
            FROM dbo.ImportReceiptDetails
            WHERE ImportReceiptID = @ImportReceiptID;

        OPEN cur_Import;
        FETCH NEXT FROM cur_Import INTO @DetailID, @DrugID, @BatchNumber, @MfgDate, @ExpDate, @Qty, @Rate, @UnitCost;

        WHILE @@FETCH_STATUS = 0
        BEGIN
            SET @BaseCost = CONVERT(DECIMAL(18,2), @UnitCost / @Rate);

            SELECT @BatchID = BatchID
            FROM dbo.DrugBatches WITH (UPDLOCK, HOLDLOCK)
            WHERE DrugID = @DrugID AND BatchNumber = @BatchNumber AND ExpiryDate = @ExpDate;

            IF @BatchID IS NULL
            BEGIN
                INSERT INTO dbo.DrugBatches (DrugID, BatchNumber, ManufactureDate, ExpiryDate, ImportUnitCost, QuantityOnHand, Status)
                VALUES (@DrugID, @BatchNumber, @MfgDate, @ExpDate, @BaseCost, @Qty * @Rate, 'ACTIVE');
                SET @BatchID = SCOPE_IDENTITY();
            END
            ELSE
            BEGIN
                UPDATE dbo.DrugBatches
                SET QuantityOnHand = QuantityOnHand + (@Qty * @Rate),
                    ImportUnitCost = @BaseCost
                WHERE BatchID = @BatchID;
            END;

            UPDATE dbo.ImportReceiptDetails
            SET BatchID = @BatchID
            WHERE ImportDetailID = @DetailID;

            SET @BatchID = NULL;
            FETCH NEXT FROM cur_Import INTO @DetailID, @DrugID, @BatchNumber, @MfgDate, @ExpDate, @Qty, @Rate, @UnitCost;
        END;

        CLOSE cur_Import;
        DEALLOCATE cur_Import;

        UPDATE ir
        SET ir.Status = 'CONFIRMED',
            ir.TotalAmount = ISNULL((SELECT SUM(LineTotal) FROM dbo.ImportReceiptDetails WHERE ImportReceiptID = @ImportReceiptID), 0)
        FROM dbo.ImportReceipts ir
        WHERE ir.ImportReceiptID = @ImportReceiptID;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- 3. Duyệt phiếu kiểm kê: đồng bộ tồn kho thực tế vào bảng DrugBatches
CREATE OR ALTER PROCEDURE dbo.sp_ApproveInventoryCheck
    @CheckID      INT,
    @ApprovedByID INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.InventoryChecks WHERE CheckID = @CheckID AND Status = 'DRAFT')
            THROW 50102, N'Phiếu kiểm kê không tồn tại hoặc không ở trạng thái DRAFT.', 1;

        UPDATE b
        SET b.QuantityOnHand = d.ActualQty
        FROM dbo.DrugBatches b
        INNER JOIN dbo.InventoryCheckDetails d ON b.BatchID = d.BatchID
        WHERE d.CheckID = @CheckID;

        UPDATE dbo.InventoryChecks
        SET Status = 'APPROVED',
            ApprovedByID = @ApprovedByID
        WHERE CheckID = @CheckID;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

PRINT N'Tạo 3 Stored Procedures thành công!';
GO
