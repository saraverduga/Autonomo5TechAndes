-- TechAndes | Unidad 3 | Ejecutar por bloques en SSMS, en una instancia de práctica.
-- Comenzar con ambos nombres de base disponibles. No repetir los bloques de creación.
-- 01 | Nodos
USE master;
GO
CREATE DATABASE Nodo_Sierra;
GO
CREATE DATABASE Nodo_Costa;
GO
SELECT name, state_desc FROM sys.databases
WHERE name IN ('Nodo_Sierra','Nodo_Costa');
GO
-- 02 | Fragmentos de la Sierra
USE Nodo_Sierra;
GO
CREATE TABLE dbo.Empleados_Operativos (
  ID INT PRIMARY KEY,
  Nombre NVARCHAR(80) NOT NULL,
  Cedula CHAR(10) NOT NULL UNIQUE,
  Region VARCHAR(10) NOT NULL CHECK (Region = 'Sierra')
);
CREATE TABLE dbo.Empleados_Confidenciales (
  ID INT PRIMARY KEY REFERENCES dbo.Empleados_Operativos(ID),
  Salario DECIMAL(10,2) NOT NULL CHECK (Salario > 0),
  HistorialMedico NVARCHAR(120) NOT NULL
);
INSERT INTO dbo.Empleados_Operativos VALUES
(101,N'Ana Pérez','0000000101','Sierra'),
(102,N'Luis Ortiz','0000000102','Sierra');
INSERT INTO dbo.Empleados_Confidenciales VALUES
(101,850,N'Sin novedades'),
(102,1000,N'Control anual');
SELECT * FROM dbo.Empleados_Operativos ORDER BY ID;
SELECT * FROM dbo.Empleados_Confidenciales ORDER BY ID;
GO
-- 03 | Fragmentos de la Costa
USE Nodo_Costa;
GO
CREATE TABLE dbo.Empleados_Operativos (
  ID INT PRIMARY KEY,
  Nombre NVARCHAR(80) NOT NULL,
  Cedula CHAR(10) NOT NULL UNIQUE,
  Region VARCHAR(10) NOT NULL CHECK (Region = 'Costa')
);
CREATE TABLE dbo.Empleados_Confidenciales (
  ID INT PRIMARY KEY REFERENCES dbo.Empleados_Operativos(ID),
  Salario DECIMAL(10,2) NOT NULL CHECK (Salario > 0),
  HistorialMedico NVARCHAR(120) NOT NULL
);
INSERT INTO dbo.Empleados_Operativos VALUES
(201,N'Lucía Vera','0000000201','Costa'),
(202,N'Diego Solís','0000000202','Costa');
INSERT INTO dbo.Empleados_Confidenciales VALUES
(201,950,N'Sin novedades'),
(202,1100,N'Control anual');
SELECT * FROM dbo.Empleados_Operativos ORDER BY ID;
SELECT * FROM dbo.Empleados_Confidenciales ORDER BY ID;
GO
-- 04 | Reconstrucción global
USE Nodo_Sierra;
GO
CREATE VIEW dbo.Vista_Global_Empleados AS
SELECT o.ID, o.Nombre, o.Cedula, o.Region,
       c.Salario, c.HistorialMedico
FROM Nodo_Sierra.dbo.Empleados_Operativos o
JOIN Nodo_Sierra.dbo.Empleados_Confidenciales c ON o.ID=c.ID
UNION ALL
SELECT o.ID, o.Nombre, o.Cedula, o.Region,
       c.Salario, c.HistorialMedico
FROM Nodo_Costa.dbo.Empleados_Operativos o
JOIN Nodo_Costa.dbo.Empleados_Confidenciales c ON o.ID=c.ID;
GO
SELECT * FROM Vista_Global_Empleados ORDER BY ID;
GO
-- 05 | Catálogos
USE Nodo_Costa;
GO
CREATE TABLE dbo.Departamentos (
  DeptoID INT PRIMARY KEY,
  NombreDepartamento NVARCHAR(80) NOT NULL
);
USE Nodo_Sierra;
GO
CREATE TABLE dbo.Departamentos (
  DeptoID INT PRIMARY KEY,
  NombreDepartamento NVARCHAR(80) NOT NULL
);
GO
-- 06 | Réplica síncrona
CREATE TRIGGER dbo.tr_ReplicarDepartamentos
ON dbo.Departamentos
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
  SET NOCOUNT ON;
  DELETE destino
  FROM Nodo_Costa.dbo.Departamentos destino
  JOIN deleted d ON destino.DeptoID=d.DeptoID;
  INSERT INTO Nodo_Costa.dbo.Departamentos
         (DeptoID, NombreDepartamento)
  SELECT DeptoID, NombreDepartamento FROM inserted;
END;
GO
SELECT name, is_disabled FROM sys.triggers
WHERE name='tr_ReplicarDepartamentos';
GO
-- 07 | Pruebas del catálogo
USE Nodo_Sierra;
GO
INSERT INTO dbo.Departamentos VALUES
(1,N'Ventas'),(2,N'Sistemas'),(3,N'Compras');
SELECT 'Sierra' AS Nodo, * FROM Nodo_Sierra.dbo.Departamentos
UNION ALL
SELECT 'Costa', * FROM Nodo_Costa.dbo.Departamentos
ORDER BY DeptoID, Nodo;
GO
UPDATE dbo.Departamentos SET NombreDepartamento=N'Tecnología'
WHERE DeptoID=2;
SELECT 'Sierra' AS Nodo, * FROM Nodo_Sierra.dbo.Departamentos
UNION ALL
SELECT 'Costa', * FROM Nodo_Costa.dbo.Departamentos
ORDER BY DeptoID, Nodo;
GO
DELETE FROM dbo.Departamentos WHERE DeptoID=3;
SELECT 'Sierra' AS Nodo, * FROM Nodo_Sierra.dbo.Departamentos
UNION ALL
SELECT 'Costa', * FROM Nodo_Costa.dbo.Departamentos
ORDER BY DeptoID, Nodo;
GO
-- 08 | Réplica parcial independiente
USE Nodo_Costa;
GO
CREATE TABLE dbo.Replica_Ventas (
  DeptoID INT PRIMARY KEY,
  NombreDepartamento NVARCHAR(80) NOT NULL
);
INSERT INTO dbo.Replica_Ventas
SELECT d.DeptoID, d.NombreDepartamento
FROM Nodo_Sierra.dbo.Departamentos d
WHERE d.NombreDepartamento=N'Ventas'
AND NOT EXISTS (SELECT 1 FROM dbo.Replica_Ventas r
                WHERE r.DeptoID=d.DeptoID);
SELECT * FROM dbo.Departamentos;
SELECT * FROM dbo.Replica_Ventas;
GO
-- 09 | Contratación válida
USE Nodo_Costa;
GO
BEGIN TRY
  BEGIN TRANSACTION;
  INSERT INTO dbo.Empleados_Operativos VALUES
  (203,N'Elena Mora','0000000203','Costa');
  SELECT ID AS RegistroProvisional FROM dbo.Empleados_Operativos
  WHERE ID=203;
  INSERT INTO dbo.Empleados_Confidenciales VALUES
  (203,1050,N'Sin novedades');
  COMMIT TRANSACTION;
  PRINT 'Contratación confirmada';
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
  SELECT ERROR_NUMBER() AS Numero, ERROR_MESSAGE() AS Motivo;
END CATCH;
GO
SELECT COUNT(*) AS Operativos FROM dbo.Empleados_Operativos
WHERE ID=203;
SELECT COUNT(*) AS Confidenciales
FROM dbo.Empleados_Confidenciales WHERE ID=203;
SELECT * FROM Nodo_Sierra.dbo.Vista_Global_Empleados
WHERE ID=203;
GO
-- 10 | Error intencional
USE Nodo_Costa;
GO
BEGIN TRY
  BEGIN TRANSACTION;
  INSERT INTO dbo.Empleados_Operativos VALUES
  (204,N'Pablo Ruiz','0000000204','Costa');
  SELECT ID AS RegistroProvisional FROM dbo.Empleados_Operativos
  WHERE ID=204;
  INSERT INTO dbo.Empleados_Confidenciales VALUES
  (204,-50,N'Sin novedades');
  COMMIT TRANSACTION;
  PRINT 'Contratación confirmada';
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
  SELECT ERROR_NUMBER() AS Numero, ERROR_MESSAGE() AS Motivo;
END CATCH;
GO
SELECT COUNT(*) AS Operativos FROM dbo.Empleados_Operativos
WHERE ID=204;
SELECT COUNT(*) AS Confidenciales
FROM dbo.Empleados_Confidenciales WHERE ID=204;
SELECT * FROM Nodo_Sierra.dbo.Vista_Global_Empleados
WHERE ID=204;
GO
-- 11 | Control final
SELECT * FROM Nodo_Sierra.dbo.Vista_Global_Empleados ORDER BY ID;
SELECT o.ID AS SinFicha FROM Nodo_Costa.dbo.Empleados_Operativos o
LEFT JOIN Nodo_Costa.dbo.Empleados_Confidenciales c ON o.ID=c.ID
WHERE c.ID IS NULL;
GO
