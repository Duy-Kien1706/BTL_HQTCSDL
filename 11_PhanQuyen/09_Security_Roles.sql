/* ============================================================================
   11_PhanQuyen - HỆ THỐNG PHÂN QUYỀN SQL SERVER (LOGIN, USER, ROLE)
   Gồm 3 vai trò: Admin, Pharmacist (Dược sĩ), WarehouseStaff (Nhân viên kho)
   Chạy bằng tài khoản sysadmin (sa / Windows Auth admin) trên SSMS.
   Lưu ý: Chạy sau 01_CreateDatabase.sql và 04_Views.sql.
   ============================================================================ */

-- ============================================================================
-- PHẦN 1: TẠO SERVER-LEVEL LOGIN (trên database master)
-- ============================================================================
USE master;
GO

-- Mật khẩu minh họa đạt chính sách độ mạnh mặc định của SQL Server
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'lg_pharm_admin')
    CREATE LOGIN lg_pharm_admin WITH PASSWORD = N'Pharm@Admin2026!', CHECK_POLICY = ON, CHECK_EXPIRATION = OFF;

IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'lg_pharm_duocsi')
    CREATE LOGIN lg_pharm_duocsi WITH PASSWORD = N'Pharm@Ds2026!', CHECK_POLICY = ON, CHECK_EXPIRATION = OFF;

IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'lg_pharm_kho')
    CREATE LOGIN lg_pharm_kho WITH PASSWORD = N'Pharm@Kho2026!', CHECK_POLICY = ON, CHECK_EXPIRATION = OFF;
GO

-- ============================================================================
-- PHẦN 2: TẠO DATABASE USER & DATABASE ROLE (trên PharmacyManagementDB)
-- ============================================================================
USE PharmacyManagementDB;
GO

-- Tạo Database User ánh xạ từ Login
IF DATABASE_PRINCIPAL_ID('usr_pharm_admin') IS NULL
    CREATE USER usr_pharm_admin FOR LOGIN lg_pharm_admin;

IF DATABASE_PRINCIPAL_ID('usr_pharm_duocsi') IS NULL
    CREATE USER usr_pharm_duocsi FOR LOGIN lg_pharm_duocsi;

IF DATABASE_PRINCIPAL_ID('usr_pharm_kho') IS NULL
    CREATE USER usr_pharm_kho FOR LOGIN lg_pharm_kho;
GO

-- Tạo 3 Database Role
IF DATABASE_PRINCIPAL_ID('rl_Admin') IS NULL          CREATE ROLE rl_Admin;
IF DATABASE_PRINCIPAL_ID('rl_Pharmacist') IS NULL     CREATE ROLE rl_Pharmacist;
IF DATABASE_PRINCIPAL_ID('rl_WarehouseStaff') IS NULL CREATE ROLE rl_WarehouseStaff;
GO

-- Gán User vào Role (cú pháp chuẩn SQL Server 2012+)
IF IS_ROLEMEMBER('rl_Admin', 'usr_pharm_admin') = 0
    ALTER ROLE rl_Admin ADD MEMBER usr_pharm_admin;

IF IS_ROLEMEMBER('rl_Pharmacist', 'usr_pharm_duocsi') = 0
    ALTER ROLE rl_Pharmacist ADD MEMBER usr_pharm_duocsi;

IF IS_ROLEMEMBER('rl_WarehouseStaff', 'usr_pharm_kho') = 0
    ALTER ROLE rl_WarehouseStaff ADD MEMBER usr_pharm_kho;
GO

-- ============================================================================
-- PHẦN 3: PHÂN QUYỀN BẰNG GRANT, DENY, REVOKE
-- ============================================================================

-- 3.1. Vai trò Admin: Toàn quyền thao tác trên schema dbo (trừ sửa xóa AuditLogs)
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE ON SCHEMA::dbo TO rl_Admin;
DENY UPDATE, DELETE ON dbo.AuditLogs TO rl_Admin; -- Bảo vệ tính toàn vẹn nhật ký
GO

-- 3.2. Vai trò Pharmacist (Dược sĩ)
-- Quyền đọc danh mục & lô thuốc
GRANT SELECT ON dbo.Drugs TO rl_Pharmacist;
GRANT SELECT ON dbo.DrugCategories TO rl_Pharmacist;
GRANT SELECT ON dbo.Manufacturers TO rl_Pharmacist;
GRANT SELECT ON dbo.Units TO rl_Pharmacist;
GRANT SELECT ON dbo.DrugUnits TO rl_Pharmacist;
GRANT SELECT ON dbo.DrugBatches TO rl_Pharmacist;

-- Quyền quản lý khách hàng, bán hàng và xử lý khách trả hàng
GRANT SELECT, INSERT, UPDATE ON dbo.Customers TO rl_Pharmacist;
GRANT SELECT, INSERT, UPDATE ON dbo.SalesInvoices TO rl_Pharmacist;
GRANT SELECT, INSERT ON dbo.SalesInvoiceDetails TO rl_Pharmacist;
GRANT SELECT, INSERT ON dbo.CustomerReturns TO rl_Pharmacist;
GRANT SELECT, INSERT ON dbo.CustomerReturnDetails TO rl_Pharmacist;

-- Quyền xem Views & chạy thủ tục/hàm phục vụ bán hàng
IF OBJECT_ID('dbo.vw_AvailableStockByDrug', 'V') IS NOT NULL
    GRANT SELECT ON dbo.vw_AvailableStockByDrug TO rl_Pharmacist;
IF OBJECT_ID('dbo.vw_ExpiringBatches30Days', 'V') IS NOT NULL
    GRANT SELECT ON dbo.vw_ExpiringBatches30Days TO rl_Pharmacist;
IF OBJECT_ID('dbo.sp_SearchDrugs', 'P') IS NOT NULL
    GRANT EXECUTE ON dbo.sp_SearchDrugs TO rl_Pharmacist;
IF OBJECT_ID('dbo.sp_SellDrug_FEFO', 'P') IS NOT NULL
    GRANT EXECUTE ON dbo.sp_SellDrug_FEFO TO rl_Pharmacist;
IF OBJECT_ID('dbo.fn_GetAvailableStock', 'FN') IS NOT NULL
    GRANT EXECUTE ON dbo.fn_GetAvailableStock TO rl_Pharmacist;
IF OBJECT_ID('dbo.fn_GetFEFO_Batches', 'IF') IS NOT NULL
    GRANT SELECT ON dbo.fn_GetFEFO_Batches TO rl_Pharmacist;

-- Minh họa REVOKE: giả sử trước đó từng cấp quyền UPDATE bảng Drugs rồi thu hồi
GRANT UPDATE ON dbo.Drugs TO rl_Pharmacist;
REVOKE UPDATE ON dbo.Drugs FROM rl_Pharmacist;

-- DENY tuyệt đối các thao tác nhạy cảm
DENY DELETE ON dbo.Drugs TO rl_Pharmacist;
DENY DELETE ON dbo.SalesInvoices TO rl_Pharmacist;
DENY INSERT, UPDATE, DELETE ON dbo.ImportReceipts TO rl_Pharmacist;
DENY INSERT, UPDATE, DELETE ON dbo.DisposalReceipts TO rl_Pharmacist;
DENY SELECT ON dbo.Accounts TO rl_Pharmacist;
GO

-- 3.3. Vai trò WarehouseStaff (Nhân viên kho)
-- Quyền xem danh mục thuốc
GRANT SELECT ON dbo.Drugs TO rl_WarehouseStaff;
GRANT SELECT ON dbo.DrugCategories TO rl_WarehouseStaff;
GRANT SELECT ON dbo.Manufacturers TO rl_WarehouseStaff;
GRANT SELECT ON dbo.Units TO rl_WarehouseStaff;
GRANT SELECT ON dbo.DrugUnits TO rl_WarehouseStaff;

-- Quyền quản lý NCC, tồn kho lô, nhập hàng, kiểm kê, đề xuất xuất hủy & trả NCC
GRANT SELECT, INSERT, UPDATE ON dbo.Suppliers TO rl_WarehouseStaff;
GRANT SELECT, INSERT, UPDATE ON dbo.DrugBatches TO rl_WarehouseStaff;
GRANT SELECT, INSERT, UPDATE ON dbo.ImportReceipts TO rl_WarehouseStaff;
GRANT SELECT, INSERT, UPDATE ON dbo.ImportReceiptDetails TO rl_WarehouseStaff;
GRANT SELECT, INSERT ON dbo.InventoryChecks TO rl_WarehouseStaff;
GRANT SELECT, INSERT ON dbo.InventoryCheckDetails TO rl_WarehouseStaff;
GRANT SELECT, INSERT ON dbo.DisposalReceipts TO rl_WarehouseStaff;
GRANT SELECT, INSERT ON dbo.DisposalReceiptDetails TO rl_WarehouseStaff;
GRANT SELECT, INSERT ON dbo.SupplierReturns TO rl_WarehouseStaff;
GRANT SELECT, INSERT ON dbo.SupplierReturnDetails TO rl_WarehouseStaff;

-- Quyền xem Views & chạy thủ tục xác nhận nhập kho
IF OBJECT_ID('dbo.vw_AvailableStockByDrug', 'V') IS NOT NULL
    GRANT SELECT ON dbo.vw_AvailableStockByDrug TO rl_WarehouseStaff;
IF OBJECT_ID('dbo.vw_ExpiringBatches30Days', 'V') IS NOT NULL
    GRANT SELECT ON dbo.vw_ExpiringBatches30Days TO rl_WarehouseStaff;
IF OBJECT_ID('dbo.vw_ExpiredBatches', 'V') IS NOT NULL
    GRANT SELECT ON dbo.vw_ExpiredBatches TO rl_WarehouseStaff;
IF OBJECT_ID('dbo.vw_SupplierDebt', 'V') IS NOT NULL
    GRANT SELECT ON dbo.vw_SupplierDebt TO rl_WarehouseStaff;
IF OBJECT_ID('dbo.sp_ConfirmImportReceipt', 'P') IS NOT NULL
    GRANT EXECUTE ON dbo.sp_ConfirmImportReceipt TO rl_WarehouseStaff;

-- DENY quyền liên quan đến hóa đơn bán, tài khoản và xóa dữ liệu
DENY INSERT, UPDATE, DELETE ON dbo.SalesInvoices TO rl_WarehouseStaff;
DENY DELETE ON dbo.DrugBatches TO rl_WarehouseStaff;
DENY DELETE ON dbo.ImportReceipts TO rl_WarehouseStaff;
DENY SELECT ON dbo.Accounts TO rl_WarehouseStaff;
GO

-- ============================================================================
-- PHẦN 4: KIỂM TRA QUYỀN CỦA TỪNG TÀI KHOẢN (CHẠY TỪ TÀI KHOẢN ADMIN/SA)
-- ============================================================================

-- 4.1. Liệt kê toàn bộ quyền đã cấp/từ chối cho 3 Role
SELECT
    rp.name AS RoleName,
    dp.state_desc AS PermissionState,
    dp.permission_name AS PermissionName,
    OBJECT_SCHEMA_NAME(dp.major_id) AS SchemaName,
    ISNULL(OBJECT_NAME(dp.major_id), N'[SCHEMA]') AS ObjectName
FROM sys.database_permissions dp
INNER JOIN sys.database_principals rp ON dp.grantee_principal_id = rp.principal_id
WHERE rp.name IN ('rl_Admin', 'rl_Pharmacist', 'rl_WarehouseStaff')
ORDER BY rp.name, dp.state_desc, ObjectName;
GO

-- 4.2. Kiểm thử thực tế dưới quyền Pharmacist (Dược sĩ)
EXECUTE AS USER = 'usr_pharm_duocsi';
    -- Kỳ vọng: THÀNH CÔNG
    SELECT TOP 3 DrugCode, DrugName FROM dbo.Drugs;
    -- Kỳ vọng: THẤT BẠI (bị DENY SELECT trên Accounts)
    BEGIN TRY
        SELECT TOP 1 * FROM dbo.Accounts;
        PRINT N'[Pharmacist] FAIL: Đọc được Accounts!';
    END TRY
    BEGIN CATCH
        PRINT N'[Pharmacist] PASS (bị chặn SELECT Accounts): ' + ERROR_MESSAGE();
    END CATCH;
    -- Kỳ vọng: THẤT BẠI (bị DENY DELETE trên SalesInvoices)
    BEGIN TRY
        DELETE FROM dbo.SalesInvoices WHERE InvoiceID = 99999;
        PRINT N'[Pharmacist] FAIL: Có quyền DELETE SalesInvoices!';
    END TRY
    BEGIN CATCH
        PRINT N'[Pharmacist] PASS (bị chặn DELETE SalesInvoices): ' + ERROR_MESSAGE();
    END CATCH;
REVERT;
GO

-- 4.3. Kiểm thử thực tế dưới quyền WarehouseStaff (Nhân viên kho)
EXECUTE AS USER = 'usr_pharm_kho';
    -- Kỳ vọng: THÀNH CÔNG
    SELECT TOP 3 SupplierCode, SupplierName FROM dbo.Suppliers;
    -- Kỳ vọng: THẤT BẠI (bị DENY INSERT trên SalesInvoices)
    BEGIN TRY
        INSERT INTO dbo.SalesInvoices (InvoiceCode, EmployeeID, SubTotal, DiscountAmount, PaymentMethod)
        VALUES ('HD_DENY_TEST', 3, 0, 0, 'CASH');
        PRINT N'[WarehouseStaff] FAIL: Tạo được SalesInvoices!';
    END TRY
    BEGIN CATCH
        PRINT N'[WarehouseStaff] PASS (bị chặn INSERT SalesInvoices): ' + ERROR_MESSAGE();
    END CATCH;
REVERT;
GO

-- 4.4. Kiểm thử thực tế dưới quyền Admin
EXECUTE AS USER = 'usr_pharm_admin';
    -- Kỳ vọng: THÀNH CÔNG
    SELECT TOP 3 Username, IsActive FROM dbo.Accounts;
    -- Kỳ vọng: THẤT BẠI (bị DENY DELETE trên AuditLogs)
    BEGIN TRY
        DELETE FROM dbo.AuditLogs WHERE LogID = 99999;
        PRINT N'[Admin] FAIL: Xóa được AuditLogs!';
    END TRY
    BEGIN CATCH
        PRINT N'[Admin] PASS (bị chặn DELETE AuditLogs): ' + ERROR_MESSAGE();
    END CATCH;
REVERT;
GO

PRINT N'Thiết lập & kiểm thử phân quyền cho 3 vai trò hoàn tất!';
GO
