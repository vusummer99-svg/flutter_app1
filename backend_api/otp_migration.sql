-- HealthCareApi — tạo bảng OtpCodes cho OTP Gmail (gộp từ VietExplore.Api)
-- Chạy trên database HealthCareEcomDB, HOẶC dùng lệnh EF bên dưới.
-- Bảng này mới hoàn toàn, không sửa các bảng cũ.

IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'OtpCodes')
BEGIN
    CREATE TABLE [dbo].[OtpCodes] (
        [Id]          INT IDENTITY(1,1) NOT NULL,
        [Email]       NVARCHAR(200) NOT NULL,
        [Purpose]     NVARCHAR(20)  NOT NULL,
        [CodeHash]    NVARCHAR(128) NOT NULL,
        [ExpiresAt]   DATETIME2 NOT NULL,
        [Attempts]    INT NOT NULL DEFAULT 0,
        [IsUsed]      BIT NOT NULL DEFAULT 0,
        [CreatedAt]   DATETIME2 NOT NULL,
        [LastSentAt]  DATETIME2 NOT NULL,
        [UserId]      INT NULL,
        CONSTRAINT [PK_OtpCodes] PRIMARY KEY CLUSTERED ([Id] ASC),
        CONSTRAINT [CK_OtpCodes_Purpose] CHECK ([Purpose] IN ('register', 'reset_password')),
        CONSTRAINT [FK_OtpCodes_Users_UserId] FOREIGN KEY ([UserId]) REFERENCES [dbo].[Users] ([Id]) ON DELETE CASCADE
    );

    CREATE NONCLUSTERED INDEX [IX_OtpCodes_Email_Purpose_IsUsed_CreatedAt]
        ON [dbo].[OtpCodes] ([Email], [Purpose], [IsUsed], [CreatedAt]);
END
GO
