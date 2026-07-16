-- Tạo mới database và chỉ định sử dụng
CREATE DATABASE IF NOT EXISTS tsubasa_session11;
USE tsubasa_session11;

-- 1. Xóa bảng cũ nếu có và tạo lại cấu trúc bảng accounts
DROP TABLE IF EXISTS accounts;
CREATE TABLE accounts (
    account_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_name VARCHAR(100) NOT NULL,
    balance DECIMAL(15, 2) NOT NULL DEFAULT 0.00 -- Số dư tài khoản
);

-- 2. Thêm đúng 10 tài khoản mẫu vào hệ thống ngân hàng
INSERT INTO accounts (customer_name, balance) VALUES 
('Nguyễn Văn Mão', 30000.00),
('Nguyễn Văn An', 0.00),
('Nguyễn Văn Tam', 2000000.00),
('Nguyễn Văn Tứ', 0.00),
('Nguyễn Văn Ngũ', 3000000.00),
('Nguyễn Văn Tèo', 4000000.00),
('Nguyễn Văn Tý', 6000000.00),
('Nguyễn Văn Sửu', 7000000.00),
('Nguyễn Văn Tỵ', 8000000.00),
('Nguyễn Văn Dần', 9000000.00);


-- =========================================================================
-- KIỂM TRA & THỰC HIỆN GIAO DỊCH GỬI TIỀN (TRANSACTION)
-- =========================================================================

-- Bước 1: Kiểm tra số dư TRƯỚC khi gửi tiền của tài khoản số 1
-- Mong đợi số dư ban đầu: 30,000.00
SELECT * FROM accounts WHERE account_id = 1;


-- Bước 2: Bắt đầu tiến trình giao dịch ngân hàng an toàn
START TRANSACTION;

    -- Bước 3: Thực hiện cộng thêm 1.000.000 VNĐ vào tài khoản số 1
    UPDATE accounts 
    SET balance = balance + 1000000.00 
    WHERE account_id = 1;

-- Bước 4: Xác nhận lưu mọi thay đổi dữ liệu vào đĩa cứng (Thành công)
COMMIT;


-- Bước 5: Kiểm tra số dư SAU khi gửi tiền của tài khoản số 1
-- Mong đợi số dư mới sau khi cộng: 1,030,000.00
SELECT * FROM accounts WHERE account_id = 1;
