/* =====================================================================
   05_security.sql : least-privilege database role for the API
   The API service account is added to oems_app_role (see docs/02-TRD.md).
   Key idea: the application can READ everything it needs and can write
   master data directly, but it can NOT directly write questions, exam
   questions, attempts or answers. Those go ONLY through stored procedures
   (ownership chaining lets the procedures write; the caller cannot).
   ===================================================================== */
USE OEMS_DB;
GO
CREATE ROLE oems_app_role;
GO
GRANT SELECT  ON SCHEMA::dbo TO oems_app_role;
GRANT EXECUTE ON SCHEMA::dbo TO oems_app_role;

-- master data the API may maintain directly (admin CRUD, registration, exam header)
GRANT INSERT, UPDATE, DELETE ON dbo.Admin   TO oems_app_role;
GRANT INSERT, UPDATE, DELETE ON dbo.Subject TO oems_app_role;
GRANT INSERT, UPDATE, DELETE ON dbo.Teacher TO oems_app_role;
GRANT INSERT, UPDATE, DELETE ON dbo.Student TO oems_app_role;
GRANT INSERT, UPDATE, DELETE ON dbo.Exam    TO oems_app_role;

-- procedure-only tables: no direct DML for the application
DENY INSERT, UPDATE, DELETE ON dbo.Question       TO oems_app_role;
DENY INSERT, UPDATE, DELETE ON dbo.AnswerOption   TO oems_app_role;
DENY INSERT, UPDATE, DELETE ON dbo.ExamQuestion   TO oems_app_role;
DENY INSERT, UPDATE, DELETE ON dbo.ExamAttempt    TO oems_app_role;
DENY INSERT, UPDATE, DELETE ON dbo.StudentAnswer  TO oems_app_role;
GO

-- login-less user used by 99_queries_demo.sql to PROVE the restrictions above
CREATE USER oems_demo_app WITHOUT LOGIN;
ALTER ROLE oems_app_role ADD MEMBER oems_demo_app;
GO
