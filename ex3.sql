-- 1. Khởi tạo và kích hoạt cơ sở dữ liệu
CREATE DATABASE IF NOT EXISTS tsubasa_session11;
USE tsubasa_session11;

-- =========================================================================
-- PHẦN 1: DỌN SẠCH VÀ KHỞI TẠO CẤU TRÚC BẢNG DỮ LIỆU
-- =========================================================================
-- Xóa bảng con trước để tránh lỗi ràng buộc khóa ngoại (Error 3730)
DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS accounts;

-- Tạo bảng accounts lưu trữ tài khoản ngân hàng
CREATE TABLE accounts (
    account_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_name VARCHAR(100) NOT NULL,
    balance DECIMAL(15, 2) NOT NULL DEFAULT 0.00
);

-- Tạo bảng transactions lưu vết nhật ký biến động số dư
CREATE TABLE transactions (
    transaction_id INT AUTO_INCREMENT PRIMARY KEY,
    account_id INT NOT NULL,
    amount DECIMAL(15, 2) NOT NULL,
    log_message VARCHAR(255) NOT NULL,
    transaction_date DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (account_id) REFERENCES accounts(account_id) ON DELETE CASCADE
);

-- =========================================================================
-- PHẦN 2: NẠP SẴN BỘ DỮ LIỆU MẪU ĐỂ LÀM KỊCH BẢN KIỂM THỬ
-- =========================================================================
INSERT INTO accounts (customer_name, balance) VALUES 
('Nguyễn Văn Mão', 30000.00),     -- account_id = 1
('Nguyễn Văn An', 300000.00),     -- account_id = 2
('Nguyễn Văn Tam', 2000000.00),   -- account_id = 3 (Tài khoản dùng để test nạp tiền)
('Nguyễn Văn Tứ', 0.00),
('Nguyễn Văn Ngũ', 3000000.00),
('Nguyễn Văn Tèo', 4000000.00),
('Nguyễn Văn Tý', 6000000.00),
('Nguyễn Văn Sửu', 7000000.00),
('Nguyễn Văn Tỵ', 8000000.00),
('Nguyễn Văn Dần', 9000000.00);

-- =========================================================================
-- PHẦN 3: TẠO STORED PROCEDURE DEPOSIT_WITH_LOGGING
-- =========================================================================
DROP PROCEDURE IF EXISTS deposit_with_logging;
DELIMITER //

CREATE PROCEDURE deposit_with_logging(
    IN p_account_id INT,
    IN p_amount DECIMAL(15, 2)
)
BEGIN
    -- Lưới bảo hiểm: Tự động hoàn tác dữ liệu khi có lỗi hệ thống phát sinh bất kỳ
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SELECT 'Đã xảy ra lỗi hệ thống! Giao dịch bị hủy và hoàn tác hoàn toàn.' AS status;
    END;

    -- Thiết lập phiên giao dịch an toàn (All-or-Nothing)
    START TRANSACTION;

        -- Thao tác 1: Cập nhật cộng thêm tiền vào tài khoản chỉ định
        UPDATE accounts 
        SET balance = balance + p_amount 
        WHERE account_id = p_account_id;

        -- Thao tác 2: Ghi vết lịch sử biến động số dư vào bảng nhật ký
        INSERT INTO transactions(account_id, amount, log_message)
        VALUES (p_account_id, p_amount, 'Nạp tiền vào tài khoản');
        
    -- Nếu cả hai thao tác thành công tốt đẹp -> Ghi dữ liệu vĩnh viễn vào đĩa cứng
    COMMIT;
    
    SELECT 'Nạp tiền và ghi log thành công!' AS status;

END //

DELIMITER ;

-- =========================================================================
-- PHẦN 4: THỰC THI KỊCH BẢN KIỂM THỬ THỰC TẾ
-- =========================================================================

-- Kịch bản A: Gọi nạp tiền HỢP LỆ cho tài khoản ID = 3 (Thành công 100%)
-- Kết quả trả về: "Nạp tiền và ghi log thành công!"
CALL deposit_with_logging(3, 1000000.00);


-- Kịch bản B: Gọi nạp tiền KHÔNG HỢP LỆ cho tài khoản ID = 99 (Không tồn tại)
-- Kết quả trả về: Kích hoạt Handler lỗi hệ thống và ROLLBACK tiền ngay lập tức
-- Gợi ý: Bạn nên bôi đen chạy riêng dòng này để kiểm tra tính năng bắt lỗi tự động.
-- CALL deposit_with_logging(99, 500000.00);


-- =========================================================================
-- PHẦN 5: LỆNH XUẤT CÁC BẢNG KIỂM TRA DỮ LIỆU CUỐI CÙNG
-- =========================================================================
-- 1. Xem bảng tài khoản (Khách hàng Nguyễn Văn Tam đã tăng từ 2 triệu lên 3 triệu)
SELECT account_id, customer_name, balance FROM accounts WHERE account_id = 3;

-- 2. Xem bảng lịch sử giao dịch (Đã xuất hiện 1 dòng log nạp tiền của tài khoản 3)
SELECT transaction_id, account_id, amount, log_message, transaction_date FROM transactions;
