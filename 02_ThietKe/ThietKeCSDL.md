# Thiết kế Cơ sở dữ liệu SQL Server (`PharmacyManagementDB`)

Tổng cộng **25 bảng**, chuẩn hóa đến **3NF** (có lưu vết snapshot giá/hệ số quy đổi và các cột tổng đầu phiếu phục vụ báo cáo).

## 1. Phân nhóm 25 bảng
- **Hệ thống & Phân quyền (4):** `Roles`, `Employees`, `Accounts`, `AuditLogs`
- **Đối tác (2):** `Customers`, `Suppliers`
- **Danh mục thuốc & Giá (5):** `DrugCategories`, `Manufacturers`, `Units`, `Drugs`, `DrugUnits`
- **Kho theo lô (1):** `DrugBatches`
- **Nhập hàng & Công nợ NCC (3):** `ImportReceipts`, `ImportReceiptDetails`, `SupplierPayments`
- **Bán hàng (2):** `SalesInvoices`, `SalesInvoiceDetails`
- **Đổi / Trả 2 chiều (4):** `CustomerReturns`, `CustomerReturnDetails`, `SupplierReturns`, `SupplierReturnDetails`
- **Kiểm kê & Xuất hủy (4):** `InventoryChecks`, `InventoryCheckDetails`, `DisposalReceipts`, `DisposalReceiptDetails`

> Chi tiết kiểu dữ liệu, ràng buộc `CHECK`, `UNIQUE`, Filtered Unique Index và Index tối ưu nằm trong [01_CreateDatabase.sql](../03_Database/01_CreateDatabase.sql).

## 2. Sơ đồ ERD (Mermaid)

```mermaid
erDiagram
    Roles ||--o{ Accounts : "assigns"
    Employees ||--o| Accounts : "has_login"
    Accounts ||--o{ AuditLogs : "records"

    DrugCategories ||--o{ Drugs : "classifies"
    Manufacturers ||--o{ Drugs : "produces"
    Units ||--o{ Drugs : "base_unit"
    Drugs ||--o{ DrugUnits : "converts"
    Units ||--o{ DrugUnits : "used_in"
    Drugs ||--o{ DrugBatches : "stored_as"

    Suppliers ||--o{ ImportReceipts : "supplies"
    Employees ||--o{ ImportReceipts : "creates"
    ImportReceipts ||--|{ ImportReceiptDetails : "contains"
    Drugs ||--o{ ImportReceiptDetails : "imported"
    Units ||--o{ ImportReceiptDetails : "import_unit"
    DrugBatches ||--o{ ImportReceiptDetails : "linked_batch"
    ImportReceipts ||--o{ SupplierPayments : "paid_by"
    Employees ||--o{ SupplierPayments : "executes"

    Customers ||--o{ SalesInvoices : "buys"
    Employees ||--o{ SalesInvoices : "sells"
    SalesInvoices ||--|{ SalesInvoiceDetails : "contains"
    DrugBatches ||--o{ SalesInvoiceDetails : "sold_from_FEFO"
    Units ||--o{ SalesInvoiceDetails : "sale_unit"

    SalesInvoices ||--o{ CustomerReturns : "has_return"
    Employees ||--o{ CustomerReturns : "handles"
    CustomerReturns ||--|{ CustomerReturnDetails : "contains"
    SalesInvoiceDetails ||--o{ CustomerReturnDetails : "returns_item"

    Suppliers ||--o{ SupplierReturns : "receives"
    ImportReceipts ||--o{ SupplierReturns : "references"
    Employees ||--o{ SupplierReturns : "creates_approves"
    SupplierReturns ||--|{ SupplierReturnDetails : "contains"
    DrugBatches ||--o{ SupplierReturnDetails : "returned_batch"

    Employees ||--o{ InventoryChecks : "creates_approves"
    InventoryChecks ||--|{ InventoryCheckDetails : "contains"
    DrugBatches ||--o{ InventoryCheckDetails : "checked_batch"

    Employees ||--o{ DisposalReceipts : "creates_approves"
    DisposalReceipts ||--|{ DisposalReceiptDetails : "contains"
    DrugBatches ||--o{ DisposalReceiptDetails : "disposed_batch"
```

## 3. Đánh giá chuẩn hóa 3NF
- **1NF:** Giá trị nguyên tử, không có nhóm cột lặp.
- **2NF:** Khóa chính đơn trên mọi bảng chi tiết; thuộc tính phụ thuộc hoàn toàn vào khóa chính.
- **3NF:** Tách `Manufacturers`, `DrugCategories`, `Units`, `Accounts`, `Roles`. Bảng chi tiết bán/kiểm kê/hủy/trả NCC chỉ lưu `BatchID` (không lặp `DrugID`); `CustomerReturnDetails` chỉ lưu `InvoiceDetailID`.
- **Phi chuẩn hóa có kiểm soát:** Snapshot `UnitPrice`, `UnitCostSnapshot`, `ConversionRate` để bảo toàn lịch sử tài chính. Cột tính nội bộ (`LineTotal`, `FinalAmount`, `DiffQty`, `LineRefund`, `LossValue`) dùng Computed Column `PERSISTED`.
