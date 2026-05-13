CREATE DATABASE ss16_miniproject;
USE ss16_miniproject;
-- bảng khách hàng
CREATE TABLE customers (
	customer_id INT PRIMARY KEY AUTO_INCREMENT,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);
-- bảng sản phẩm
CREATE TABLE products (
	product_id INT PRIMARY KEY AUTO_INCREMENT,
    product_name VARCHAR(150) NOT NULL,
    price DECIMAL(10,2) CHECK (price >= 0),
    stock_quantity INT DEFAULT 0
);
-- bảng đơn hàng
CREATE TABLE orders (
	order_id INT PRIMARY KEY AUTO_INCREMENT,
    customer_id INT NOT NULL,
    total_amount DECIMAL(10,2) DEFAULT 0,
    order_date DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);
-- bảng chi tiết 
CREATE TABLE order_details (
	detail_id INT PRIMARY KEY AUTO_INCREMENT,
    order_id INT NOT NULL,
    product_id INT NOT NULL,
    quantity INT CHECK (quantity > 0),
    sub_total DECIMAL(10,2) NOT NULL,
    UNIQUE(order_id, product_id),
    FOREIGN KEY (order_id) REFERENCES orders(order_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

-- thêm dữ liệu
-- bảng khách hàng 
INSERT INTO customers (full_name, email, password) VALUES
('Nguyen Van An', 'an@gmail.com', '123456'),
('Tran Thi Bich', 'bich@gmail.com', '123456'),
('Le Hoang Nam', 'nam@gmail.com', '123456'),
('Pham Minh Tuan', 'tuan@gmail.com', '123456');
-- bảng sản phẩm
INSERT INTO products (product_name, price, stock_quantity) VALUES
('Laptop Dell Inspiron', 1500.00, 10),
('Iphone 15 Pro', 1200.00, 15),
('Tai nghe Sony', 200.00, 30),
('Ban phim cơ', 80.00, 50),
('Chuột gaming', 60.00, 40);
-- bảng đặt hàng 
INSERT INTO orders (customer_id, total_amount) VALUES
(1, 1700.00),
(2, 1200.00),
(3, 260.00),
(1, 140.00);
-- bảng chi tiết 
INSERT INTO order_details (order_id, product_id, quantity, sub_total)
VALUES 
(1, 1, 1, 1500.00),
(1, 3, 1, 200.00),
(2, 2, 1, 1200.00),
(3, 4, 1, 80.00),
(3, 5, 2, 120.00);

-- F01: Trích xuất dữ liệu an toàn (Hiển thị danh sách khách hàng (customer_id, full_name, email). Tuyệt đối không lấy cột password để đảm bảo an toàn.)
CREATE VIEW view_customer_info 
AS 
SELECT customer_id, full_name, email
FROM customers;
-- test
SELECT * FROM view_customer_info;
-- F02: Tối ưu hiệu năng tìm kiếm (Tối ưu hóa tốc độ tìm kiếm sản phẩm bằng từ khóa dài thay vì LIKE.) 
CREATE FULLTEXT INDEX idx_product_name
ON products(product_name);
DELIMITER $$
CREATE PROCEDURE search_product(IN p_product_name VARCHAR(150))
BEGIN
	SELECT * 
    FROM products 
    WHERE MATCH(product_name)
    AGAINST(p_product_name);
END $$
DELIMITER ;
-- test 
SELECT * FROM products;
CALL search_product('Laptop Dell Inspiron');
-- F03: Đăng ký khách hàng mới(Kiểm tra sự tồn tại của email. Nếu trùng chặn bằng SIGNAL SQLSTATE, nếu hợp lệ thực hiện INSERT)
DELIMITER $$
CREATE PROCEDURE sp_register_customer(IN p_full_name VARCHAR(100), IN p_email VARCHAR(100), IN p_password VARCHAR(255))
BEGIN
	DECLARE v_email INT;
    start transaction;
	-- kiểm tra sự trùng email
    SELECT COUNT(*) INTO v_email
    FROM customers
    WHERE email = p_email;
    IF v_email > 0 THEN 
		ROLLBACK;
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'email đã tồn tại';
	ELSE
		INSERT INTO customers (full_name, email, password)
        VALUES 
        (p_full_name, p_email, p_password);
        COMMIT;
    END IF;
END $$
DELIMITER ;
-- test --
-- đăng ký hợp lệ
CALL sp_register_customer('Nguyễn Anh Tùng', 'Tunghlls01@gmail.com', '10032007');
SELECT * FROM customers;
-- đăng ký trùng email
CALL sp_register_customer('Nguyen Van Anh','an@gmail.com','123456');
-- F04 Tự động hóa quản lý tồn kho (Tự động trừ số lượng sản phẩm trong kho khi phát sinh đơn hàng chi tiết.)
DELIMITER $$
CREATE TRIGGER tg_after_order_detail_insert
AFTER INSERT 
ON order_details
FOR EACH ROW
BEGIN
	DECLARE v_stock_quantity INT;
	-- check xem hàng còn không 
    SELECT stock_quantity INTO v_stock_quantity FROM products WHERE product_id = NEW.product_id;
    IF v_stock_quantity < NEW.quantity THEN 
		SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Số lượng sản phẩm không đủ';
	ELSE
	UPDATE products 
    SET stock_quantity = stock_quantity - NEW.quantity
    WHERE product_id = NEW.product_id;
    END IF;
END $$
DELIMITER ;
-- test 
-- chuẩn
INSERT INTO order_details (order_id, product_id, quantity, sub_total)
VALUES 
(1,5,10, 120000);
SELECT * FROM products;
-- hơn số lương kho
INSERT INTO order_details (order_id, product_id, quantity, sub_total)
VALUES 
(1,2,100, 120000);
-- F05: Quản lý xóa khách hàng(Dọn dẹp dữ liệu tham chiếu từ dưới lên trên (order_details -> orders -> customers) với cơ chế bắt lỗi chặt chẽ.)
DELIMITER $$
CREATE PROCEDURE sp_delete_customer (IN u_customer_id INT)
BEGIN
	-- bắt lỗi
    DECLARE EXIT HANDLER FOR SQLEXCEPTION 
    BEGIN
		ROLLBACK;
    END;
    START TRANSACTION;
	-- xóa chi tiết
    DELETE FROM order_details
    WHERE order_id IN (
		SELECT order_id
        FROM orders
        WHERE customer_id = u_customer_id
    );
    -- xóa đặt hàng
    DELETE FROM orders
    WHERE customer_id = u_customer_id;
    -- xóa khách hàng
    DELETE FROM customers 
    WHERE customer_id = u_customer_id;
    COMMIT;
END $$
DELIMITER ;
