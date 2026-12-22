/* ============================================================================
   10_Transactions - GIAO DỊCH BÁN HÀNG TỰ ĐỘNG TÁCH LÔ THEO FEFO
   Minh họa: BEGIN TRAN / COMMIT / ROLLBACK, XACT_ABORT, UPDLOCK/HOLDLOCK
   Chạy sau: 01_CreateDatabase.sql, 02_InsertSampleData.sql, 07_Triggers.sql
   ============================================================================ */

USE PharmacyManagementDB;
GO

CREATE OR ALTER PROCEDURE dbo.sp_SellDrug_FEFO
    @InvoiceID  INT,
    @DrugID     INT,
    @UnitID     INT,
    @Quantity   INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @Quantity <= 0
        THROW 50201, N'Số lượng bán phải lớn hơn 0.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Lấy hệ số quy đổi và đơn giá bán hiện hành
        DECLARE @ConversionRate INT, @SellingPrice DECIMAL(18,2);

        SELECT
            @ConversionRate = ConversionRate,
            @SellingPrice   = SellingPrice
        FROM dbo.DrugUnits
        WHERE DrugID = @DrugID AND UnitID = @UnitID;

        IF @ConversionRate IS NULL
            THROW 50202, N'Thuốc chưa được cấu hình đơn vị tính này trong DrugUnits.', 1;

        DECLARE @BaseQtyNeeded INT = @Quantity * @ConversionRate;
        DECLARE @Remaining     INT = @BaseQtyNeeded;

        -- 2. Khóa kiểm tra tổng tồn khả dụng theo FEFO (chống bán âm khi đồng thời)
        DECLARE @TotalAvailable INT;
        SELECT @TotalAvailable = ISNULL(SUM(QuantityOnHand), 0)
        FROM dbo.DrugBatches WITH (UPDLOCK, HOLDLOCK)
        WHERE DrugID = @DrugID
          AND Status = 'ACTIVE'
          AND QuantityOnHand > 0
          AND ExpiryDate > CAST(SYSDATETIME() AS DATE);

        IF @TotalAvailable < @BaseQtyNeeded
            THROW 50203, N'Tồn kho khả dụng không đủ để xuất bán theo FEFO.', 1;

        -- 3. Duyệt từng lô có hạn gần nhất trước (FEFO) và trừ tồn kho
        DECLARE @BatchID INT, @BatchQty INT, @BatchCost DECIMAL(18,2), @TakeBaseQty INT;

        DECLARE cur_FEFO CURSOR LOCAL FAST_FORWARD FOR
            SELECT BatchID, QuantityOnHand, ImportUnitCost
            FROM dbo.DrugBatches WITH (UPDLOCK, HOLDLOCK)
            WHERE DrugID = @DrugID
              AND Status = 'ACTIVE'
              AND QuantityOnHand > 0
              AND ExpiryDate > CAST(SYSDATETIME() AS DATE)
            ORDER BY ExpiryDate ASC, BatchID ASC;

        OPEN cur_FEFO;
        FETCH NEXT FROM cur_FEFO INTO @BatchID, @BatchQty, @BatchCost;

        WHILE @@FETCH_STATUS = 0 AND @Remaining > 0
        BEGIN
            SET @TakeBaseQty = CASE WHEN @BatchQty >= @Remaining THEN @Remaining ELSE @BatchQty END;

            -- Lưu theo ĐVT cơ bản (ConversionRate = 1) để tách lô lẻ chính xác
            INSERT INTO dbo.SalesInvoiceDetails
                (InvoiceID, BatchID, UnitID, ConversionRate, Quantity, UnitPrice, UnitCostSnapshot)
            SELECT
                @InvoiceID,
                @BatchID,
                d.BaseUnitID,
                1,
                @TakeBaseQty,
                CONVERT(DECIMAL(18,2), @SellingPrice / @ConversionRate),
                @BatchCost
            FROM dbo.Drugs d
            WHERE d.DrugID = @DrugID;

            UPDATE dbo.DrugBatches
            SET QuantityOnHand = QuantityOnHand - @TakeBaseQty
            WHERE BatchID = @BatchID;

            SET @Remaining = @Remaining - @TakeBaseQty;
            FETCH NEXT FROM cur_FEFO INTO @BatchID, @BatchQty, @BatchCost;
        END;

        CLOSE cur_FEFO;
        DEALLOCATE cur_FEFO;

        -- 4. Cập nhật lại tổng tiền hóa đơn
        UPDATE dbo.SalesInvoices
        SET SubTotal = ISNULL((SELECT SUM(LineTotal) FROM dbo.SalesInvoiceDetails WHERE InvoiceID = @InvoiceID), 0)
        WHERE InvoiceID = @InvoiceID;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

PRINT N'Tạo thủ tục giao dịch bán hàng FEFO (sp_SellDrug_FEFO) thành công!';
GO
