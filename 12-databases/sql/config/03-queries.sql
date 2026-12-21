SELECT student.name, student.gpa
FROM student
ORDER BY name, gpa DESC, student_id;

SELECT *
FROM student
WHERE major = 'phy' ORDER BY student_id;

SELECT *
FROM student
WHERE name IN ('winner', 'ajet') ORDER BY student_id;
