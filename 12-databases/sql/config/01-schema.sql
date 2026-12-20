-- Student table used in the SQL basics guide (MySQL/MariaDB).
DROP TABLE IF EXISTS student;

CREATE TABLE student (
  student_id INT AUTO_INCREMENT,
  name VARCHAR(20) NOT NULL,
  major VARCHAR(20) DEFAULT ('not decided'),
  gpa DECIMAL(4,2),
  PRIMARY KEY (student_id)
);
