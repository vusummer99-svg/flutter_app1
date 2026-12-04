import pyodbc

conn_str = 'DRIVER={ODBC Driver 17 for SQL Server};SERVER=localhost;DATABASE=master;Trusted_Connection=yes;TrustServerCertificate=yes;'
conn = pyodbc.connect(conn_str, autocommit=True)
cursor = conn.cursor()

# Check and create database
cursor.execute("SELECT database_id FROM sys.databases WHERE name = 'HealthCareEcomDB'")
row = cursor.fetchone()
if not row:
    print("Creating database HealthCareEcomDB...")
    cursor.execute("CREATE DATABASE HealthCareEcomDB")
    print("Database created!")
else:
    print("Database HealthCareEcomDB already exists.")
conn.close()

# Now connect to HealthCareEcomDB
db_conn_str = 'DRIVER={ODBC Driver 17 for SQL Server};SERVER=localhost;DATABASE=HealthCareEcomDB;Trusted_Connection=yes;TrustServerCertificate=yes;'
conn = pyodbc.connect(db_conn_str, autocommit=True)
cursor = conn.cursor()

create_tables_sql = """
-- 1. Roles table
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'Roles')
BEGIN
    CREATE TABLE Roles (
        Id INT IDENTITY(1,1) PRIMARY KEY,
        Name NVARCHAR(50) NOT NULL UNIQUE,
        Description NVARCHAR(200) NULL
    );
END

-- 2. Users table
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'Users')
BEGIN
    CREATE TABLE Users (
        Id INT IDENTITY(1,1) PRIMARY KEY,
        Username NVARCHAR(100) NOT NULL UNIQUE,
        Email NVARCHAR(200) NOT NULL UNIQUE,
        PasswordHash NVARCHAR(500) NOT NULL,
        FullName NVARCHAR(200) NOT NULL,
        PhoneNumber NVARCHAR(20) NULL,
        Address NVARCHAR(500) NULL,
        AvatarUrl NVARCHAR(500) NULL,
        RoleId INT NOT NULL FOREIGN KEY REFERENCES Roles(Id),
        IsEmailVerified BIT NOT NULL DEFAULT 0,
        EmailVerificationCode NVARCHAR(50) NULL,
        PasswordResetToken NVARCHAR(50) NULL,
        PasswordResetExpires DATETIME2 NULL,
        OAuthProvider NVARCHAR(50) NULL,
        OAuthId NVARCHAR(200) NULL,
        IsActive BIT NOT NULL DEFAULT 1,
        CreatedAt DATETIME2 NOT NULL DEFAULT GETDATE()
    );
END

-- 3. Categories table
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'Categories')
BEGIN
    CREATE TABLE Categories (
        Id INT IDENTITY(1,1) PRIMARY KEY,
        Name NVARCHAR(200) NOT NULL,
        Description NVARCHAR(1000) NULL,
        ImageUrl NVARCHAR(500) NULL,
        DisplayOrder INT NOT NULL DEFAULT 0,
        IsActive BIT NOT NULL DEFAULT 1,
        CreatedAt DATETIME2 NOT NULL DEFAULT GETDATE(),
        UpdatedAt DATETIME2 NULL
    );
END

-- 4. Products table
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'Products')
BEGIN
    CREATE TABLE Products (
        Id INT IDENTITY(1,1) PRIMARY KEY,
        Name NVARCHAR(300) NOT NULL,
        Description NVARCHAR(MAX) NULL,
        Price DECIMAL(18,2) NOT NULL,
        OriginalPrice DECIMAL(18,2) NOT NULL,
        StockQuantity INT NOT NULL DEFAULT 0,
        ImageUrl NVARCHAR(500) NULL,
        CategoryId INT NOT NULL FOREIGN KEY REFERENCES Categories(Id),
        Manufacturer NVARCHAR(200) NULL,
        Unit NVARCHAR(50) NOT NULL DEFAULT N'Hộp',
        IsActive BIT NOT NULL DEFAULT 1,
        CreatedAt DATETIME2 NOT NULL DEFAULT GETDATE(),
        UpdatedAt DATETIME2 NULL
    );
END

-- 5. Orders table
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'Orders')
BEGIN
    CREATE TABLE Orders (
        Id INT IDENTITY(1,1) PRIMARY KEY,
        OrderCode NVARCHAR(50) NOT NULL UNIQUE,
        UserId INT NOT NULL FOREIGN KEY REFERENCES Users(Id),
        ReceiverName NVARCHAR(200) NOT NULL,
        ReceiverPhone NVARCHAR(20) NOT NULL,
        ShippingAddress NVARCHAR(500) NOT NULL,
        OrderNote NVARCHAR(1000) NULL,
        TotalAmount DECIMAL(18,2) NOT NULL,
        PaymentMethod NVARCHAR(50) NOT NULL DEFAULT 'COD', -- COD, VietQR, VNPay
        PaymentStatus NVARCHAR(50) NOT NULL DEFAULT 'Pending', -- Pending, Paid, Failed
        OrderStatus NVARCHAR(50) NOT NULL DEFAULT 'Pending', -- Pending, Shipping, Completed, Cancelled
        VNPayTransactionNo NVARCHAR(100) NULL,
        CreatedAt DATETIME2 NOT NULL DEFAULT GETDATE(),
        UpdatedAt DATETIME2 NULL
    );
END

-- 6. OrderDetails table
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'OrderDetails')
BEGIN
    CREATE TABLE OrderDetails (
        Id INT IDENTITY(1,1) PRIMARY KEY,
        OrderId INT NOT NULL FOREIGN KEY REFERENCES Orders(Id) ON DELETE CASCADE,
        ProductId INT NOT NULL FOREIGN KEY REFERENCES Products(Id),
        ProductName NVARCHAR(300) NOT NULL,
        ProductImage NVARCHAR(500) NULL,
        UnitPrice DECIMAL(18,2) NOT NULL,
        Quantity INT NOT NULL,
        TotalPrice DECIMAL(18,2) NOT NULL
    );
END

-- 7. CartItems table
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'CartItems')
BEGIN
    CREATE TABLE CartItems (
        Id INT IDENTITY(1,1) PRIMARY KEY,
        UserId INT NOT NULL FOREIGN KEY REFERENCES Users(Id) ON DELETE CASCADE,
        ProductId INT NOT NULL FOREIGN KEY REFERENCES Products(Id),
        Quantity INT NOT NULL DEFAULT 1,
        CreatedAt DATETIME2 NOT NULL DEFAULT GETDATE(),
        UpdatedAt DATETIME2 NULL
    );
END

-- 8. HealthProfiles table (Chức năng quản lý chỉ số sức khỏe cá nhân)
IF NOT EXISTS (SELECT * FROM sys.tables WHERE name = 'HealthProfiles')
BEGIN
    CREATE TABLE HealthProfiles (
        Id INT IDENTITY(1,1) PRIMARY KEY,
        UserId INT NOT NULL UNIQUE FOREIGN KEY REFERENCES Users(Id) ON DELETE CASCADE,
        Height DECIMAL(5,2) NULL, -- cm
        Weight DECIMAL(5,2) NULL, -- kg
        Bmi DECIMAL(5,2) NULL,
        BloodType NVARCHAR(10) NULL,
        BloodPressure NVARCHAR(50) NULL,
        HeartRate INT NULL,
        HealthNotes NVARCHAR(1000) NULL,
        UpdatedAt DATETIME2 NOT NULL DEFAULT GETDATE()
    );
END
"""

for statement in create_tables_sql.split(';\n\n'):
    stmt = statement.strip()
    if stmt:
        cursor.execute(stmt)

print("Tables verified / created successfully.")
conn.close()
