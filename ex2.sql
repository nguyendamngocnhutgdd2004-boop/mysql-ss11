-- Sử dụng lại database bài tập quản lý tài khoản ngân hàng
USE tsubasa_session11;

-- Cập nhật lại số dư tài khoản số 2 về đúng 300,000.00 để làm kịch bản test chuẩn
SET SQL_SAFE_UPDATES = 0;
UPDATE accounts SET balance = 300000.00 WHERE account_id = 2;
SET SQL_SAFE_UPDATES = 1;

-- =========================================================================
-- KHỞI TẠO STORED PROCEDURE WITHDRAW_MONEY
-- =========================================================================
-- Xóa procedure cũ nếu đã tồn tại để tránh lỗi trùng lặp cấu trúc khi chạy lại
DROP PROCEDURE IF EXISTS withdraw_money;

DELIMITER //

CREATE PROCEDURE withdraw_money(
    IN p_account_id INT, 
    IN p_amount DECIMAL(15,2)
)
BEGIN
    -- Khai báo biến để lưu số dư sau khi trừ
    DECLARE v_new_balance DECIMAL(15,2);
    DECLARE v_old_balance DECIMAL(15,2);

    -- Lấy số lượng số dư hiện tại trước khi trừ để làm dữ liệu thông báo khi Rollback
    SELECT balance INTO v_old_balance 
    FROM accounts 
    WHERE account_id = p_account_id;

    -- 1. Bắt đầu phiên giao dịch an toàn
    START TRANSACTION;

    -- 2. Thực hiện trừ tiền (Áp dụng chiến lược cứ trừ trước)
    UPDATE accounts 
    SET balance = balance - p_amount 
    WHERE account_id = p_account_id;

    -- 3. Lấy số dư mới nhất gán vào biến để kiểm tra điều kiện
    SELECT balance INTO v_new_balance 
    FROM accounts 
    WHERE account_id = p_account_id;

    -- 4. Logic kiểm tra điều kiện rẽ nhánh rủi ro tài khoản
    IF v_new_balance < 0 THEN
        -- Tình huống rủi ro: Số dư bị âm -> Hoàn tác lập tức, không lưu dữ liệu thay đổi
        ROLLBACK;
        SELECT CONCAT('Giao dịch thất bại! Số dư không đủ. Tài khoản vẫn còn: ', FORMAT(v_old_balance, 0), ' VNĐ') AS message;
    ELSE
        -- Tình huống tốt: Số dư hợp lệ (>= 0) -> Xác nhận ghi dữ liệu chính thức vào đĩa cứng
        COMMIT;
        SELECT CONCAT('Rút tiền thành công! Số dư mới là: ', FORMAT(v_new_balance, 0), ' VNĐ') AS message;
    END IF;

END //

DELIMITER ;


-- =========================================================================
-- KỊCH BẢN KIỂM THỬ TOÀN DIỆN (TEST CASES)
-- =========================================================================

-- [Trường hợp 1]: Rút vượt kho - Thử rút 500.000 VNĐ từ tài khoản đang có 300.000 VNĐ
-- Mong đợi: Giao dịch thất bại, thông báo số dư không đủ.
CALL withdraw_money(2, 500000);

-- Kiểm tra lại database (Kết quả mong đợi: Số dư tài khoản 2 vẫn được bảo toàn nguyên vẹn 300.000 VNĐ)
SELECT account_id, customer_name, balance FROM accounts WHERE account_id = 2;


-- [Trường hợp 2]: Rút hợp lệ - Thử rút 100.000 VNĐ từ tài khoản có 300.000 VNĐ
-- Mong đợi: Rút tiền thành công, thông báo số dư mới.
CALL withdraw_money(2, 100000);

-- Kiểm tra lại database (Kết quả mong đợi: Số dư bị trừ chính xác xuống còn 200.000 VNĐ)
SELECT account_id, customer_name, balance FROM accounts WHERE account_id = 2;
