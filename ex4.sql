-- Sử dụng cơ sở dữ liệu quản lý tài khoản ngân hàng
USE tsubasa_session11;

-- =========================================================================
-- PHẦN 1: CHUẨN BỊ VÀ ĐỒNG BỘ DỮ LIỆU BAN ĐẦU (Theo yêu cầu đề bài)
-- =========================================================================
-- Tắt tạm thời Safe Update để reset số dư tài khoản kiểm thử
SET SQL_SAFE_UPDATES = 0;

-- Reset Tài khoản A (ID = 4) về đúng 2.000.000 VNĐ
UPDATE accounts SET balance = 2000000.00 WHERE account_id = 4;

-- Reset Tài khoản B (ID = 5) về đúng 0 VNĐ
UPDATE accounts SET balance = 0.00 WHERE account_id = 5;

SET SQL_SAFE_UPDATES = 1;


-- =========================================================================
-- PHẦN 2: KHỞI TẠO STORED PROCEDURE TRANSFER_MONEY
-- =========================================================================
DROP PROCEDURE IF EXISTS transfer_money;

DELIMITER //

CREATE PROCEDURE transfer_money(
    IN p_sender_id INT,
    IN p_receiver_id INT,
    IN p_amount DECIMAL(15, 2)
)
BEGIN
    -- Khai báo biến để kiểm tra số dư người gửi
    DECLARE v_sender_balance DECIMAL(15, 2);
    DECLARE v_receiver_exists INT;

    -- KHỐI XỬ LÝ LỖI TỰ ĐỘNG:
    -- Nếu gặp bất kỳ lỗi SQL nào (SQLEXCEPTION) -> Tự động Rollback hoàn tác
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SELECT 'Giao dịch thất bại: Lỗi hệ thống SQL!' AS message;
    END;

    -- Bắt đầu phiên giao dịch an toàn (All-or-Nothing)
    START TRANSACTION;

    -- 1. Kiểm tra sự tồn tại của tài khoản người nhận
    SELECT COUNT(*) INTO v_receiver_exists FROM accounts WHERE account_id = p_receiver_id;

    -- 2. Kiểm tra số dư người gửi (Sử dụng "FOR UPDATE" để khóa dòng, tránh xung đột)
    SELECT balance INTO v_sender_balance 
    FROM accounts 
    WHERE account_id = p_sender_id 
    FOR UPDATE;

    -- 3. Logic điều kiện rẽ nhánh kiểm tra tài khoản
    IF v_receiver_exists = 0 THEN
        -- Tài khoản người nhận không tồn tại -> Hủy bỏ
        ROLLBACK;
        SELECT 'Giao dịch thất bại: Tài khoản người nhận không tồn tại!' AS message;
        
    ELSEIF v_sender_balance >= p_amount THEN
        -- Trường hợp đủ điều kiện: Tiến hành chuyển tiền
        
        -- Hành động A: Trừ tiền người gửi
        UPDATE accounts 
        SET balance = balance - p_amount 
        WHERE account_id = p_sender_id;

        -- Hành động B: Cộng tiền người nhận
        UPDATE accounts 
        SET balance = balance + p_amount 
        WHERE account_id = p_receiver_id;

        -- Xác nhận lưu mọi thay đổi chính thức vào hệ thống
        COMMIT;
        SELECT 'Chuyển tiền thành công!' AS message;
        
    ELSE
        -- Tiền người gửi không đủ -> Hủy bỏ giao dịch
        ROLLBACK;
        SELECT 'Giao dịch thất bại: Số dư không đủ!' AS message;
    END IF;

END //

DELIMITER ;


-- =========================================================================
-- PHẦN 3: KỊCH BẢN KIỂM THỬ HỆ THỐNG (TEST CASES)
-- =========================================================================

-- Bước A: Kiểm tra số dư của cả hai tài khoản TRƯỚC khi chuyển tiền
-- Kết quả mong đợi: ID 4 có 2,000,000.00 | ID 5 có 0.00
SELECT account_id, customer_name, balance FROM accounts WHERE account_id IN (4, 5);


-- Bước B: Thực hiện gọi thủ tục chuyển 300.000 VNĐ từ ID 4 sang ID 5
CALL transfer_money(4, 5, 300000.00);


-- Bước C: Kiểm tra kết quả số dư SAU khi chuyển tiền thành công
-- Kết quả mong đợi: ID 4 còn 1,700,000.00 | ID 5 nhận được 300,000.00
SELECT account_id, customer_name, balance FROM accounts WHERE account_id IN (4, 5);


-- -------------------------------------------------------------------------
-- KỊCH BẢN KIỂM TRA LỖI LOGIC (Gợi ý chạy test độc lập để kiểm chứng)
-- -------------------------------------------------------------------------
-- Thử chuyển vượt hạn mức (Chuyển 5.000.000 VNĐ từ ID 4 sang ID 5)
-- Mong đợi: Bị hệ thống chặn lại và báo "Giao dịch thất bại: Số dư không đủ!"
-- CALL transfer_money(4, 5, 5000000.00);
