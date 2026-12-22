# Hệ thống Quản lý Nhà thuốc — SQL Server (`PharmacyManagementDB`)

Bài tập lớn môn **Hệ quản trị cơ sở dữ liệu (SQL Server / T-SQL)**.

## Cấu trúc thư mục

| Thư mục | Nội dung |
| :--- | :--- |
| `01_PhanTich/` | Phân tích mục tiêu, đối tượng sử dụng, nghiệp vụ, chức năng, dữ liệu và quy tắc nghiệp vụ (BR01–BR16). |
| `02_ThietKe/` | Thiết kế 25 bảng, khóa chính/ngoại, ràng buộc, chuẩn hóa 3NF và sơ đồ ERD (Mermaid). |
| `03_Database/` | Script `01_CreateDatabase.sql` tạo database, 25 bảng, ràng buộc và index. |
| `04_Data/` | Script `02_InsertSampleData.sql` nạp dữ liệu mẫu tiếng Việt (ngày động theo `SYSDATETIME()`). |
| `05_Queries/` | Script `03_BusinessQueries.sql` gồm 16 truy vấn nghiệp vụ chia theo 8 nhóm. |
| `06_Views/` | Script `04_Views.sql` tạo các View báo cáo tồn kho, cận hạn, hết hạn, công nợ NCC và doanh thu. |
| `07_StoredProcedures/` | Script `05_StoredProcedures.sql` tạo các thủ tục tìm kiếm, duyệt phiếu nhập và duyệt kiểm kê. |
| `08_Functions/` | Script `06_Functions.sql` tạo hàm tính tồn khả dụng, công nợ NCC và gợi ý lô FEFO. |
| `09_Triggers/` | Script `07_Triggers.sql` tạo Trigger chặn bán thuốc hết hạn/bị khóa và chặn trả vượt số lượng đã mua. |
| `10_Transactions/` | Script `08_Transactions_FEFO.sql` minh họa giao dịch nguyên tử (`BEGIN TRAN` / `COMMIT` / `ROLLBACK`) khi bán hàng tách lô FEFO. |
| `11_PhanQuyen/` | Script `09_Security_Roles.sql` tạo LOGIN, USER, ROLE (`rl_Admin`, `rl_Pharmacist`, `rl_WarehouseStaff`), phân quyền `GRANT`/`DENY`/`REVOKE` và kiểm thử. |
| `12_KiemThu/` | Script `10_TestCases.sql` kiểm thử View, Function, Trigger và Transaction FEFO. |
| `13_BaoCao/` | Đề cương và checklist hoàn thiện báo cáo nộp giảng viên. |

## Thứ tự chạy trên SSMS

1. `03_Database/01_CreateDatabase.sql`
2. `04_Data/02_InsertSampleData.sql`
3. `05_Queries/03_BusinessQueries.sql` *(tùy chọn xem kết quả)*
4. `06_Views/04_Views.sql`
5. `07_StoredProcedures/05_StoredProcedures.sql`
6. `08_Functions/06_Functions.sql`
7. `09_Triggers/07_Triggers.sql`
8. `10_Transactions/08_Transactions_FEFO.sql`
9. `11_PhanQuyen/09_Security_Roles.sql`
10. `12_KiemThu/10_TestCases.sql`
