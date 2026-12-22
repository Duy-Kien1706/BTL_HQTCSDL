# Phân tích Hệ thống Quản lý Nhà thuốc

## 1. Mục tiêu hệ thống
- Quản lý chính xác danh mục thuốc (nhóm thuốc, hoạt chất, dạng bào chế, quy đổi ĐVT, thuốc kê đơn Rx / OTC).
- Kiểm soát tồn kho theo **Lô sản xuất & Hạn sử dụng (HSD)**, ưu tiên xuất bán theo nguyên tắc **FEFO (First Expired, First Out)**.
- Chuẩn hóa quy trình **Nhập – Bán – Đổi/Trả – Kiểm kê – Xuất hủy**.
- Cảnh báo sớm thuốc **sắp hết hạn**, **đã hết hạn** và **dưới định mức tồn tối thiểu**.
- Hỗ trợ báo cáo doanh thu, lợi nhuận gộp, công nợ nhà cung cấp và kiểm soát phân quyền.

## 2. Đối tượng sử dụng
| Đối tượng | Quyền hạn cốt lõi |
| :--- | :--- |
| **Quản lý / Admin** | Quản lý tài khoản, phân quyền, danh mục gốc, duyệt kiểm kê/xuất hủy/trả NCC, xem báo cáo tài chính. |
| **Dược sĩ bán hàng** | Tra cứu thuốc, lập hóa đơn bán (ghi nhận đơn thuốc Rx), xử lý khách trả hàng, quản lý khách hàng. |
| **Thủ kho** | Quản lý NCC, lập phiếu nhập theo lô, kiểm kê định kỳ, đề xuất xuất hủy/trả NCC. |
| **Khách hàng** *(dữ liệu)* | Lưu thông tin liên hệ, tiền sử dị ứng, điểm tích lũy và lịch sử mua hàng. |

## 3. Các nhóm nghiệp vụ & chức năng
1. **Hệ thống & Phân quyền:** Đăng nhập, quản lý nhân viên, tài khoản, vai trò, nhật ký thao tác (`AuditLogs`).
2. **Danh mục thuốc & Giá:** Nhóm thuốc, nhà sản xuất, đơn vị tính, thuốc, quy đổi ĐVT & giá bán hiện hành.
3. **Nhập hàng & Công nợ NCC:** Lập/xác nhận phiếu nhập theo lô, thanh toán công nợ nhiều đợt.
4. **Bán hàng & Đổi trả:** Bán lẻ theo FEFO, ghi nhận thông tin đơn thuốc Rx, khách trả hàng, trả hàng NCC.
5. **Kho & Cảnh báo:** Tồn kho theo lô, kiểm kê, xuất hủy, cảnh báo cận hạn / hết hạn / dưới định mức tồn.
6. **Báo cáo & Thống kê:** Doanh thu, lợi nhuận gộp, Nhập–Xuất–Tồn, công nợ NCC, hàng hủy.

## 4. Quy tắc nghiệp vụ chính (BR01–BR16)
- **BR01:** Mã thuốc, tên đăng nhập, SĐT khách hàng (khi khác `NULL`), MST NCC không trùng lặp.
- **BR02:** Mỗi thuốc có 01 đơn vị tính cơ bản (nhỏ nhất để quản lý tồn); hệ số quy đổi ≥ 1.
- **BR03:** Không xóa cứng dữ liệu đã phát sinh giao dịch (chỉ chuyển `IsActive = 0`).
- **BR04:** Khi nhập kho, `ManufactureDate < ExpiryDate`.
- **BR05:** Mọi số lượng, đơn giá nhập/bán đều dương (`> 0`).
- **BR06:** Mọi tồn kho đều gắn với một lô thuốc cụ thể (`BatchNumber`, `ExpiryDate`).
- **BR07:** Phiếu đã xác nhận/duyệt không được sửa trực tiếp; điều chỉnh qua phiếu nghiệp vụ tương ứng.
- **BR08:** Không bán âm kho (`QuantityOnHand >= 0`).
- **BR09:** Chặn bán lô đã hết hạn hoặc bị khóa/đã hủy.
- **BR10:** Ưu tiên xuất bán theo nguyên tắc **FEFO**.
- **BR11:** Lưu vết giá bán và giá vốn tại thời điểm giao dịch (`UnitPrice`, `UnitCostSnapshot`).
- **BR12:** Hóa đơn có thuốc kê đơn (Rx) cần ghi nhận thông tin bác sĩ/cơ sở y tế/mã đơn tham chiếu.
- **BR13:** Số lượng khách trả không vượt quá số lượng đã mua ở dòng hóa đơn gốc.
- **BR14:** Chỉ Quản lý mới được duyệt phiếu kiểm kê, xuất hủy và trả NCC (`ApprovedByID NOT NULL`).
- **BR15:** Tổng tiền thanh toán NCC không vượt quá tổng giá trị phiếu nhập (`PaidAmount <= TotalAmount`).
- **BR16:** Mọi thao tác cập nhật nhiều bảng phải chạy trong `TRANSACTION`.
