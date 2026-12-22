/* ============================================================================
   HỆ THỐNG QUẢN LÝ NHÀ THUỐC - SCRIPT TẠO CƠ SỞ DỮ LIỆU (SQL SERVER / T-SQL)
   Phiên bản: SQL Server 2016+
   Lưu ý: Chạy trực tiếp trên SSMS. Toàn bộ khóa ngoại dùng NO ACTION để tránh
          xóa cứng dữ liệu đã phát sinh giao dịch và tránh lỗi multiple cascade paths.
   ============================================================================ */

-- ============================================================================
-- PHẦN 0: TẠO DATABASE
-- ============================================================================
USE master;
GO

IF DB_ID(N'PharmacyManagementDB') IS NULL
BEGIN
    CREATE DATABASE PharmacyManagementDB;
END
GO

USE PharmacyManagementDB;
GO

-- ============================================================================
-- PHẦN 1: HỆ THỐNG, NHÂN SỰ & PHÂN QUYỀN (4 BẢNG)
-- ============================================================================

-- 1. Vai trò / Nhóm quyền
CREATE TABLE dbo.Roles (
    RoleID          INT IDENTITY(1,1) NOT NULL,
    RoleName        NVARCHAR(50)      NOT NULL,
    Description     NVARCHAR(255)     NULL,
    CONSTRAINT PK_Roles PRIMARY KEY (RoleID),
    CONSTRAINT UQ_Roles_RoleName UNIQUE (RoleName)
);
GO

-- 2. Nhân viên
CREATE TABLE dbo.Employees (
    EmployeeID      INT IDENTITY(1,1) NOT NULL,
    EmployeeCode    VARCHAR(20)       NOT NULL,
    FullName        NVARCHAR(100)     NOT NULL,
    Gender          NVARCHAR(10)      NULL,
    DateOfBirth     DATE              NULL,
    Phone           VARCHAR(15)       NOT NULL,
    Email           VARCHAR(100)      NULL,
    Address         NVARCHAR(255)     NULL,
    Position        NVARCHAR(50)      NOT NULL,
    HireDate        DATE              NOT NULL CONSTRAINT DF_Employees_HireDate DEFAULT (CAST(SYSDATETIME() AS DATE)),
    IsActive        BIT               NOT NULL CONSTRAINT DF_Employees_IsActive DEFAULT (1),
    CONSTRAINT PK_Employees PRIMARY KEY (EmployeeID),
    CONSTRAINT UQ_Employees_EmployeeCode UNIQUE (EmployeeCode),
    CONSTRAINT UQ_Employees_Phone UNIQUE (Phone),
    CONSTRAINT CK_Employees_Gender CHECK (Gender IS NULL OR Gender IN (N'Nam', N'Nữ', N'Khác')),
    CONSTRAINT CK_Employees_DOB CHECK (DateOfBirth IS NULL OR DateOfBirth < HireDate)
);
GO

-- Filtered Unique Index cho Email (cho phép nhiều nhân viên chưa có Email = NULL)
CREATE UNIQUE NONCLUSTERED INDEX UQ_Employees_Email
    ON dbo.Employees(Email)
    WHERE Email IS NOT NULL;
GO

-- 3. Tài khoản đăng nhập
CREATE TABLE dbo.Accounts (
    AccountID       INT IDENTITY(1,1) NOT NULL,
    Username        VARCHAR(50)       NOT NULL,
    PasswordHash    NVARCHAR(255)     NOT NULL,
    EmployeeID      INT               NOT NULL,
    RoleID          INT               NOT NULL,
    IsActive        BIT               NOT NULL CONSTRAINT DF_Accounts_IsActive DEFAULT (1),
    LastLoginAt     DATETIME2(0)      NULL,
    CreatedAt       DATETIME2(0)      NOT NULL CONSTRAINT DF_Accounts_CreatedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_Accounts PRIMARY KEY (AccountID),
    CONSTRAINT UQ_Accounts_Username UNIQUE (Username),
    CONSTRAINT UQ_Accounts_EmployeeID UNIQUE (EmployeeID), -- Quan hệ 1-1 với Employees
    CONSTRAINT FK_Accounts_Employees FOREIGN KEY (EmployeeID) REFERENCES dbo.Employees(EmployeeID),
    CONSTRAINT FK_Accounts_Roles FOREIGN KEY (RoleID) REFERENCES dbo.Roles(RoleID)
);
GO

-- 4. Nhật ký thao tác quan trọng
CREATE TABLE dbo.AuditLogs (
    LogID           BIGINT IDENTITY(1,1) NOT NULL,
    AccountID       INT                  NOT NULL,
    ActionType      VARCHAR(30)          NOT NULL,
    TableName       VARCHAR(50)          NOT NULL,
    RecordID        VARCHAR(50)          NOT NULL,
    Description     NVARCHAR(500)        NOT NULL,
    CreatedAt       DATETIME2(0)         NOT NULL CONSTRAINT DF_AuditLogs_CreatedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_AuditLogs PRIMARY KEY (LogID),
    CONSTRAINT FK_AuditLogs_Accounts FOREIGN KEY (AccountID) REFERENCES dbo.Accounts(AccountID),
    CONSTRAINT CK_AuditLogs_ActionType CHECK (ActionType IN ('INSERT', 'UPDATE', 'DELETE', 'APPROVE', 'CANCEL', 'LOGIN'))
);
GO

-- ============================================================================
-- PHẦN 2: ĐỐI TÁC (2 BẢNG)
-- ============================================================================

-- 5. Khách hàng
CREATE TABLE dbo.Customers (
    CustomerID      INT IDENTITY(1,1) NOT NULL,
    CustomerCode    VARCHAR(20)       NOT NULL,
    FullName        NVARCHAR(100)     NOT NULL,
    Phone           VARCHAR(15)       NULL,
    Gender          NVARCHAR(10)      NULL,
    DateOfBirth     DATE              NULL,
    Address         NVARCHAR(255)     NULL,
    AllergyNote     NVARCHAR(255)     NULL,
    LoyaltyPoints   INT               NOT NULL CONSTRAINT DF_Customers_LoyaltyPoints DEFAULT (0),
    IsActive        BIT               NOT NULL CONSTRAINT DF_Customers_IsActive DEFAULT (1),
    CONSTRAINT PK_Customers PRIMARY KEY (CustomerID),
    CONSTRAINT UQ_Customers_CustomerCode UNIQUE (CustomerCode),
    CONSTRAINT CK_Customers_Gender CHECK (Gender IS NULL OR Gender IN (N'Nam', N'Nữ', N'Khác')),
    CONSTRAINT CK_Customers_LoyaltyPoints CHECK (LoyaltyPoints >= 0)
);
GO

CREATE UNIQUE NONCLUSTERED INDEX UQ_Customers_Phone
    ON dbo.Customers(Phone)
    WHERE Phone IS NOT NULL;
GO

-- 6. Nhà cung cấp
CREATE TABLE dbo.Suppliers (
    SupplierID      INT IDENTITY(1,1) NOT NULL,
    SupplierCode    VARCHAR(20)       NOT NULL,
    SupplierName    NVARCHAR(150)     NOT NULL,
    TaxCode         VARCHAR(20)       NULL,
    Phone           VARCHAR(15)       NOT NULL,
    Email           VARCHAR(100)      NULL,
    Address         NVARCHAR(255)     NULL,
    ContactPerson   NVARCHAR(100)     NULL,
    IsActive        BIT               NOT NULL CONSTRAINT DF_Suppliers_IsActive DEFAULT (1),
    CONSTRAINT PK_Suppliers PRIMARY KEY (SupplierID),
    CONSTRAINT UQ_Suppliers_SupplierCode UNIQUE (SupplierCode)
);
GO

CREATE UNIQUE NONCLUSTERED INDEX UQ_Suppliers_TaxCode
    ON dbo.Suppliers(TaxCode)
    WHERE TaxCode IS NOT NULL;
GO

-- ============================================================================
-- PHẦN 3: DANH MỤC THUỐC, QUY ĐỔI ĐƠN VỊ & GIÁ (5 BẢNG)
-- ============================================================================

-- 7. Nhóm thuốc
CREATE TABLE dbo.DrugCategories (
    CategoryID      INT IDENTITY(1,1) NOT NULL,
    CategoryName    NVARCHAR(100)     NOT NULL,
    Description     NVARCHAR(255)     NULL,
    CONSTRAINT PK_DrugCategories PRIMARY KEY (CategoryID),
    CONSTRAINT UQ_DrugCategories_CategoryName UNIQUE (CategoryName)
);
GO

-- 8. Nhà sản xuất (tách riêng đạt 3NF)
CREATE TABLE dbo.Manufacturers (
    ManufacturerID      INT IDENTITY(1,1) NOT NULL,
    ManufacturerName    NVARCHAR(150)     NOT NULL,
    Country             NVARCHAR(100)     NOT NULL,
    CONSTRAINT PK_Manufacturers PRIMARY KEY (ManufacturerID),
    CONSTRAINT UQ_Manufacturers_Name UNIQUE (ManufacturerName)
);
GO

-- 9. Đơn vị tính
CREATE TABLE dbo.Units (
    UnitID          INT IDENTITY(1,1) NOT NULL,
    UnitName        NVARCHAR(50)      NOT NULL,
    CONSTRAINT PK_Units PRIMARY KEY (UnitID),
    CONSTRAINT UQ_Units_UnitName UNIQUE (UnitName)
);
GO

-- 10. Thông tin thuốc
CREATE TABLE dbo.Drugs (
    DrugID              INT IDENTITY(1,1) NOT NULL,
    DrugCode            VARCHAR(20)       NOT NULL,
    Barcode             VARCHAR(50)       NULL,
    DrugName            NVARCHAR(150)     NOT NULL,
    ActiveIngredient    NVARCHAR(150)     NOT NULL,
    Strength            NVARCHAR(50)      NULL,
    DosageForm          NVARCHAR(50)      NULL,
    PackagingSpec       NVARCHAR(100)     NULL,
    CategoryID          INT               NOT NULL,
    ManufacturerID      INT               NOT NULL,
    BaseUnitID          INT               NOT NULL,
    IsPrescription      BIT               NOT NULL CONSTRAINT DF_Drugs_IsPrescription DEFAULT (0),
    MinStockQty         INT               NOT NULL CONSTRAINT DF_Drugs_MinStockQty DEFAULT (10),
    IsActive            BIT               NOT NULL CONSTRAINT DF_Drugs_IsActive DEFAULT (1),
    CONSTRAINT PK_Drugs PRIMARY KEY (DrugID),
    CONSTRAINT UQ_Drugs_DrugCode UNIQUE (DrugCode),
    CONSTRAINT FK_Drugs_DrugCategories FOREIGN KEY (CategoryID) REFERENCES dbo.DrugCategories(CategoryID),
    CONSTRAINT FK_Drugs_Manufacturers FOREIGN KEY (ManufacturerID) REFERENCES dbo.Manufacturers(ManufacturerID),
    CONSTRAINT FK_Drugs_BaseUnit FOREIGN KEY (BaseUnitID) REFERENCES dbo.Units(UnitID),
    CONSTRAINT CK_Drugs_MinStockQty CHECK (MinStockQty >= 0)
);
GO

CREATE UNIQUE NONCLUSTERED INDEX UQ_Drugs_Barcode
    ON dbo.Drugs(Barcode)
    WHERE Barcode IS NOT NULL;
GO

-- 11. Quy đổi đơn vị tính & Giá bán hiện hành
CREATE TABLE dbo.DrugUnits (
    DrugUnitID      INT IDENTITY(1,1) NOT NULL,
    DrugID          INT               NOT NULL,
    UnitID          INT               NOT NULL,
    ConversionRate  INT               NOT NULL,
    SellingPrice    DECIMAL(18,2)     NOT NULL,
    IsDefaultSale   BIT               NOT NULL CONSTRAINT DF_DrugUnits_IsDefaultSale DEFAULT (0),
    CONSTRAINT PK_DrugUnits PRIMARY KEY (DrugUnitID),
    CONSTRAINT UQ_DrugUnits_Drug_Unit UNIQUE (DrugID, UnitID),
    CONSTRAINT FK_DrugUnits_Drugs FOREIGN KEY (DrugID) REFERENCES dbo.Drugs(DrugID),
    CONSTRAINT FK_DrugUnits_Units FOREIGN KEY (UnitID) REFERENCES dbo.Units(UnitID),
    CONSTRAINT CK_DrugUnits_ConversionRate CHECK (ConversionRate >= 1),
    CONSTRAINT CK_DrugUnits_SellingPrice CHECK (SellingPrice > 0)
);
GO

-- ============================================================================
-- PHẦN 4: QUẢN LÝ KHO THEO LÔ (1 BẢNG TRUNG TÂM)
-- ============================================================================

-- 12. Lô thuốc & Tồn kho thực tế (theo ĐVT cơ bản)
CREATE TABLE dbo.DrugBatches (
    BatchID         INT IDENTITY(1,1) NOT NULL,
    DrugID          INT               NOT NULL,
    BatchNumber     VARCHAR(50)       NOT NULL,
    ManufactureDate DATE              NOT NULL,
    ExpiryDate      DATE              NOT NULL,
    ImportUnitCost  DECIMAL(18,2)     NOT NULL,
    QuantityOnHand  INT               NOT NULL CONSTRAINT DF_DrugBatches_Qty DEFAULT (0),
    Status          VARCHAR(20)       NOT NULL CONSTRAINT DF_DrugBatches_Status DEFAULT ('ACTIVE'),
    CONSTRAINT PK_DrugBatches PRIMARY KEY (BatchID),
    CONSTRAINT UQ_DrugBatches_Drug_Batch_Exp UNIQUE (DrugID, BatchNumber, ExpiryDate),
    CONSTRAINT FK_DrugBatches_Drugs FOREIGN KEY (DrugID) REFERENCES dbo.Drugs(DrugID),
    CONSTRAINT CK_DrugBatches_Dates CHECK (ExpiryDate > ManufactureDate),
    CONSTRAINT CK_DrugBatches_ImportUnitCost CHECK (ImportUnitCost > 0),
    CONSTRAINT CK_DrugBatches_Qty CHECK (QuantityOnHand >= 0),
    CONSTRAINT CK_DrugBatches_Status CHECK (Status IN ('ACTIVE', 'LOCKED', 'EXPIRED', 'DISPOSED'))
);
GO

-- ============================================================================
-- PHẦN 5: NHẬP HÀNG & CÔNG NỢ NHÀ CUNG CẤP (3 BẢNG)
-- ============================================================================

-- 13. Phiếu nhập kho
CREATE TABLE dbo.ImportReceipts (
    ImportReceiptID     INT IDENTITY(1,1) NOT NULL,
    ReceiptCode         VARCHAR(20)       NOT NULL,
    SupplierInvoiceNo   VARCHAR(50)       NULL,
    SupplierID          INT               NOT NULL,
    EmployeeID          INT               NOT NULL,
    ImportDate          DATETIME2(0)      NOT NULL CONSTRAINT DF_ImportReceipts_ImportDate DEFAULT (SYSDATETIME()),
    TotalAmount         DECIMAL(18,2)     NOT NULL CONSTRAINT DF_ImportReceipts_TotalAmount DEFAULT (0),
    PaidAmount          DECIMAL(18,2)     NOT NULL CONSTRAINT DF_ImportReceipts_PaidAmount DEFAULT (0),
    Status              VARCHAR(20)       NOT NULL CONSTRAINT DF_ImportReceipts_Status DEFAULT ('DRAFT'),
    Note                NVARCHAR(255)     NULL,
    CONSTRAINT PK_ImportReceipts PRIMARY KEY (ImportReceiptID),
    CONSTRAINT UQ_ImportReceipts_ReceiptCode UNIQUE (ReceiptCode),
    CONSTRAINT FK_ImportReceipts_Suppliers FOREIGN KEY (SupplierID) REFERENCES dbo.Suppliers(SupplierID),
    CONSTRAINT FK_ImportReceipts_Employees FOREIGN KEY (EmployeeID) REFERENCES dbo.Employees(EmployeeID),
    CONSTRAINT CK_ImportReceipts_TotalAmount CHECK (TotalAmount >= 0),
    CONSTRAINT CK_ImportReceipts_PaidAmount CHECK (PaidAmount >= 0 AND PaidAmount <= TotalAmount),
    CONSTRAINT CK_ImportReceipts_Status CHECK (Status IN ('DRAFT', 'CONFIRMED', 'CANCELLED'))
);
GO

-- 14. Chi tiết phiếu nhập
CREATE TABLE dbo.ImportReceiptDetails (
    ImportDetailID      INT IDENTITY(1,1) NOT NULL,
    ImportReceiptID     INT               NOT NULL,
    DrugID              INT               NOT NULL,
    UnitID              INT               NOT NULL,
    ConversionRate      INT               NOT NULL,
    BatchNumber         VARCHAR(50)       NOT NULL,
    ManufactureDate     DATE              NOT NULL,
    ExpiryDate          DATE              NOT NULL,
    BatchID             INT               NULL, -- Gắn sau khi xác nhận phiếu nhập
    Quantity            INT               NOT NULL,
    UnitCost            DECIMAL(18,2)     NOT NULL,
    LineTotal           AS (CONVERT(DECIMAL(18,2), Quantity * UnitCost)) PERSISTED,
    CONSTRAINT PK_ImportReceiptDetails PRIMARY KEY (ImportDetailID),
    CONSTRAINT FK_ImportDetails_Receipts FOREIGN KEY (ImportReceiptID) REFERENCES dbo.ImportReceipts(ImportReceiptID),
    CONSTRAINT FK_ImportDetails_Drugs FOREIGN KEY (DrugID) REFERENCES dbo.Drugs(DrugID),
    CONSTRAINT FK_ImportDetails_Units FOREIGN KEY (UnitID) REFERENCES dbo.Units(UnitID),
    CONSTRAINT FK_ImportDetails_Batches FOREIGN KEY (BatchID) REFERENCES dbo.DrugBatches(BatchID),
    CONSTRAINT CK_ImportDetails_ConversionRate CHECK (ConversionRate >= 1),
    CONSTRAINT CK_ImportDetails_Dates CHECK (ExpiryDate > ManufactureDate),
    CONSTRAINT CK_ImportDetails_Quantity CHECK (Quantity > 0),
    CONSTRAINT CK_ImportDetails_UnitCost CHECK (UnitCost > 0)
);
GO

-- 15. Phiếu chi / Thanh toán công nợ NCC
CREATE TABLE dbo.SupplierPayments (
    PaymentID           INT IDENTITY(1,1) NOT NULL,
    PaymentCode         VARCHAR(20)       NOT NULL,
    ImportReceiptID     INT               NOT NULL,
    EmployeeID          INT               NOT NULL,
    PaymentDate         DATETIME2(0)      NOT NULL CONSTRAINT DF_SupplierPayments_Date DEFAULT (SYSDATETIME()),
    Amount              DECIMAL(18,2)     NOT NULL,
    PaymentMethod       VARCHAR(20)       NOT NULL,
    Note                NVARCHAR(255)     NULL,
    CONSTRAINT PK_SupplierPayments PRIMARY KEY (PaymentID),
    CONSTRAINT UQ_SupplierPayments_PaymentCode UNIQUE (PaymentCode),
    CONSTRAINT FK_SupplierPayments_ImportReceipts FOREIGN KEY (ImportReceiptID) REFERENCES dbo.ImportReceipts(ImportReceiptID),
    CONSTRAINT FK_SupplierPayments_Employees FOREIGN KEY (EmployeeID) REFERENCES dbo.Employees(EmployeeID),
    CONSTRAINT CK_SupplierPayments_Amount CHECK (Amount > 0),
    CONSTRAINT CK_SupplierPayments_Method CHECK (PaymentMethod IN ('CASH', 'BANK_TRANSFER', 'CARD'))
);
GO

-- ============================================================================
-- PHẦN 6: BÁN HÀNG TẠI QUẦY (2 BẢNG)
-- ============================================================================

-- 16. Hóa đơn bán hàng
CREATE TABLE dbo.SalesInvoices (
    InvoiceID           INT IDENTITY(1,1) NOT NULL,
    InvoiceCode         VARCHAR(20)       NOT NULL,
    InvoiceDate         DATETIME2(0)      NOT NULL CONSTRAINT DF_SalesInvoices_InvoiceDate DEFAULT (SYSDATETIME()),
    CustomerID          INT               NULL, -- NULL đối với khách vãng lai
    EmployeeID          INT               NOT NULL,
    DoctorName          NVARCHAR(100)     NULL, -- Ghi nhận khi có thuốc kê đơn (Rx)
    HospitalName        NVARCHAR(150)     NULL,
    PrescriptionRef     VARCHAR(50)       NULL,
    SubTotal            DECIMAL(18,2)     NOT NULL CONSTRAINT DF_SalesInvoices_SubTotal DEFAULT (0),
    DiscountAmount      DECIMAL(18,2)     NOT NULL CONSTRAINT DF_SalesInvoices_Discount DEFAULT (0),
    FinalAmount         AS (CONVERT(DECIMAL(18,2), SubTotal - DiscountAmount)) PERSISTED,
    PaymentMethod       VARCHAR(20)       NOT NULL,
    Status              VARCHAR(20)       NOT NULL CONSTRAINT DF_SalesInvoices_Status DEFAULT ('COMPLETED'),
    CONSTRAINT PK_SalesInvoices PRIMARY KEY (InvoiceID),
    CONSTRAINT UQ_SalesInvoices_InvoiceCode UNIQUE (InvoiceCode),
    CONSTRAINT FK_SalesInvoices_Customers FOREIGN KEY (CustomerID) REFERENCES dbo.Customers(CustomerID),
    CONSTRAINT FK_SalesInvoices_Employees FOREIGN KEY (EmployeeID) REFERENCES dbo.Employees(EmployeeID),
    CONSTRAINT CK_SalesInvoices_SubTotal CHECK (SubTotal >= 0),
    CONSTRAINT CK_SalesInvoices_Discount CHECK (DiscountAmount >= 0 AND DiscountAmount <= SubTotal),
    CONSTRAINT CK_SalesInvoices_Method CHECK (PaymentMethod IN ('CASH', 'BANK_TRANSFER', 'CARD')),
    CONSTRAINT CK_SalesInvoices_Status CHECK (Status IN ('COMPLETED', 'CANCELLED'))
);
GO

-- 17. Chi tiết hóa đơn bán (Chỉ lưu BatchID để đảm bảo 3NF; snapshot giá bán & giá vốn)
CREATE TABLE dbo.SalesInvoiceDetails (
    InvoiceDetailID     INT IDENTITY(1,1) NOT NULL,
    InvoiceID           INT               NOT NULL,
    BatchID             INT               NOT NULL,
    UnitID              INT               NOT NULL,
    ConversionRate      INT               NOT NULL,
    Quantity            INT               NOT NULL,
    UnitPrice           DECIMAL(18,2)     NOT NULL,
    UnitCostSnapshot    DECIMAL(18,2)     NOT NULL,
    LineTotal           AS (CONVERT(DECIMAL(18,2), Quantity * UnitPrice)) PERSISTED,
    CONSTRAINT PK_SalesInvoiceDetails PRIMARY KEY (InvoiceDetailID),
    CONSTRAINT FK_SalesDetails_Invoices FOREIGN KEY (InvoiceID) REFERENCES dbo.SalesInvoices(InvoiceID),
    CONSTRAINT FK_SalesDetails_Batches FOREIGN KEY (BatchID) REFERENCES dbo.DrugBatches(BatchID),
    CONSTRAINT FK_SalesDetails_Units FOREIGN KEY (UnitID) REFERENCES dbo.Units(UnitID),
    CONSTRAINT CK_SalesDetails_ConversionRate CHECK (ConversionRate >= 1),
    CONSTRAINT CK_SalesDetails_Quantity CHECK (Quantity > 0),
    CONSTRAINT CK_SalesDetails_UnitPrice CHECK (UnitPrice > 0),
    CONSTRAINT CK_SalesDetails_UnitCostSnapshot CHECK (UnitCostSnapshot > 0)
);
GO

-- ============================================================================
-- PHẦN 7: ĐỔI / TRẢ HÀNG 2 CHIỀU (4 BẢNG)
-- ============================================================================

-- 18. Phiếu khách trả hàng
CREATE TABLE dbo.CustomerReturns (
    CustomerReturnID    INT IDENTITY(1,1) NOT NULL,
    ReturnCode          VARCHAR(20)       NOT NULL,
    InvoiceID           INT               NOT NULL,
    EmployeeID          INT               NOT NULL,
    ReturnDate          DATETIME2(0)      NOT NULL CONSTRAINT DF_CustomerReturns_Date DEFAULT (SYSDATETIME()),
    TotalRefund         DECIMAL(18,2)     NOT NULL CONSTRAINT DF_CustomerReturns_TotalRefund DEFAULT (0),
    Reason              NVARCHAR(255)     NOT NULL,
    CONSTRAINT PK_CustomerReturns PRIMARY KEY (CustomerReturnID),
    CONSTRAINT UQ_CustomerReturns_ReturnCode UNIQUE (ReturnCode),
    CONSTRAINT FK_CustomerReturns_Invoices FOREIGN KEY (InvoiceID) REFERENCES dbo.SalesInvoices(InvoiceID),
    CONSTRAINT FK_CustomerReturns_Employees FOREIGN KEY (EmployeeID) REFERENCES dbo.Employees(EmployeeID),
    CONSTRAINT CK_CustomerReturns_TotalRefund CHECK (TotalRefund >= 0)
);
GO

-- 19. Chi tiết khách trả hàng (Chỉ tham chiếu InvoiceDetailID để đảm bảo 3NF)
CREATE TABLE dbo.CustomerReturnDetails (
    ReturnDetailID      INT IDENTITY(1,1) NOT NULL,
    CustomerReturnID    INT               NOT NULL,
    InvoiceDetailID     INT               NOT NULL,
    QuantityReturned    INT               NOT NULL,
    RefundUnitPrice     DECIMAL(18,2)     NOT NULL,
    LineRefund          AS (CONVERT(DECIMAL(18,2), QuantityReturned * RefundUnitPrice)) PERSISTED,
    CONSTRAINT PK_CustomerReturnDetails PRIMARY KEY (ReturnDetailID),
    CONSTRAINT FK_CustomerReturnDetails_Returns FOREIGN KEY (CustomerReturnID) REFERENCES dbo.CustomerReturns(CustomerReturnID),
    CONSTRAINT FK_CustomerReturnDetails_InvoiceDetails FOREIGN KEY (InvoiceDetailID) REFERENCES dbo.SalesInvoiceDetails(InvoiceDetailID),
    CONSTRAINT CK_CustomerReturnDetails_Qty CHECK (QuantityReturned > 0),
    CONSTRAINT CK_CustomerReturnDetails_Price CHECK (RefundUnitPrice >= 0)
);
GO

-- 20. Phiếu trả hàng nhà cung cấp
CREATE TABLE dbo.SupplierReturns (
    SupplierReturnID    INT IDENTITY(1,1) NOT NULL,
    ReturnCode          VARCHAR(20)       NOT NULL,
    SupplierID          INT               NOT NULL,
    ImportReceiptID     INT               NULL,
    CreatedByID         INT               NOT NULL,
    ApprovedByID        INT               NULL,
    ReturnDate          DATETIME2(0)      NOT NULL CONSTRAINT DF_SupplierReturns_Date DEFAULT (SYSDATETIME()),
    TotalValue          DECIMAL(18,2)     NOT NULL CONSTRAINT DF_SupplierReturns_TotalValue DEFAULT (0),
    Status              VARCHAR(20)       NOT NULL CONSTRAINT DF_SupplierReturns_Status DEFAULT ('DRAFT'),
    Reason              NVARCHAR(255)     NOT NULL,
    CONSTRAINT PK_SupplierReturns PRIMARY KEY (SupplierReturnID),
    CONSTRAINT UQ_SupplierReturns_ReturnCode UNIQUE (ReturnCode),
    CONSTRAINT FK_SupplierReturns_Suppliers FOREIGN KEY (SupplierID) REFERENCES dbo.Suppliers(SupplierID),
    CONSTRAINT FK_SupplierReturns_ImportReceipts FOREIGN KEY (ImportReceiptID) REFERENCES dbo.ImportReceipts(ImportReceiptID),
    CONSTRAINT FK_SupplierReturns_CreatedBy FOREIGN KEY (CreatedByID) REFERENCES dbo.Employees(EmployeeID),
    CONSTRAINT FK_SupplierReturns_ApprovedBy FOREIGN KEY (ApprovedByID) REFERENCES dbo.Employees(EmployeeID),
    CONSTRAINT CK_SupplierReturns_TotalValue CHECK (TotalValue >= 0),
    CONSTRAINT CK_SupplierReturns_Status CHECK (Status IN ('DRAFT', 'APPROVED', 'CANCELLED')),
    CONSTRAINT CK_SupplierReturns_Approve CHECK (Status <> 'APPROVED' OR ApprovedByID IS NOT NULL)
);
GO

-- 21. Chi tiết trả hàng nhà cung cấp
CREATE TABLE dbo.SupplierReturnDetails (
    SupplierReturnDetailID INT IDENTITY(1,1) NOT NULL,
    SupplierReturnID       INT               NOT NULL,
    BatchID                INT               NOT NULL,
    BaseQuantity           INT               NOT NULL,
    UnitPrice              DECIMAL(18,2)     NOT NULL,
    LineTotal              AS (CONVERT(DECIMAL(18,2), BaseQuantity * UnitPrice)) PERSISTED,
    CONSTRAINT PK_SupplierReturnDetails PRIMARY KEY (SupplierReturnDetailID),
    CONSTRAINT FK_SupplierReturnDetails_Returns FOREIGN KEY (SupplierReturnID) REFERENCES dbo.SupplierReturns(SupplierReturnID),
    CONSTRAINT FK_SupplierReturnDetails_Batches FOREIGN KEY (BatchID) REFERENCES dbo.DrugBatches(BatchID),
    CONSTRAINT CK_SupplierReturnDetails_Qty CHECK (BaseQuantity > 0),
    CONSTRAINT CK_SupplierReturnDetails_Price CHECK (UnitPrice > 0)
);
GO

-- ============================================================================
-- PHẦN 8: KIỂM KÊ & XUẤT HỦY KHO (4 BẢNG)
-- ============================================================================

-- 22. Phiếu kiểm kê kho
CREATE TABLE dbo.InventoryChecks (
    CheckID         INT IDENTITY(1,1) NOT NULL,
    CheckCode       VARCHAR(20)       NOT NULL,
    CheckDate       DATETIME2(0)      NOT NULL CONSTRAINT DF_InventoryChecks_Date DEFAULT (SYSDATETIME()),
    CreatedByID     INT               NOT NULL,
    ApprovedByID    INT               NULL,
    Status          VARCHAR(20)       NOT NULL CONSTRAINT DF_InventoryChecks_Status DEFAULT ('DRAFT'),
    Note            NVARCHAR(255)     NULL,
    CONSTRAINT PK_InventoryChecks PRIMARY KEY (CheckID),
    CONSTRAINT UQ_InventoryChecks_CheckCode UNIQUE (CheckCode),
    CONSTRAINT FK_InventoryChecks_CreatedBy FOREIGN KEY (CreatedByID) REFERENCES dbo.Employees(EmployeeID),
    CONSTRAINT FK_InventoryChecks_ApprovedBy FOREIGN KEY (ApprovedByID) REFERENCES dbo.Employees(EmployeeID),
    CONSTRAINT CK_InventoryChecks_Status CHECK (Status IN ('DRAFT', 'APPROVED', 'CANCELLED')),
    CONSTRAINT CK_InventoryChecks_Approve CHECK (Status <> 'APPROVED' OR ApprovedByID IS NOT NULL)
);
GO

-- 23. Chi tiết kiểm kê
CREATE TABLE dbo.InventoryCheckDetails (
    CheckDetailID   INT IDENTITY(1,1) NOT NULL,
    CheckID         INT               NOT NULL,
    BatchID         INT               NOT NULL,
    SystemQty       INT               NOT NULL,
    ActualQty       INT               NOT NULL,
    DiffQty         AS (ActualQty - SystemQty) PERSISTED, -- Dương: thừa, Âm: thiếu
    Reason          NVARCHAR(255)     NULL,
    CONSTRAINT PK_InventoryCheckDetails PRIMARY KEY (CheckDetailID),
    CONSTRAINT UQ_InventoryCheckDetails_Check_Batch UNIQUE (CheckID, BatchID),
    CONSTRAINT FK_InventoryCheckDetails_Checks FOREIGN KEY (CheckID) REFERENCES dbo.InventoryChecks(CheckID),
    CONSTRAINT FK_InventoryCheckDetails_Batches FOREIGN KEY (BatchID) REFERENCES dbo.DrugBatches(BatchID),
    CONSTRAINT CK_InventoryCheckDetails_SystemQty CHECK (SystemQty >= 0),
    CONSTRAINT CK_InventoryCheckDetails_ActualQty CHECK (ActualQty >= 0)
);
GO

-- 24. Phiếu xuất hủy thuốc
CREATE TABLE dbo.DisposalReceipts (
    DisposalID      INT IDENTITY(1,1) NOT NULL,
    DisposalCode    VARCHAR(20)       NOT NULL,
    DisposalDate    DATETIME2(0)      NOT NULL CONSTRAINT DF_DisposalReceipts_Date DEFAULT (SYSDATETIME()),
    CreatedByID     INT               NOT NULL,
    ApprovedByID    INT               NULL,
    TotalLossValue  DECIMAL(18,2)     NOT NULL CONSTRAINT DF_DisposalReceipts_TotalLoss DEFAULT (0),
    Status          VARCHAR(20)       NOT NULL CONSTRAINT DF_DisposalReceipts_Status DEFAULT ('DRAFT'),
    Note            NVARCHAR(255)     NULL,
    CONSTRAINT PK_DisposalReceipts PRIMARY KEY (DisposalID),
    CONSTRAINT UQ_DisposalReceipts_DisposalCode UNIQUE (DisposalCode),
    CONSTRAINT FK_DisposalReceipts_CreatedBy FOREIGN KEY (CreatedByID) REFERENCES dbo.Employees(EmployeeID),
    CONSTRAINT FK_DisposalReceipts_ApprovedBy FOREIGN KEY (ApprovedByID) REFERENCES dbo.Employees(EmployeeID),
    CONSTRAINT CK_DisposalReceipts_TotalLoss CHECK (TotalLossValue >= 0),
    CONSTRAINT CK_DisposalReceipts_Status CHECK (Status IN ('DRAFT', 'APPROVED', 'CANCELLED')),
    CONSTRAINT CK_DisposalReceipts_Approve CHECK (Status <> 'APPROVED' OR ApprovedByID IS NOT NULL)
);
GO

-- 25. Chi tiết xuất hủy
CREATE TABLE dbo.DisposalReceiptDetails (
    DisposalDetailID    INT IDENTITY(1,1) NOT NULL,
    DisposalID          INT               NOT NULL,
    BatchID             INT               NOT NULL,
    BaseQuantity        INT               NOT NULL,
    UnitCostSnapshot    DECIMAL(18,2)     NOT NULL,
    LossValue           AS (CONVERT(DECIMAL(18,2), BaseQuantity * UnitCostSnapshot)) PERSISTED,
    Reason              NVARCHAR(255)     NOT NULL,
    CONSTRAINT PK_DisposalReceiptDetails PRIMARY KEY (DisposalDetailID),
    CONSTRAINT UQ_DisposalReceiptDetails_Disposal_Batch UNIQUE (DisposalID, BatchID),
    CONSTRAINT FK_DisposalDetails_Receipts FOREIGN KEY (DisposalID) REFERENCES dbo.DisposalReceipts(DisposalID),
    CONSTRAINT FK_DisposalDetails_Batches FOREIGN KEY (BatchID) REFERENCES dbo.DrugBatches(BatchID),
    CONSTRAINT CK_DisposalDetails_Qty CHECK (BaseQuantity > 0),
    CONSTRAINT CK_DisposalDetails_Cost CHECK (UnitCostSnapshot > 0)
);
GO

-- ============================================================================
-- PHẦN 9: INDEX TỐI ƯU HIỆU NĂNG TRUY VẤN NGHIỆP VỤ
-- ============================================================================

-- Tối ưu tìm lô xuất theo nguyên tắc FEFO (Hạn dùng gần nhất, đang ACTIVE)
CREATE NONCLUSTERED INDEX IX_DrugBatches_FEFO
    ON dbo.DrugBatches (DrugID, Status, ExpiryDate)
    INCLUDE (QuantityOnHand, ImportUnitCost);
GO

-- Tối ưu báo cáo doanh thu theo ngày & trạng thái hóa đơn
CREATE NONCLUSTERED INDEX IX_SalesInvoices_Date_Status
    ON dbo.SalesInvoices (InvoiceDate, Status)
    INCLUDE (SubTotal, DiscountAmount, EmployeeID, CustomerID);
GO

-- Tối ưu báo cáo nhập hàng & công nợ theo ngày
CREATE NONCLUSTERED INDEX IX_ImportReceipts_Date_Status
    ON dbo.ImportReceipts (ImportDate, Status)
    INCLUDE (SupplierID, TotalAmount, PaidAmount);
GO

-- Tối ưu tra cứu thuốc theo tên & hoạt chất
CREATE NONCLUSTERED INDEX IX_Drugs_Search
    ON dbo.Drugs (DrugName, ActiveIngredient)
    INCLUDE (DrugCode, IsPrescription, IsActive);
GO

PRINT N'Tạo cơ sở dữ liệu PharmacyManagementDB (25 bảng) thành công!';
GO
