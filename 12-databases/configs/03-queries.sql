SELECT student.name, student.gpa
FROM student
ORDER BY name, gpa DESC;

SELECT *
FROM student
WHERE major = 'phy';

SELECT *
FROM student
WHERE name IN ('winner', 'ajet');
