/* ============================================================================
   HỆ THỐNG QUẢN LÝ NHÀ THUỐC - SCRIPT NẠP DỮ LIỆU MẪU (SQL SERVER / T-SQL)
   Yêu cầu: Chạy sau file 01_CreateDatabase.sql.
   Lưu ý:
     - Dữ liệu hạn sử dụng (NSX/HSD) và ngày giao dịch dùng ngày tương đối
       so với SYSDATETIME() nên luôn đảm bảo có lô CÒN HẠN, CẬN HẠN, ĐÃ HẾT HẠN
       bất kể chạy script vào thời điểm nào.
     - Không INSERT vào các cột tính toán (LineTotal, FinalAmount, DiffQty,
       LineRefund, LossValue).
   ============================================================================ */

USE PharmacyManagementDB;
GO

SET NOCOUNT ON;
GO

DECLARE @Today DATE = CAST(SYSDATETIME() AS DATE);

-- ============================================================================
-- 1. Roles (3 vai trò)
-- ============================================================================
INSERT INTO dbo.Roles (RoleName, Description)
VALUES
    (N'Quản lý',  N'Toàn quyền quản trị hệ thống, duyệt phiếu kiểm kê/xuất hủy/trả NCC và xem báo cáo tài chính'),
    (N'Dược sĩ',  N'Tư vấn, tra cứu thuốc, lập hóa đơn bán hàng (Rx/OTC) và xử lý khách trả hàng'),
    (N'Thủ kho',  N'Quản lý nhà cung cấp, lập phiếu nhập kho, theo dõi tồn kho, kiểm kê và đề xuất xuất hủy');

-- ============================================================================
-- 2. Employees (5 nhân viên)
-- ============================================================================
INSERT INTO dbo.Employees (EmployeeCode, FullName, Gender, DateOfBirth, Phone, Email, Address, Position, HireDate, IsActive)
VALUES
    ('NV001', N'Nguyễn Minh Quân',  N'Nam', '1988-04-12', '0901112233', 'quan.nm@nhathuoc.vn',   N'12 Nguyễn Trãi, Q.1, TP.HCM',       N'Chủ nhà thuốc / Dược sĩ ĐH', '2021-01-15', 1),
    ('NV002', N'Trần Thị Thu Hà',   N'Nữ',  '1995-08-23', '0912223344', 'ha.ttt@nhathuoc.vn',    N'45 Lê Lợi, Q.3, TP.HCM',            N'Dược sĩ bán hàng',           '2022-06-01', 1),
    ('NV003', N'Lê Hoàng Phúc',     N'Nam', '1993-11-05', '0923334455', 'phuc.lh@nhathuoc.vn',   N'88 Hai Bà Trưng, Q.1, TP.HCM',      N'Thủ kho chính',              '2022-09-10', 1),
    ('NV004', N'Phạm Ngọc Lan',     N'Nữ',  '1997-02-19', '0934445566', NULL,                    N'102 Cách Mạng Tháng 8, Q.3, TP.HCM',N'Nhân viên phụ kho',          '2023-03-20', 1),
    ('NV005', N'Vũ Đức Anh',        N'Nam', '1996-07-30', '0945556677', 'anh.vd@nhathuoc.vn',    N'27 Phan Xích Long, Phú Nhuận',      N'Dược sĩ bán hàng',           '2024-02-01', 1);

-- ============================================================================
-- 3. Accounts (5 tài khoản - mật khẩu lưu dạng băm SHA-256 minh họa)
-- ============================================================================
INSERT INTO dbo.Accounts (Username, PasswordHash, EmployeeID, RoleID, IsActive, LastLoginAt)
VALUES
    ('admin_quan',   CONVERT(NVARCHAR(64), HASHBYTES('SHA2_256', N'Admin@123'), 2),  1, 1, 1, DATEADD(HOUR, -1, SYSDATETIME())),
    ('ds_thuha',     CONVERT(NVARCHAR(64), HASHBYTES('SHA2_256', N'DsHa@123'), 2),   2, 2, 1, DATEADD(HOUR, -3, SYSDATETIME())),
    ('tk_hoangphuc', CONVERT(NVARCHAR(64), HASHBYTES('SHA2_256', N'TkPhuc@123'), 2), 3, 3, 1, DATEADD(HOUR, -5, SYSDATETIME())),
    ('tk_ngoclan',   CONVERT(NVARCHAR(64), HASHBYTES('SHA2_256', N'TkLan@123'), 2),  4, 3, 1, DATEADD(DAY, -1, SYSDATETIME())),
    ('ds_ducanh',    CONVERT(NVARCHAR(64), HASHBYTES('SHA2_256', N'DsAnh@123'), 2),  5, 2, 1, DATEADD(HOUR, -2, SYSDATETIME()));

-- ============================================================================
-- 4. AuditLogs (5 bản ghi nhật ký)
-- ============================================================================
INSERT INTO dbo.AuditLogs (AccountID, ActionType, TableName, RecordID, Description, CreatedAt)
VALUES
    (1, 'LOGIN',   'Accounts',         '1', N'Quản lý đăng nhập hệ thống đầu ca',                DATEADD(HOUR, -1, SYSDATETIME())),
    (3, 'INSERT',  'ImportReceipts',   '3', N'Lập phiếu nhập PN202612001 từ NCC Dược Hậu Giang', DATEADD(DAY, -10, SYSDATETIME())),
    (1, 'APPROVE', 'SupplierReturns',  '1', N'Duyệt phiếu trả NCC THNCC202612001',              DATEADD(DAY, -5, SYSDATETIME())),
    (1, 'APPROVE', 'DisposalReceipts', '1', N'Duyệt phiếu xuất hủy XH202612001 (thuốc hết hạn)',DATEADD(DAY, -4, SYSDATETIME())),
    (1, 'APPROVE', 'InventoryChecks',  '1', N'Duyệt phiếu kiểm kê định kỳ KK202612001',         DATEADD(DAY, -2, SYSDATETIME()));

-- ============================================================================
-- 5. Customers (8 khách hàng - có 2 khách Phone = NULL kiểm chứng Filtered Index)
-- ============================================================================
INSERT INTO dbo.Customers (CustomerCode, FullName, Phone, Gender, DateOfBirth, Address, AllergyNote, LoyaltyPoints, IsActive)
VALUES
    ('KH001', N'Đặng Văn Hùng',    '0981000001', N'Nam', '1985-03-14', N'15 Võ Văn Tần, Q.3, TP.HCM',       NULL,                        120, 1),
    ('KH002', N'Nguyễn Thị Mai',   '0981000002', N'Nữ',  '1990-10-08', N'22 Điện Biên Phủ, Bình Thạnh',     N'Dị ứng nhóm Penicillin',   250, 1),
    ('KH003', N'Hoàng Gia Bảo',    '0981000003', N'Nam', '1978-06-21', N'77 Nguyễn Đình Chiểu, Q.3, TP.HCM',NULL,                         80, 1),
    ('KH004', N'Bùi Thị Lan Anh',  '0981000004', N'Nữ',  '1965-12-02', N'91 Trần Hưng Đạo, Q.5, TP.HCM',    N'Tiền sử tiểu đường type 2',340, 1),
    ('KH005', N'Phạm Quốc Trung',  '0981000005', N'Nam', '2000-01-17', N'34 Lý Thường Kiệt, Q.10, TP.HCM',  NULL,                         45, 1),
    ('KH006', N'Trịnh Mỹ Duyên',   '0981000006', N'Nữ',  '1994-09-29', N'56 Sư Vạn Hạnh, Q.10, TP.HCM',     N'Dị ứng hải sản',           110, 1),
    ('KH007', N'Khách quen cô Ba', NULL,         N'Nữ',  NULL,         N'Chợ Bến Thành, Q.1, TP.HCM',       NULL,                         10, 1),
    ('KH008', N'Khách lẻ anh Tư',  NULL,         N'Nam', NULL,         NULL,                                NULL,                          0, 1);

-- ============================================================================
-- 6. Suppliers (5 nhà cung cấp - 1 NCC TaxCode = NULL)
-- ============================================================================
INSERT INTO dbo.Suppliers (SupplierCode, SupplierName, TaxCode, Phone, Email, Address, ContactPerson, IsActive)
VALUES
    ('NCC01', N'Công ty CP Dược Hậu Giang (DHG Pharma)', '1800156801', '02923891433', 'sales@dhgpharma.com.vn',   N'288 Bis Nguyễn Văn Cừ, Cần Thơ',       N'Nguyễn Văn Tài',   1),
    ('NCC02', N'Công ty CP Dược phẩm Sanofi Việt Nam',   '0301234567', '02838298526', 'order@sanofi-vn.com',      N'123 Nguyễn Khoái, Q.4, TP.HCM',        N'Trần Hồng Nhung',  1),
    ('NCC03', N'Công ty CP Traphaco',                    '0100108656', '02436814922', 'banhang@traphaco.com.vn',  N'75 Yên Ninh, Ba Đình, Hà Nội',         N'Lê Quang Huy',     1),
    ('NCC04', N'Công ty TNHH Dược phẩm Imexpharm',       '1400384433', '02773851941', 'info@imexpharm.com',       N'04 Đường 30/4, Cao Lãnh, Đồng Tháp',   N'Phạm Thị Bích',    1),
    ('NCC05', N'Nhà phân phối Dược phẩm Minh Tâm',       NULL,         '02839112233', 'minhtam.pharma@gmail.com', N'19 Tô Hiến Thành, Q.10, TP.HCM',       N'Vũ Văn Minh',      1);

-- ============================================================================
-- 7. DrugCategories (6 nhóm thuốc)
-- ============================================================================
INSERT INTO dbo.DrugCategories (CategoryName, Description)
VALUES
    (N'Giảm đau - Hạ sốt',    N'Thuốc hạ sốt, giảm đau thông thường'),
    (N'Kháng sinh',           N'Thuốc kháng sinh kê đơn (Rx)'),
    (N'Vitamin & Khoáng chất',N'Bổ sung vitamin, tăng sức đề kháng'),
    (N'Tiêu hóa',             N'Thuốc dạ dày, men tiêu hóa, cầm tiêu chảy'),
    (N'Dị ứng - Hô hấp',      N'Thuốc kháng histamin, siro ho'),
    (N'Da liễu & Mãn tính',   N'Thuốc bôi ngoài da và thuốc điều trị bệnh nền');

-- ============================================================================
-- 8. Manufacturers (6 nhà sản xuất)
-- ============================================================================
INSERT INTO dbo.Manufacturers (ManufacturerName, Country)
VALUES
    (N'DHG Pharma',          N'Việt Nam'),
    (N'Sanofi',              N'Pháp'),
    (N'GSK (GlaxoSmithKline)',N'Anh'),
    (N'Ipsen Pharma',        N'Pháp'),
    (N'Bayer',               N'Đức'),
    (N'Engelhard Arzneimittel',N'Đức');

-- ============================================================================
-- 9. Units (6 đơn vị tính)
-- ============================================================================
INSERT INTO dbo.Units (UnitName)
VALUES
    (N'Viên'), -- 1
    (N'Vỉ'),   -- 2
    (N'Hộp'),  -- 3
    (N'Chai'), -- 4
    (N'Gói'),  -- 5
    (N'Tuýp'); -- 6

-- ============================================================================
-- 10. Drugs (12 loại thuốc - có Rx & OTC, có Barcode NULL)
-- ============================================================================
INSERT INTO dbo.Drugs (DrugCode, Barcode, DrugName, ActiveIngredient, Strength, DosageForm, PackagingSpec, CategoryID, ManufacturerID, BaseUnitID, IsPrescription, MinStockQty, IsActive)
VALUES
    ('TH0001', '8935000100011', N'Hapacol 500mg',         N'Paracetamol',                 N'500mg',  N'Viên nén',     N'Hộp 10 vỉ x 10 viên', 1, 1, 1, 0, 100, 1), -- 1
    ('TH0002', '8935000100028', N'Amoxicillin 500mg',     N'Amoxicillin',                 N'500mg',  N'Viên nang',    N'Hộp 10 vỉ x 10 viên', 2, 1, 1, 1,  80, 1), -- 2 (Rx)
    ('TH0003', '3582910000031', N'Efferalgan 500mg',      N'Paracetamol',                 N'500mg',  N'Viên sủi',     N'Hộp 4 vỉ x 4 viên',   1, 2, 1, 0,  48, 1), -- 3
    ('TH0004', '8935000100042', N'Vitamin C 500mg',       N'Acid Ascorbic',               N'500mg',  N'Viên nén',     N'Hộp 10 vỉ x 10 viên', 3, 1, 1, 0,  50, 1), -- 4
    ('TH0005', '3582910000055', N'Omeprazol 20mg',        N'Omeprazol',                   N'20mg',   N'Viên nang',    N'Hộp 3 vỉ x 10 viên',  4, 2, 1, 1,  60, 1), -- 5 (Rx)
    ('TH0006', '5000456000064', N'Augmentin 625mg',       N'Amoxicillin + Acid Clavulanic',N'625mg', N'Viên nén bao', N'Hộp 2 vỉ x 7 viên',   2, 3, 1, 1,  28, 1), -- 6 (Rx)
    ('TH0007', '3582910000079', N'Smecta 3g',             N'Diosmectit',                  N'3g',     N'Bột pha uống', N'Hộp 30 gói',          4, 4, 5, 0,  60, 1), -- 7
    ('TH0008', NULL,            N'Cetirizin 10mg',        N'Cetirizin dihydroclorid',     N'10mg',   N'Viên nén',     N'Hộp 10 vỉ x 10 viên', 5, 1, 1, 0, 100, 1), -- 8
    ('TH0009', '4011548000091', N'Siro ho Prospan 100ml', N'Cao lá thường xuân',          N'100ml',  N'Siro uống',    N'Chai 100ml',          5, 6, 4, 0,   5, 1), -- 9
    ('TH0010', '4008500000102', N'Bepanthen Balm 30g',    N'Dexpanthenol',                N'5%',     N'Thuốc mỡ',     N'Tuýp 30g',            6, 5, 6, 0,   5, 1), -- 10
    ('TH0011', NULL,            N'Oresol 245',            N'Natri clorid + Kali clorid',  N'4.1g',   N'Bột pha uống', N'Hộp 20 gói',          4, 1, 5, 0,  40, 1), -- 11
    ('TH0012', '3582910000123', N'Glucophage 500mg',      N'Metformin hydroclorid',       N'500mg',  N'Viên nén',     N'Hộp 4 vỉ x 15 viên',  6, 2, 1, 1,  60, 1); -- 12 (Rx)

-- ============================================================================
-- 11. DrugUnits (Quy đổi ĐVT & Giá bán hiện hành)
-- ============================================================================
INSERT INTO dbo.DrugUnits (DrugID, UnitID, ConversionRate, SellingPrice, IsDefaultSale)
VALUES
    -- Hapacol 500mg (1:Viên, 2:Vỉ=10, 3:Hộp=100)
    (1, 1,   1,   1200.00, 0),
    (1, 2,  10,  10000.00, 1),
    (1, 3, 100,  90000.00, 0),
    -- Amoxicillin 500mg
    (2, 1,   1,   2000.00, 0),
    (2, 2,  10,  18000.00, 1),
    (2, 3, 100, 165000.00, 0),
    -- Efferalgan 500mg (Hộp=16)
    (3, 1,   1,   4000.00, 0),
    (3, 3,  16,  58000.00, 1),
    -- Vitamin C 500mg
    (4, 2,  10,  12000.00, 1),
    (4, 3, 100, 105000.00, 0),
    -- Omeprazol 20mg (Hộp=30)
    (5, 2,  10,  24000.00, 0),
    (5, 3,  30,  68000.00, 1),
    -- Augmentin 625mg (Hộp=14)
    (6, 3,  14, 210000.00, 1),
    -- Smecta 3g (5:Gói, 3:Hộp=30)
    (7, 5,   1,   5000.00, 1),
    (7, 3,  30, 138000.00, 0),
    -- Cetirizin 10mg
    (8, 2,  10,   8000.00, 1),
    (8, 3, 100,  70000.00, 0),
    -- Prospan 100ml (4:Chai)
    (9, 4,   1,  82000.00, 1),
    -- Bepanthen 30g (6:Tuýp)
    (10, 6,  1,  62000.00, 1),
    -- Oresol 245 (5:Gói, 3:Hộp=20)
    (11, 5,  1,   2500.00, 1),
    (11, 3, 20,  45000.00, 0),
    -- Glucophage 500mg (Hộp=60)
    (12, 3, 60,  75000.00, 1);

-- ============================================================================
-- 12. DrugBatches (18 lô thuốc: còn hạn, cận hạn, hết hạn, tồn nhiều, tồn thấp)
-- ============================================================================
INSERT INTO dbo.DrugBatches (DrugID, BatchNumber, ManufactureDate, ExpiryDate, ImportUnitCost, QuantityOnHand, Status)
VALUES
    -- BatchID 1: CẬN HẠN (+18 ngày) - Hapacol
    (1,  'PARA-25Z', DATEADD(DAY, -345, @Today), DATEADD(DAY,   18, @Today),   520.00,  120, 'ACTIVE'),
    -- BatchID 2: CÒN HẠN (+420 ngày), TỒN NHIỀU - Hapacol
    (1,  'PARA-26A', DATEADD(DAY,  -90, @Today), DATEADD(DAY,  420, @Today),   550.00,  950, 'ACTIVE'),
    -- BatchID 3: CẬN HẠN (+12 ngày) - Amoxicillin
    (2,  'AMOX-25Z', DATEADD(DAY, -350, @Today), DATEADD(DAY,   12, @Today),  1150.00,   40, 'ACTIVE'),
    -- BatchID 4: CÒN HẠN (+360 ngày) - Amoxicillin
    (2,  'AMOX-26A', DATEADD(DAY,  -60, @Today), DATEADD(DAY,  360, @Today),  1200.00,  480, 'ACTIVE'),
    -- BatchID 5: CÒN HẠN (+300 ngày) - Efferalgan
    (3,  'EFFE-26A', DATEADD(DAY, -120, @Today), DATEADD(DAY,  300, @Today),  2625.00,  224, 'ACTIVE'),
    -- BatchID 6: CÒN HẠN (+400 ngày) - Vitamin C
    (4,  'VITC-26A', DATEADD(DAY, -100, @Today), DATEADD(DAY,  400, @Today),   700.00,  370, 'ACTIVE'),
    -- BatchID 7: CÒN HẠN (+330 ngày) - Omeprazol
    (5,  'OMEP-26A', DATEADD(DAY,  -80, @Today), DATEADD(DAY,  330, @Today),  1600.00,  240, 'ACTIVE'),
    -- BatchID 8: TỒN THẤP (14 <= MinStockQty 28) - Augmentin
    (6,  'AUGM-26A', DATEADD(DAY,  -45, @Today), DATEADD(DAY,  270, @Today), 11428.57,   14, 'ACTIVE'),
    -- BatchID 9: CÒN HẠN (+380 ngày) - Smecta
    (7,  'SMEC-26B', DATEADD(DAY,  -70, @Today), DATEADD(DAY,  380, @Today),  3200.00,  142, 'ACTIVE'),
    -- BatchID 10: TỒN NHIỀU (780 viên) - Cetirizin
    (8,  'CETI-26B', DATEADD(DAY,  -90, @Today), DATEADD(DAY,  500, @Today),   400.00,  780, 'ACTIVE'),
    -- BatchID 11: TỒN THẤP (4 <= MinStockQty 5) - Prospan
    (9,  'PROS-26B', DATEADD(DAY,  -60, @Today), DATEADD(DAY,  450, @Today), 60000.00,    4, 'ACTIVE'),
    -- BatchID 12: CÒN HẠN (+320 ngày) - Bepanthen
    (10, 'BEPA-26C', DATEADD(DAY, -110, @Today), DATEADD(DAY,  320, @Today), 45000.00,    9, 'ACTIVE'),
    -- BatchID 13: CÒN HẠN (+290 ngày) - Oresol
    (11, 'ORES-26C', DATEADD(DAY,  -80, @Today), DATEADD(DAY,  290, @Today),  1500.00,  155, 'ACTIVE'),
    -- BatchID 14: CÒN HẠN (+350 ngày) - Glucophage
    (12, 'METF-26C', DATEADD(DAY, -100, @Today), DATEADD(DAY,  350, @Today),   833.33,  180, 'ACTIVE'),
    -- BatchID 15: ĐÃ HẾT HẠN (-30 ngày) - Hapacol
    (1,  'PARA-25X', DATEADD(DAY, -760, @Today), DATEADD(DAY,  -30, @Today),   500.00,  250, 'EXPIRED'),
    -- BatchID 16: ĐÃ HẾT HẠN & ĐÃ HỦY (-60 ngày) - Amoxicillin
    (2,  'AMOX-25E', DATEADD(DAY, -790, @Today), DATEADD(DAY,  -60, @Today),  1150.00,    0, 'DISPOSED'),
    -- BatchID 17: CẬN HẠN (+25 ngày) & ĐANG KHÓA - Efferalgan
    (3,  'EFFE-25Y', DATEADD(DAY, -340, @Today), DATEADD(DAY,   25, @Today),  2625.00,   16, 'LOCKED'),
    -- BatchID 18: ĐÃ HẾT HẠN (-15 ngày) - Augmentin
    (6,  'AUGM-25E', DATEADD(DAY, -750, @Today), DATEADD(DAY,  -15, @Today), 11000.00,   14, 'EXPIRED');

-- ============================================================================
-- 13. ImportReceipts (5 phiếu nhập - có phiếu trả đủ, trả 1 phần, còn nợ, nháp)
-- ============================================================================
INSERT INTO dbo.ImportReceipts (ReceiptCode, SupplierInvoiceNo, SupplierID, EmployeeID, ImportDate, TotalAmount, PaidAmount, Status, Note)
VALUES
    ('PN202611001', 'HDDHG-0012', 1, 3, DATEADD(DAY, -35, SYSDATETIME()), 1500000.00, 1500000.00, 'CONFIRMED', N'Đã thanh toán đủ qua chuyển khoản'),
    ('PN202611002', 'HDSN-0045',  2, 3, DATEADD(DAY, -22, SYSDATETIME()), 1750000.00, 1000000.00, 'CONFIRMED', N'Thanh toán 2 đợt, còn nợ 750.000đ'),
    ('PN202612001', 'HDTR-0108',  3, 3, DATEADD(DAY, -10, SYSDATETIME()), 1280000.00,       0.00, 'CONFIRMED', N'Ghi nợ 30 ngày'),
    ('PN202612002', 'HDIM-0077',  4, 4, DATEADD(DAY,  -6, SYSDATETIME()),  890000.00,  890000.00, 'CONFIRMED', N'Đã quẹt thẻ thanh toán đủ'),
    ('PN202612003', NULL,         5, 3, DATEADD(DAY,  -1, SYSDATETIME()),  550000.00,       0.00, 'DRAFT',     N'Phiếu nhập nháp chờ kiểm đếm');

-- ============================================================================
-- 14. ImportReceiptDetails (13 dòng chi tiết khớp 100% TotalAmount)
-- ============================================================================
INSERT INTO dbo.ImportReceiptDetails (ImportReceiptID, DrugID, UnitID, ConversionRate, BatchNumber, ManufactureDate, ExpiryDate, BatchID, Quantity, UnitCost)
VALUES
    -- PN202611001 (Tổng = 1,500,000)
    (1,  1, 3, 100, 'PARA-26A', DATEADD(DAY,  -90, @Today), DATEADD(DAY, 420, @Today),    2, 10,  55000.00),
    (1,  2, 3, 100, 'AMOX-26A', DATEADD(DAY,  -60, @Today), DATEADD(DAY, 360, @Today),    4,  5, 120000.00),
    (1,  4, 3, 100, 'VITC-26A', DATEADD(DAY, -100, @Today), DATEADD(DAY, 400, @Today),    6,  5,  70000.00),
    -- PN202611002 (Tổng = 1,750,000)
    (2,  3, 3,  16, 'EFFE-26A', DATEADD(DAY, -120, @Today), DATEADD(DAY, 300, @Today),    5, 15,  42000.00),
    (2,  5, 3,  30, 'OMEP-26A', DATEADD(DAY,  -80, @Today), DATEADD(DAY, 330, @Today),    7, 10,  48000.00),
    (2,  6, 3,  14, 'AUGM-26A', DATEADD(DAY,  -45, @Today), DATEADD(DAY, 270, @Today),    8,  4, 160000.00),
    -- PN202612001 (Tổng = 1,280,000)
    (3,  7, 3,  30, 'SMEC-26B', DATEADD(DAY,  -70, @Today), DATEADD(DAY, 380, @Today),    9,  5,  96000.00),
    (3,  8, 3, 100, 'CETI-26B', DATEADD(DAY,  -90, @Today), DATEADD(DAY, 500, @Today),   10,  8,  40000.00),
    (3,  9, 4,   1, 'PROS-26B', DATEADD(DAY,  -60, @Today), DATEADD(DAY, 450, @Today),   11,  8,  60000.00),
    -- PN202612002 (Tổng = 890,000)
    (4, 10, 6,   1, 'BEPA-26C', DATEADD(DAY, -110, @Today), DATEADD(DAY, 320, @Today),   12, 10,  45000.00),
    (4, 11, 3,  20, 'ORES-26C', DATEADD(DAY,  -80, @Today), DATEADD(DAY, 290, @Today),   13,  8,  30000.00),
    (4, 12, 3,  60, 'METF-26C', DATEADD(DAY, -100, @Today), DATEADD(DAY, 350, @Today),   14,  4,  50000.00),
    -- PN202612003 (DRAFT, Tổng = 550,000 -> BatchID = NULL)
    (5,  1, 3, 100, 'PARA-26D', DATEADD(DAY,  -10, @Today), DATEADD(DAY, 700, @Today), NULL, 10,  55000.00);

-- ============================================================================
-- 15. SupplierPayments (4 phiếu chi khớp 100% PaidAmount của ImportReceipts)
-- ============================================================================
INSERT INTO dbo.SupplierPayments (PaymentCode, ImportReceiptID, EmployeeID, PaymentDate, Amount, PaymentMethod, Note)
VALUES
    ('PC202611001', 1, 1, DATEADD(DAY, -34, SYSDATETIME()), 1500000.00, 'BANK_TRANSFER', N'Thanh toán đủ phiếu PN202611001'),
    ('PC202611002', 2, 1, DATEADD(DAY, -22, SYSDATETIME()),  600000.00, 'CASH',          N'Đợt 1 phiếu PN202611002'),
    ('PC202612001', 2, 1, DATEADD(DAY,  -8, SYSDATETIME()),  400000.00, 'BANK_TRANSFER', N'Đợt 2 phiếu PN202611002'),
    ('PC202612002', 4, 1, DATEADD(DAY,  -6, SYSDATETIME()),  890000.00, 'CARD',          N'Thanh toán đủ phiếu PN202612002');

-- ============================================================================
-- 16. SalesInvoices (8 hóa đơn: vãng lai, thành viên, kê đơn Rx, giảm giá)
-- ============================================================================
INSERT INTO dbo.SalesInvoices (InvoiceCode, InvoiceDate, CustomerID, EmployeeID, DoctorName, HospitalName, PrescriptionRef, SubTotal, DiscountAmount, PaymentMethod, Status)
VALUES
    ('HD202612001', DATEADD(DAY, -7, SYSDATETIME()),    1, 2, NULL,                 NULL,               NULL,       56000.00,     0.00, 'CASH',          'COMPLETED'),
    ('HD202612002', DATEADD(DAY, -6, SYSDATETIME()),    2, 2, N'BS. Trần Minh Khoa', N'BV Bạch Mai',     'DT-88912', 246000.00, 10000.00, 'BANK_TRANSFER', 'COMPLETED'),
    ('HD202612003', DATEADD(DAY, -5, SYSDATETIME()), NULL, 5, NULL,                 NULL,               NULL,      140000.00,     0.00, 'CASH',          'COMPLETED'),
    ('HD202612004', DATEADD(DAY, -4, SYSDATETIME()),    3, 2, NULL,                 NULL,               NULL,       50000.00,  5000.00, 'CARD',          'COMPLETED'),
    ('HD202612005', DATEADD(DAY, -3, SYSDATETIME()),    4, 5, N'BS. Lê Hoàng Nam',   N'BV Chợ Rẫy',      'DT-90455', 211000.00,     0.00, 'BANK_TRANSFER', 'COMPLETED'),
    ('HD202612006', DATEADD(DAY, -2, SYSDATETIME()),    5, 2, NULL,                 NULL,               NULL,       62500.00,     0.00, 'CASH',          'COMPLETED'),
    ('HD202612007', DATEADD(DAY, -1, SYSDATETIME()),    6, 5, NULL,                 NULL,               NULL,       78000.00,     0.00, 'BANK_TRANSFER', 'COMPLETED'),
    ('HD202612008', DATEADD(HOUR, -4, SYSDATETIME()),NULL, 2, NULL,                 NULL,               NULL,      114600.00,     0.00, 'CASH',          'COMPLETED');

-- ============================================================================
-- 17. SalesInvoiceDetails (16 dòng chi tiết - có hóa đơn tách 2 lô theo FEFO)
-- ============================================================================
INSERT INTO dbo.SalesInvoiceDetails (InvoiceID, BatchID, UnitID, ConversionRate, Quantity, UnitPrice, UnitCostSnapshot)
VALUES
    -- HD202612001 (Tổng = 56,000)
    (1,  2, 2,  10,  2,  10000.00,   550.00), -- InvoiceDetailID 1: Hapacol 2 vỉ
    (1,  6, 2,  10,  3,  12000.00,   700.00), -- InvoiceDetailID 2: Vitamin C 3 vỉ
    -- HD202612002 (Rx, Tổng = 246,000)
    (2,  4, 2,  10,  2,  18000.00,  1200.00), -- InvoiceDetailID 3: Amoxicillin 2 vỉ
    (2,  8, 3,  14,  1, 210000.00, 11428.57), -- InvoiceDetailID 4: Augmentin 1 hộp
    -- HD202612003 (Tổng = 140,000)
    (3,  5, 3,  16,  1,  58000.00,  2625.00), -- InvoiceDetailID 5: Efferalgan 1 hộp
    (3, 11, 4,   1,  1,  82000.00, 60000.00), -- InvoiceDetailID 6: Prospan 1 chai
    -- HD202612004 (Minh họa FEFO tách 2 lô Hapacol, Tổng = 50,000)
    (4,  1, 2,  10,  1,  10000.00,   520.00), -- InvoiceDetailID 7: Lô cận hạn PARA-25Z
    (4,  2, 2,  10,  4,  10000.00,   550.00), -- InvoiceDetailID 8: Lô hạn dài PARA-26A
    -- HD202612005 (Rx, Tổng = 211,000)
    (5,  7, 3,  30,  2,  68000.00,  1600.00), -- InvoiceDetailID 9: Omeprazol 2 hộp
    (5, 14, 3,  60,  1,  75000.00,   833.33), -- InvoiceDetailID 10: Glucophage 1 hộp
    -- HD202612006 (Tổng = 62,500)
    (6,  9, 5,   1, 10,   5000.00,  3200.00), -- InvoiceDetailID 11: Smecta 10 gói
    (6, 13, 5,   1,  5,   2500.00,  1500.00), -- InvoiceDetailID 12: Oresol 5 gói
    -- HD202612007 (Tổng = 78,000)
    (7, 10, 2,  10,  2,   8000.00,   400.00), -- InvoiceDetailID 13: Cetirizin 2 vỉ
    (7, 12, 6,   1,  1,  62000.00, 45000.00), -- InvoiceDetailID 14: Bepanthen 1 tuýp
    -- HD202612008 (Tổng = 114,600)
    (8,  1, 1,   1,  8,   1200.00,   520.00), -- InvoiceDetailID 15: Hapacol 8 viên lẻ
    (8,  6, 3, 100,  1, 105000.00,   700.00); -- InvoiceDetailID 16: Vitamin C 1 hộp

-- ============================================================================
-- 18. CustomerReturns (2 phiếu khách trả hàng)
-- ============================================================================
INSERT INTO dbo.CustomerReturns (ReturnCode, InvoiceID, EmployeeID, ReturnDate, TotalRefund, Reason)
VALUES
    ('THKH202612001', 1, 2, DATEADD(DAY, -5, SYSDATETIME()), 12000.00, N'Khách mua dư 1 vỉ Vitamin C, còn nguyên tem'),
    ('THKH202612002', 6, 5, DATEADD(DAY, -1, SYSDATETIME()), 10000.00, N'Khách trả lại 2 gói Smecta chưa sử dụng');

-- ============================================================================
-- 19. CustomerReturnDetails (2 dòng chi tiết khách trả)
-- ============================================================================
INSERT INTO dbo.CustomerReturnDetails (CustomerReturnID, InvoiceDetailID, QuantityReturned, RefundUnitPrice)
VALUES
    (1,  2, 1, 12000.00), -- Trả 1/3 vỉ Vitamin C của HD202612001
    (2, 11, 2,  5000.00); -- Trả 2/10 gói Smecta của HD202612006

-- ============================================================================
-- 20. SupplierReturns (2 phiếu trả NCC: 1 APPROVED, 1 DRAFT)
-- ============================================================================
INSERT INTO dbo.SupplierReturns (ReturnCode, SupplierID, ImportReceiptID, CreatedByID, ApprovedByID, ReturnDate, TotalValue, Status, Reason)
VALUES
    ('THNCC202612001', 1, 1,    3,    1, DATEADD(DAY, -5, SYSDATETIME()), 100000.00, 'APPROVED', N'Trả lô thuốc cận/hết hạn theo thỏa thuận đổi trả'),
    ('THNCC202612002', 2, 2,    3, NULL, DATEADD(DAY, -1, SYSDATETIME()),  42000.00, 'DRAFT',    N'Đề xuất trả 1 hộp Efferalgan cận hạn đang khóa');

-- ============================================================================
-- 21. SupplierReturnDetails (2 dòng chi tiết trả NCC)
-- ============================================================================
INSERT INTO dbo.SupplierReturnDetails (SupplierReturnID, BatchID, BaseQuantity, UnitPrice)
VALUES
    (1, 15, 200,  500.00), -- PARA-25X
    (2, 17,  16, 2625.00); -- EFFE-25Y

-- ============================================================================
-- 22. InventoryChecks (2 phiếu kiểm kê: 1 APPROVED, 1 DRAFT)
-- ============================================================================
INSERT INTO dbo.InventoryChecks (CheckCode, CheckDate, CreatedByID, ApprovedByID, Status, Note)
VALUES
    ('KK202612001', DATEADD(DAY, -2, SYSDATETIME()), 3,    1, 'APPROVED', N'Kiểm kê định kỳ cuối tháng nhóm giảm đau & kháng sinh'),
    ('KK202612002', DATEADD(HOUR, -6, SYSDATETIME()),4, NULL, 'DRAFT',    N'Kiểm kê đột xuất nhóm tiêu hóa & dị ứng');

-- ============================================================================
-- 23. InventoryCheckDetails (5 dòng chi tiết kiểm kê)
-- ============================================================================
INSERT INTO dbo.InventoryCheckDetails (CheckID, BatchID, SystemQty, ActualQty, Reason)
VALUES
    (1,  1, 122, 120, N'Thất thoát 2 viên do rách vỉ mẫu'),
    (1,  2, 950, 950, N'Khớp số lượng thực tế'),
    (1,  8,  14,  14, N'Khớp - cần nhập thêm vì dưới định mức tồn'),
    (2,  9, 142, 140, N'Chênh lệch 2 gói, đang rà soát hóa đơn'),
    (2, 10, 780, 780, N'Khớp số lượng thực tế');

-- ============================================================================
-- 24. DisposalReceipts (2 phiếu xuất hủy: 1 APPROVED, 1 DRAFT)
-- ============================================================================
INSERT INTO dbo.DisposalReceipts (DisposalCode, DisposalDate, CreatedByID, ApprovedByID, TotalLossValue, Status, Note)
VALUES
    ('XH202612001', DATEADD(DAY, -4, SYSDATETIME()), 3,    1, 115000.00, 'APPROVED', N'Xuất hủy lô Amoxicillin AMOX-25E đã quá hạn'),
    ('XH202612002', DATEADD(DAY, -1, SYSDATETIME()), 4, NULL,  25000.00, 'DRAFT',    N'Đề xuất hủy 50 viên Hapacol hết hạn ẩm mốc');

-- ============================================================================
-- 25. DisposalReceiptDetails (2 dòng chi tiết xuất hủy)
-- ============================================================================
INSERT INTO dbo.DisposalReceiptDetails (DisposalID, BatchID, BaseQuantity, UnitCostSnapshot, Reason)
VALUES
    (1, 16, 100, 1150.00, N'Quá hạn sử dụng 60 ngày'),
    (2, 15,  50,  500.00, N'Quá hạn sử dụng và bao bì ẩm mốc');

GO

PRINT N'Nạp dữ liệu mẫu thành công cho toàn bộ 25 bảng của PharmacyManagementDB!';
GO
