DROP DATABASE IF EXISTS library_db;
CREATE DATABASE library_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE library_db;

DROP TABLE IF EXISTS books;
CREATE TABLE books (
  id INT AUTO_INCREMENT PRIMARY KEY,
  title VARCHAR(255) NOT NULL,
  author VARCHAR(200),
  publisher VARCHAR(200),
  isbn VARCHAR(30) UNIQUE,
  published_year YEAR NULL,
  copies_total INT NOT NULL DEFAULT 1,
  copies_available INT NOT NULL DEFAULT 1,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP TABLE IF EXISTS members;
CREATE TABLE members (
  id INT AUTO_INCREMENT PRIMARY KEY,
  full_name VARCHAR(200) NOT NULL,
  email VARCHAR(150) UNIQUE,
  phone VARCHAR(30),
  address TEXT,
  joined_date DATE DEFAULT (CURRENT_DATE),
  is_active TINYINT(1) DEFAULT 1,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP TABLE IF EXISTS loans;
CREATE TABLE loans (
  id INT AUTO_INCREMENT PRIMARY KEY,
  book_id INT NOT NULL,
  member_id INT NOT NULL,
  borrow_date DATE NOT NULL DEFAULT (CURRENT_DATE),
  due_date DATE NOT NULL,
  return_date DATE NULL,
  status ENUM('BORROWED','RETURNED','LATE') NOT NULL DEFAULT 'BORROWED',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_loans_book FOREIGN KEY (book_id) REFERENCES books(id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_loans_member FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE INDEX idx_books_title ON books(title);
CREATE INDEX idx_members_name ON members(full_name);
CREATE INDEX idx_loans_status ON loans(status);
CREATE INDEX idx_loans_due ON loans(due_date);

INSERT INTO books (title, author, publisher, isbn, published_year, copies_total, copies_available)
VALUES
('Head First Java', 'Kathy Sierra, Bert Bates', 'O''Reilly', '9780596009205', 2005, 3, 3),
('Effective Java', 'Joshua Bloch', 'Addison-Wesley', '9780134685991', 2018, 2, 2),
('Clean Code', 'Robert C. Martin', 'Prentice Hall', '9780132350884', 2008, 2, 2),
('Introduction to Algorithms', 'Cormen, Leiserson, Rivest, Stein', 'MIT Press', '9780262033848', 2009, 1, 1),
('Java: A Beginner''s Guide', 'Herbert Schildt', 'McGraw-Hill', '9781260440218', 2018, 2, 2);

INSERT INTO members (full_name, email, phone, address, joined_date)
VALUES
('Ritik Kumar','ritik@example.com','+91-7000000001','Patna, Bihar', '2025-11-22'),
('Ananya Kumari','ananya@example.com','+91-7000000002','Patna, Bihar', '2025-10-01'),
('Suresh Singh','suresh@example.com','+91-7000000003','Gaya, Bihar', '2025-09-15'),
('Megha Sharma','megha@example.com','+91-7000000004','Begusarai, Bihar', '2025-08-10');

INSERT INTO loans (book_id, member_id, borrow_date, due_date, status)
VALUES (1, 1, CURDATE(), DATE_ADD(CURDATE(), INTERVAL 14 DAY), 'BORROWED');

UPDATE books SET copies_available = copies_available - 1 WHERE id = 1;

DROP PROCEDURE IF EXISTS sp_borrow_book;
DELIMITER $$
CREATE PROCEDURE sp_borrow_book(
  IN p_book_id INT,
  IN p_member_id INT,
  IN p_days INT
)
BEGIN
  DECLARE v_available INT DEFAULT 0;
  DECLARE v_due DATE;
  SELECT copies_available INTO v_available FROM books WHERE id = p_book_id FOR UPDATE;
  IF v_available IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Book not found';
  ELSEIF v_available <= 0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No copies available';
  ELSE
    SET v_due = DATE_ADD(CURDATE(), INTERVAL p_days DAY);
    INSERT INTO loans (book_id, member_id, borrow_date, due_date, status)
      VALUES (p_book_id, p_member_id, CURDATE(), v_due, 'BORROWED');
    UPDATE books SET copies_available = copies_available - 1 WHERE id = p_book_id;
  END IF;
END $$
DELIMITER ;

DROP PROCEDURE IF EXISTS sp_return_book;
DELIMITER $$
CREATE PROCEDURE sp_return_book(
  IN p_loan_id INT
)
BEGIN
  DECLARE v_book_id INT;
  DECLARE v_returned_date DATE;
  SELECT book_id, return_date INTO v_book_id, v_returned_date FROM loans WHERE id = p_loan_id FOR UPDATE;
  IF v_book_id IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Loan record not found';
  ELSEIF v_returned_date IS NOT NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Book already returned';
  ELSE
    SET v_returned_date = CURDATE();
    UPDATE loans SET return_date = v_returned_date,
                     status = CASE WHEN v_returned_date > due_date THEN 'LATE' ELSE 'RETURNED' END
      WHERE id = p_loan_id;
    UPDATE books SET copies_available = copies_available + 1 WHERE id = v_book_id;
  END IF;
END $$
DELIMITER ;
