-- Kích hoạt cơ sở dữ liệu bài tập
USE tsubasa_session11;

-- =========================================================================
-- PHẦN 1: KHỞI TẠO CẤU TRÚC BẢNG DỮ LIỆU SẠCH (ĐỒNG BỘ BÀI TRƯỚC)
-- =========================================================================
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS products;

-- Khởi tạo bảng products
CREATE TABLE products (
    id INT AUTO_INCREMENT PRIMARY KEY,
    product_name VARCHAR(100) NOT NULL,
    price DECIMAL(10, 2) NOT NULL CHECK (price > 0),
    stock INT NOT NULL CHECK (stock >= 0)
);

-- Khởi tạo bảng orders (Đã tích hợp sẵn cột status theo yêu cầu nghiệp vụ mới)
CREATE TABLE orders (
    id INT AUTO_INCREMENT PRIMARY KEY,
    product_id INT NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    total_price DECIMAL(10, 2) NOT NULL CHECK (total_price > 0),
    order_date DATETIME DEFAULT CURRENT_TIMESTAMP,
    status VARCHAR(20) DEFAULT 'Completed', -- Thêm cấu trúc status mặc định
    FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE
);

-- Nạp lại sản phẩm mẫu: Laptop Gaming với tồn kho 10 chiếc
INSERT INTO products (product_name, price, stock) 
VALUES ('Laptop Gaming', 20000000.00, 10);


-- =========================================================================
-- PHẦN 2: ĐỒNG BỘ LẠI PROCEDURE ĐẶT HÀNG (PLACE_ORDER) ĐỂ PHỤC VỤ KIỂM THỬ
-- =========================================================================
DROP PROCEDURE IF EXISTS place_order;
DELIMITER //
CREATE PROCEDURE place_order(IN p_product_id INT, IN p_quantity INT)
BEGIN
    DECLARE v_stock INT; DECLARE v_price DECIMAL(10, 2);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; SELECT 'Lỗi hệ thống đặt hàng!' AS message; END;
    START TRANSACTION;
    SELECT stock, price INTO v_stock, v_price FROM products WHERE id = p_product_id FOR UPDATE;
    IF v_stock >= p_quantity THEN
        UPDATE products SET stock = stock - p_quantity WHERE id = p_product_id;
        INSERT INTO orders (product_id, quantity, total_price, status) VALUES (p_product_id, p_quantity, v_price * p_quantity, 'Completed');
        COMMIT;
    ELSE ROLLBACK; END IF;
END //
DELIMITER ;


-- =========================================================================
-- PHẦN 3: KHỞI TẠO STORED PROCEDURE HỦY ĐƠN HÀNG (CANCEL_ORDER)
-- =========================================================================
DROP PROCEDURE IF EXISTS cancel_order;

DELIMITER //

CREATE PROCEDURE cancel_order(
    IN p_order_id INT
)
BEGIN
    -- Khai báo biến lưu trữ thông tin đơn hàng cần hủy
    DECLARE v_product_id INT;
    DECLARE v_quantity INT;
    DECLARE v_current_status VARCHAR(20);

    -- Lưới bảo hiểm: Hủy bỏ và hoàn tác nếu phát sinh lỗi runtime bất ngờ
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SELECT 'Lỗi hệ thống! Đã rollback hoàn tác dữ liệu.' AS message;
    END;

    -- Bắt đầu phiên giao dịch đảo ngược (Reverse Transaction)
    START TRANSACTION;

    -- 1. Đọc thông tin đơn hàng và khóa dòng để tránh tranh chấp (Locking)
    SELECT product_id, quantity, status 
    INTO v_product_id, v_quantity, v_current_status
    FROM orders 
    WHERE id = p_order_id 
    FOR UPDATE;

    -- 2. Logic kiểm tra điều kiện rẽ nhánh đơn hàng
    IF v_product_id IS NULL THEN
        -- Tình huống lỗi: Đơn hàng không tồn tại trên hệ thống
        ROLLBACK;
        SELECT 'Đơn hàng không tồn tại!' AS message;
        
    ELSEIF v_current_status = 'Cancelled' THEN
        -- Tình huống lỗi: Đơn hàng này đã được xử lý hủy trước đó rồi
        ROLLBACK;
        SELECT 'Đơn hàng này đã bị hủy trước đó!' AS message;
        
    ELSE
        -- Tình huống hợp lệ: Tiến hành quy trình đảo ngược dữ liệu
        
        -- Bước A: Cập nhật chuyển trạng thái đơn hàng thành 'Cancelled'
        UPDATE orders 
        SET status = 'Cancelled' 
        WHERE id = p_order_id;

        -- Bước B: Hoàn trả số lượng hàng đã mua cộng ngược lại vào kho products
        UPDATE products 
        SET stock = stock + v_quantity 
        WHERE id = v_product_id;

        -- Bước C: Chốt giao dịch, ghi nhận dữ liệu chính thức
        COMMIT;
        SELECT 'Hủy đơn hàng thành công! Đã hoàn tồn kho.' AS message;
        
    END IF;

END //

DELIMITER ;


-- =========================================================================
-- PHẦN 4: KỊCH BẢN KIỂM THỬ ĐẢO NGƯỢC NGHIỆP VỤ (TEST CASES)
-- =========================================================================

-- BƯỚC 1: Khởi tạo tình huống - Đặt mua 3 chiếc Laptop Gaming
-- Kho ban đầu: 10 -> Sau khi mua: Kho còn 7. Mã đơn hàng sinh ra sẽ là ID = 1.
CALL place_order(1, 3); 

-- Kiểm tra trạng thái đơn hàng và kho hàng TRƯỚC khi hủy
-- Mong đợi: Đơn hàng ID = 1 trạng thái 'Completed' | Kho hàng stock = 7
SELECT * FROM orders WHERE id = 1;
SELECT * FROM products WHERE id = 1;


-- BƯỚC 2: Gọi thủ tục hủy đơn hàng vừa tạo (ID = 1)
-- Hệ thống sẽ in ra thông báo: "Hủy đơn hàng thành công! Đã hoàn tồn kho."
CALL cancel_order(1);


-- BƯỚC 3: Kiểm tra trạng thái dữ liệu SAU khi hủy đơn thành công
-- Mong đợi: Trạng thái đơn hàng đổi sang 'Cancelled'
SELECT * FROM orders WHERE id = 1;

-- Mong đợi: Kho hàng Laptop được cộng trả 3 chiếc, khôi phục về lại bằng 10
SELECT * FROM products WHERE id = 1;


-- BƯỚC 4: Thử nghiệm gọi hủy lại chính đơn hàng ID = 1 lần nữa (Kiểm tra chặn lỗi)
-- Mong đợi: Hệ thống bảo vệ chặn lại và báo "Đơn hàng này đã bị hủy trước đó!"
CALL cancel_order(1);
