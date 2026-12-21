INSERT INTO student (name, major, gpa)
VALUES ('ajet', 'Physics', 10);

INSERT INTO student (name, major, gpa)
VALUES ('ajet', 'Biology', 8.8);

INSERT INTO student (name, major, gpa)
VALUES ('ajet', 'Chemistry', 9);

INSERT INTO student (name, major, gpa)
VALUES ('winner', 'Biology', 8.6);

INSERT INTO student (name, major, gpa)
VALUES ('winner', 'Chemistry', 8.8);

INSERT INTO student (name, major, gpa)
VALUES ('winner', 'Physics', 8.9);

INSERT INTO student (name, major, gpa)
VALUES ('winner', 'English', 9);

INSERT INTO student (name, major, gpa)
VALUES ('winner', 'Telugu', 10);

UPDATE student
SET major = 'phy'
WHERE major = 'Physics';
