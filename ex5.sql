-- Kích hoạt cơ sở dữ liệu bài tập
USE tsubasa_session11;

-- =========================================================================
-- PHẦN 1: DỌN SẠCH VÀ KHỞI TẠO CẤU TRÚC BẢNG DỮ LIỆU GỐC
-- =========================================================================
-- Xóa bảng con trước để tránh lỗi xung đột liên kết khóa ngoại (Error 3730)
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS products;

-- Tạo bảng products lưu trữ thông tin và tồn kho sản phẩm
CREATE TABLE products (
    id INT AUTO_INCREMENT PRIMARY KEY,
    product_name VARCHAR(100) NOT NULL,
    price DECIMAL(10, 2) NOT NULL CHECK (price > 0),
    stock INT NOT NULL CHECK (stock >= 0)
);

-- Tạo bảng orders lưu trữ thông tin chi tiết các đơn đặt hàng
CREATE TABLE orders (
    id INT AUTO_INCREMENT PRIMARY KEY,
    product_id INT NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    total_price DECIMAL(10, 2) NOT NULL CHECK (total_price > 0),
    order_date DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE
);

-- Thêm sản phẩm mẫu ban đầu: Laptop Gaming với tồn kho 10 chiếc
INSERT INTO products (product_name, price, stock) 
VALUES ('Laptop Gaming', 20000000.00, 10);


-- =========================================================================
-- PHẦN 2: KHỞI TẠO STORED PROCEDURE PLACE_ORDER
-- =========================================================================
DROP PROCEDURE IF EXISTS place_order;

DELIMITER //

CREATE PROCEDURE place_order(
    IN p_product_id INT,
    IN p_quantity INT
)
BEGIN
    -- Khai báo các biến cục bộ để lưu trữ tạm thời thông tin sản phẩm
    DECLARE v_stock INT;
    DECLARE v_price DECIMAL(10, 2);

    -- LƯỚI BẢO HIỂM LỖI HỆ THỐNG:
    -- Nếu gặp bất kỳ lỗi xung đột SQL nào (SQLEXCEPTION) -> Tự động hoàn tác Rollback lập tức
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SELECT 'Lỗi hệ thống bất ngờ! Tiến trình đặt hàng đã được rollback hoàn toàn.' AS message;
    END;

    -- Bắt đầu phiên giao dịch an toàn bảo mật (Atomicity - All-or-Nothing)
    START TRANSACTION;

    -- 1. Đọc dữ liệu giá và tồn kho thực tế (Sử dụng FOR UPDATE để khóa dòng, chống tranh chấp hàng)
    SELECT stock, price INTO v_stock, v_price
    FROM products 
    WHERE id = p_product_id 
    FOR UPDATE;

    -- 2. Logic điều kiện kiểm tra rẽ nhánh số lượng kho
    IF v_stock IS NULL THEN
        -- Tình huống lỗi: Sản phẩm không tồn tại trên hệ thống
        ROLLBACK;
        SELECT 'Đặt hàng thất bại: Sản phẩm không tồn tại trên hệ thống!' AS message;

    ELSEIF v_stock >= p_quantity THEN
        -- Tình huống tốt: Kho đủ hàng -> Tiến hành xử lý chuỗi hành động song song
        
        -- Bước A: Cập nhật trừ bớt số lượng hàng trong kho của bảng products
        UPDATE products 
        SET stock = stock - p_quantity 
        WHERE id = p_product_id;

        -- Bước B: Khởi tạo bản ghi hóa đơn mới trong bảng orders (Tự tính tổng tiền)
        INSERT INTO orders (product_id, quantity, total_price)
        VALUES (p_product_id, p_quantity, v_price * p_quantity);

        -- Bước C: Chốt phiên giao dịch, lưu vĩnh viễn dữ liệu thay đổi vào đĩa cứng
        COMMIT;
        SELECT 'Đặt hàng thành công!' AS message;
        
    ELSE
        -- Tình huống lỗi: Khách mua vượt quá số lượng hàng hiện có trong kho
        ROLLBACK;
        SELECT 'Đặt hàng thất bại: Kho không đủ hàng!' AS message;
    END IF;

END //

DELIMITER ;


-- =========================================================================
-- PHẦN 3: KỊCH BẢN KIỂM THỬ HỆ THỐNG THƯƠNG MẠI ĐIỆN TỬ
-- =========================================================================

-- [Bước Khảo Sát Đầu]: Kiểm tra trạng thái dữ liệu trước khi mua
-- Mong đợi: Laptop Gaming có số kho bằng 10 | Bảng orders trống rỗng.
SELECT * FROM products;
SELECT * FROM orders;


-- [TEST CASSE 1 - HỢP LỆ]: Khách mua 2 chiếc Laptop Gaming (2 <= 10)
-- Kết quả mong đợi: Hệ thống báo "Đặt hàng thành công!". Kho giảm từ 10 xuống 8. Orders có 1 dòng.
CALL place_order(1, 2);


-- [TEST CASE 2 - VƯỢT KHO]: Khách cố tình mua thêm 20 chiếc Laptop (Trong khi kho chỉ còn 8)
-- Kết quả mong đợi: Hệ thống chặn lại báo "Đặt hàng thất bại: Kho không đủ hàng!". Kho giữ nguyên bằng 8.
-- Gợi ý: Bạn nên bôi đen chạy riêng dòng lệnh CALL dưới đây để kiểm tra thông báo.
CALL place_order(1, 20);


-- =========================================================================
-- PHẦN 4: LỆNH XUẤT CÁC BẢNG KIỂM TRA DỮ LIỆU CUỐI CÙNG
-- =========================================================================
-- 1. Xem bảng kho sản phẩm hiện tại (Mong đợi: stock phải chính xác bằng 8)
SELECT id, product_name, price, stock FROM products;

-- 2. Xem bảng đơn hàng (Mong đợi: Chỉ xuất hiện duy nhất 1 hóa đơn mua 2 chiếc giá 40.000.000)
SELECT id, product_id, quantity, total_price, order_date FROM orders;
