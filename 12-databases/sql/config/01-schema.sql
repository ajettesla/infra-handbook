-- Create once in an empty practice database. Never remove an existing table.
CREATE TABLE student (
  student_id INT AUTO_INCREMENT,
  name VARCHAR(20) NOT NULL,
  major VARCHAR(20) DEFAULT 'not decided',
  gpa DECIMAL(4,2),
  PRIMARY KEY (student_id),
  CONSTRAINT chk_student_gpa CHECK (gpa BETWEEN 0 AND 10)
) ENGINE=InnoDB;
