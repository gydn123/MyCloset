-- MyCloset v0.16 | SSMS | Run this file alone on an EMPTY development database.
-- Change only the next line if the intended database has a different name.
DECLARE @target sysname = N'MyCloset';
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
SET NOCOUNT ON;
IF @@TRANCOUNT <> 0 THROW 51000, 'Use a dedicated connection without an open transaction.', 1;
IF DB_ID()<=4 OR DB_NAME()<>@target OR @target IS NULL
 THROW 51200, 'Select the intended empty MyCloset development database.', 1;
IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE database_id=DB_ID() AND compatibility_level>=130)
 THROW 51201, 'Requires database compatibility level 130 or later.', 1;
IF EXISTS (SELECT 1 FROM sys.tables WHERE is_ms_shipped=0)
 THROW 51202, 'Target contains user tables. No changes made.', 1;
BEGIN TRY
 BEGIN TRANSACTION;
-- 1. Create schema and indexes
EXEC sys.sp_executesql N'CREATE TABLE dbo.[MEMBER] (
    [id] BIGINT IDENTITY(1,1) NOT NULL,
    [nickname] NVARCHAR(50) NOT NULL,
    [preference_type] VARCHAR(20) NULL,
    [region_code] VARCHAR(40) NULL,
    [wardrobe_version] BIGINT NOT NULL DEFAULT (0),
    [status] VARCHAR(20) NOT NULL DEFAULT (''ACTIVE''),
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [updated_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [deleted_at] DATETIME2(3) NULL,
    CONSTRAINT PK_MEMBER PRIMARY KEY ([id]),
    CONSTRAINT CK_MEMBER_0 CHECK ([preference_type] IN (''MALE'',''FEMALE'',''UNISEX'')),
    CONSTRAINT CK_MEMBER_1 CHECK (wardrobe_version>=0),
    CONSTRAINT CK_MEMBER_2 CHECK (LEN(LTRIM(RTRIM(nickname)))>0),
    CONSTRAINT CK_MEMBER_3 CHECK ([status] IN (''ACTIVE'',''SUSPENDED'',''WITHDRAWN'')),
    CONSTRAINT CK_MEMBER_4 CHECK ((status=''WITHDRAWN'' AND deleted_at IS NOT NULL AND deleted_at>=created_at) OR (status<>''WITHDRAWN'' AND deleted_at IS NULL)),
    CONSTRAINT CK_MEMBER_5 CHECK (updated_at>=created_at)
);

CREATE TABLE dbo.[LOGIN_ACCOUNT] (
    [id] BIGINT IDENTITY(1,1) NOT NULL,
    [member_id] BIGINT NOT NULL,
    [provider] VARCHAR(20) NOT NULL,
    [subject] NVARCHAR(320) NOT NULL,
    [password_hash] VARCHAR(255) NOT NULL,
    CONSTRAINT PK_LOGIN_ACCOUNT PRIMARY KEY ([id]),
    CONSTRAINT UQ_LOGIN_ACCOUNT_0 UNIQUE ([provider], [subject]),
    CONSTRAINT CK_LOGIN_ACCOUNT_0 CHECK (provider=''EMAIL''),
    CONSTRAINT CK_LOGIN_ACCOUNT_1 CHECK (LEN(LTRIM(RTRIM(subject)))>0),
    CONSTRAINT CK_LOGIN_ACCOUNT_2 CHECK (LEN(LTRIM(RTRIM(password_hash)))>0)
);

CREATE TABLE dbo.[REFRESH_SESSION] (
    [id] BIGINT IDENTITY(1,1) NOT NULL,
    [member_id] BIGINT NOT NULL,
    [family_id] UNIQUEIDENTIFIER NOT NULL,
    [token_hash] VARBINARY(64) NOT NULL,
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [expires_at] DATETIME2(3) NOT NULL,
    [revoked_at] DATETIME2(3) NULL,
    CONSTRAINT PK_REFRESH_SESSION PRIMARY KEY ([id]),
    CONSTRAINT UQ_REFRESH_SESSION_0 UNIQUE ([token_hash]),
    CONSTRAINT CK_REFRESH_SESSION_0 CHECK (expires_at>created_at AND expires_at<=DATEADD(day,14,created_at)),
    CONSTRAINT CK_REFRESH_SESSION_1 CHECK (revoked_at IS NULL OR revoked_at>=created_at),
    CONSTRAINT CK_REFRESH_SESSION_2 CHECK (DATALENGTH(token_hash)>0)
);

CREATE TABLE dbo.[STYLE] (
    [id] BIGINT NOT NULL,
    [code] VARCHAR(50) NOT NULL,
    [name] NVARCHAR(60) NOT NULL,
    [active] BIT NOT NULL DEFAULT (1),
    [sort_order] INT NOT NULL,
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [updated_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_STYLE PRIMARY KEY ([id]),
    CONSTRAINT UQ_STYLE_0 UNIQUE ([code]),
    CONSTRAINT CK_STYLE_0 CHECK (sort_order>=0),
    CONSTRAINT CK_STYLE_1 CHECK (updated_at>=created_at),
    CONSTRAINT CK_STYLE_2 CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0)
);

CREATE TABLE dbo.[MEMBER_STYLE] (
    [member_id] BIGINT NOT NULL,
    [style_id] BIGINT NOT NULL,
    [priority] TINYINT NOT NULL,
    CONSTRAINT PK_MEMBER_STYLE PRIMARY KEY ([member_id], [style_id]),
    CONSTRAINT UQ_MEMBER_STYLE_0 UNIQUE ([member_id], [priority]),
    CONSTRAINT CK_MEMBER_STYLE_0 CHECK (priority BETWEEN 1 AND 3)
);

CREATE TABLE dbo.[CATEGORY] (
    [id] BIGINT NOT NULL,
    [parent_id] BIGINT NULL,
    [code] VARCHAR(50) NOT NULL,
    [name] NVARCHAR(60) NOT NULL,
    [depth] TINYINT NOT NULL,
    [active] BIT NOT NULL DEFAULT (1),
    [default_thickness] TINYINT NULL,
    [default_warmth] TINYINT NULL,
    [fit_group] VARCHAR(20) NULL,
    [length_mode] VARCHAR(20) NULL,
    [length_group] VARCHAR(20) NULL,
    [fixed_length_code] VARCHAR(20) NULL,
    [sort_order] INT NOT NULL,
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [updated_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_CATEGORY PRIMARY KEY ([id]),
    CONSTRAINT UQ_CATEGORY_0 UNIQUE ([code]),
    CONSTRAINT UQ_CATEGORY_2 UNIQUE ([parent_id], [name]),
    CONSTRAINT CK_CATEGORY_0 CHECK ((depth=1 AND parent_id IS NULL) OR (depth IN (2,3) AND parent_id IS NOT NULL AND parent_id<>id)),
    CONSTRAINT CK_CATEGORY_1 CHECK ((default_thickness IS NULL AND default_warmth IS NULL) OR (default_thickness IS NOT NULL AND default_warmth IS NOT NULL AND default_thickness BETWEEN 1 AND 5 AND default_warmth BETWEEN 1 AND 5)),
    CONSTRAINT CK_CATEGORY_2 CHECK ((depth<3 AND fit_group IS NULL AND length_mode IS NULL AND length_group IS NULL AND fixed_length_code IS NULL AND default_warmth IS NULL) OR (depth=3 AND fit_group IS NOT NULL AND length_mode IS NOT NULL AND ((length_mode=''FIXED'' AND length_group IS NOT NULL AND fixed_length_code IS NOT NULL) OR (length_mode=''OPTIONAL'' AND length_group IS NOT NULL AND fixed_length_code IS NULL) OR (length_mode=''NONE'' AND length_group IS NULL AND fixed_length_code IS NULL)))),
    CONSTRAINT CK_CATEGORY_3 CHECK ([fit_group] IN (''UPPER'',''PANTS'',''SKIRT'',''NONE'')),
    CONSTRAINT CK_CATEGORY_4 CHECK ([length_group] IN (''TOP'',''OUTER'',''PANTS'',''SKIRT_DRESS'')),
    CONSTRAINT CK_CATEGORY_5 CHECK (sort_order>=0),
    CONSTRAINT CK_CATEGORY_6 CHECK (updated_at>=created_at),
    CONSTRAINT CK_CATEGORY_7 CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0)
);

CREATE TABLE dbo.[WEAR_ROLE] (
    [id] BIGINT NOT NULL,
    [code] VARCHAR(50) NOT NULL,
    [name] NVARCHAR(60) NOT NULL,
    [active] BIT NOT NULL DEFAULT (1),
    [sort_order] INT NOT NULL,
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [updated_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_WEAR_ROLE PRIMARY KEY ([id]),
    CONSTRAINT UQ_WEAR_ROLE_0 UNIQUE ([code]),
    CONSTRAINT CK_WEAR_ROLE_0 CHECK (sort_order>=0),
    CONSTRAINT CK_WEAR_ROLE_1 CHECK (updated_at>=created_at),
    CONSTRAINT CK_WEAR_ROLE_2 CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0)
);

CREATE TABLE dbo.[CATEGORY_ROLE] (
    [category_id] BIGINT NOT NULL,
    [role_id] BIGINT NOT NULL,
    [is_default] BIT NOT NULL,
    CONSTRAINT PK_CATEGORY_ROLE PRIMARY KEY ([category_id], [role_id])
);

CREATE TABLE dbo.[COLOR] (
    [id] BIGINT NOT NULL,
    [code] VARCHAR(50) NOT NULL,
    [name] NVARCHAR(60) NOT NULL,
    [hex] CHAR(7) NOT NULL,
    [hue_group] VARCHAR(20) NOT NULL,
    [lightness] TINYINT NOT NULL,
    [saturation] TINYINT NOT NULL,
    [quick_order] TINYINT NULL,
    [active] BIT NOT NULL DEFAULT (1),
    [sort_order] INT NOT NULL,
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [updated_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_COLOR PRIMARY KEY ([id]),
    CONSTRAINT UQ_COLOR_0 UNIQUE ([code]),
    CONSTRAINT CK_COLOR_0 CHECK (lightness<=100 AND saturation<=100),
    CONSTRAINT CK_COLOR_1 CHECK (quick_order>=1),
    CONSTRAINT CK_COLOR_2 CHECK (sort_order>=0),
    CONSTRAINT CK_COLOR_3 CHECK (updated_at>=created_at),
    CONSTRAINT CK_COLOR_4 CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0)
);

CREATE TABLE dbo.[PATTERN_TYPE] (
    [id] BIGINT NOT NULL,
    [code] VARCHAR(50) NOT NULL,
    [name] NVARCHAR(60) NOT NULL,
    [default_strength] TINYINT NOT NULL,
    [active] BIT NOT NULL DEFAULT (1),
    [sort_order] INT NOT NULL,
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [updated_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_PATTERN_TYPE PRIMARY KEY ([id]),
    CONSTRAINT UQ_PATTERN_TYPE_0 UNIQUE ([code]),
    CONSTRAINT CK_PATTERN_TYPE_0 CHECK ((code=''SOLID'' AND default_strength=0) OR (code<>''SOLID'' AND default_strength BETWEEN 1 AND 3)),
    CONSTRAINT CK_PATTERN_TYPE_1 CHECK (sort_order>=0),
    CONSTRAINT CK_PATTERN_TYPE_2 CHECK (updated_at>=created_at),
    CONSTRAINT CK_PATTERN_TYPE_3 CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0),
    CONSTRAINT CK_PATTERN_TYPE_4 CHECK ((id=1 AND code=''SOLID'') OR (id<>1 AND code<>''SOLID''))
);

CREATE TABLE dbo.[MATERIAL_TYPE] (
    [id] BIGINT NOT NULL,
    [code] VARCHAR(50) NOT NULL,
    [name] NVARCHAR(60) NOT NULL,
    [active] BIT NOT NULL DEFAULT (1),
    [sort_order] INT NOT NULL,
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [updated_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_MATERIAL_TYPE PRIMARY KEY ([id]),
    CONSTRAINT UQ_MATERIAL_TYPE_0 UNIQUE ([code]),
    CONSTRAINT CK_MATERIAL_TYPE_0 CHECK (sort_order>=0),
    CONSTRAINT CK_MATERIAL_TYPE_1 CHECK (updated_at>=created_at),
    CONSTRAINT CK_MATERIAL_TYPE_2 CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0)
);

CREATE TABLE dbo.[BRAND] (
    [id] BIGINT IDENTITY(1,1) NOT NULL,
    [code] VARCHAR(50) NOT NULL,
    [name] NVARCHAR(100) NOT NULL,
    [active] BIT NOT NULL DEFAULT (1),
    [sort_order] INT NOT NULL DEFAULT (0),
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [updated_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_BRAND PRIMARY KEY ([id]),
    CONSTRAINT UQ_BRAND_code UNIQUE ([code]),
    CONSTRAINT CK_BRAND_fields CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0 AND sort_order>=0)
);

CREATE TABLE dbo.[PRODUCT] (
    [id] BIGINT IDENTITY(1,1) NOT NULL,
    [brand_id] BIGINT NOT NULL,
    [product_code] NVARCHAR(100) NOT NULL,
    [variant_code] NVARCHAR(100) NOT NULL,
    [name] NVARCHAR(250) NOT NULL,
    [category_id] BIGINT NULL,
    [color_id] BIGINT NULL,
    [material_id] BIGINT NULL,
    [secondary_material_id] BIGINT NULL,
    [attributes_json] NVARCHAR(MAX) NULL,
    [product_provider] VARCHAR(50) NULL,
    [product_ref] NVARCHAR(250) NULL,
    [image_url] NVARCHAR(2048) NULL,
    [active] BIT NOT NULL DEFAULT (1),
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [updated_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_PRODUCT PRIMARY KEY ([id]),
    CONSTRAINT UQ_PRODUCT_variant UNIQUE ([brand_id], [product_code], [variant_code]),
    CONSTRAINT CK_PRODUCT_fields CHECK (LEN(LTRIM(RTRIM(product_code)))>0 AND LEN(LTRIM(RTRIM(variant_code)))>0 AND LEN(LTRIM(RTRIM(name)))>0),
    CONSTRAINT CK_PRODUCT_material CHECK (secondary_material_id IS NULL OR (material_id IS NOT NULL AND material_id<>secondary_material_id)),
    CONSTRAINT CK_PRODUCT_json CHECK (attributes_json IS NULL OR ISJSON(attributes_json)=1),
    CONSTRAINT CK_PRODUCT_source CHECK ((product_provider IS NULL AND product_ref IS NULL) OR (product_provider IS NOT NULL AND product_ref IS NOT NULL))
);

CREATE TABLE dbo.[CLOTHING] (
    [id] BIGINT IDENTITY(1,1) NOT NULL,
    [member_id] BIGINT NOT NULL,
    [category_id] BIGINT NOT NULL,
    [name] NVARCHAR(150) NOT NULL,
    [type_code] VARCHAR(20) NOT NULL,
    [color_id] BIGINT NOT NULL,
    [secondary_color_id] BIGINT NULL,
    [thickness] TINYINT NULL,
    [warmth] TINYINT NULL,
    [season_mode] VARCHAR(6) NOT NULL DEFAULT (''AUTO''),
    [pattern_id] BIGINT NOT NULL,
    [pattern_strength] TINYINT NOT NULL,
    [fit] VARCHAR(20) NOT NULL,
    [length_code] VARCHAR(20) NULL,
    [material_id] BIGINT NULL,
    [secondary_material_id] BIGINT NULL,
    [water_resistance] VARCHAR(20) NOT NULL DEFAULT (''UNKNOWN''),
    [registration_type] VARCHAR(10) NOT NULL,
    [product_id] BIGINT NULL,
    [custom_brand] NVARCHAR(100) NULL,
    [custom_product_code] NVARCHAR(100) NULL,
    [image_type] VARCHAR(20) NOT NULL DEFAULT (''DEFAULT''),
    [size_label] NVARCHAR(50) NULL,
    [memo] NVARCHAR(1000) NULL,
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [updated_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_CLOTHING PRIMARY KEY ([id]),
    CONSTRAINT CK_CLOTHING_1 CHECK ([type_code] IN (''MALE'',''FEMALE'',''UNISEX'')),
    CONSTRAINT CK_CLOTHING_2 CHECK (color_id<>secondary_color_id),
    CONSTRAINT CK_CLOTHING_3 CHECK ((thickness IS NULL AND warmth IS NULL) OR (thickness IS NOT NULL AND warmth IS NOT NULL AND thickness BETWEEN 1 AND 5 AND warmth BETWEEN 1 AND 5)),
    CONSTRAINT CK_CLOTHING_4 CHECK ([season_mode] IN (''AUTO'',''MANUAL'')),
    CONSTRAINT CK_CLOTHING_5 CHECK ((pattern_id=1 AND pattern_strength=0) OR (pattern_id<>1 AND pattern_strength BETWEEN 1 AND 3)),
    CONSTRAINT CK_CLOTHING_6 CHECK (secondary_material_id IS NULL OR (material_id IS NOT NULL AND material_id<>secondary_material_id)),
    CONSTRAINT CK_CLOTHING_7 CHECK ([water_resistance] IN (''UNKNOWN'',''NONE'',''WATER_REPELLENT'',''WATERPROOF'')),
    CONSTRAINT CK_CLOTHING_8 CHECK (image_type IN (''DEFAULT'',''UPLOAD'') OR (image_type=''PRODUCT'' AND registration_type=''BRAND'')),
    CONSTRAINT CK_CLOTHING_9 CHECK ((registration_type=''BRAND'' AND product_id IS NOT NULL AND custom_brand IS NULL AND custom_product_code IS NULL) OR (registration_type=''CUSTOM'' AND product_id IS NULL))
);

CREATE TABLE dbo.[CLOTHING_STYLE] (
    [clothing_id] BIGINT NOT NULL,
    [style_id] BIGINT NOT NULL,
    CONSTRAINT PK_CLOTHING_STYLE PRIMARY KEY ([clothing_id], [style_id])
);

CREATE TABLE dbo.[CLOTHING_ROLE] (
    [clothing_id] BIGINT NOT NULL,
    [role_id] BIGINT NOT NULL,
    CONSTRAINT PK_CLOTHING_ROLE PRIMARY KEY ([clothing_id], [role_id])
);

CREATE TABLE dbo.[CLOTHING_SEASON] (
    [clothing_id] BIGINT NOT NULL,
    [season_code] VARCHAR(20) NOT NULL,
    CONSTRAINT PK_CLOTHING_SEASON PRIMARY KEY ([clothing_id], [season_code]),
    CONSTRAINT CK_CLOTHING_SEASON_0 CHECK ([season_code] IN (''SPRING'',''SUMMER'',''FALL'',''WINTER''))
);

CREATE TABLE dbo.[IMAGE_UPLOAD] (
    [id] BIGINT IDENTITY(1,1) NOT NULL,
    [member_id] BIGINT NOT NULL,
    [clothing_id] BIGINT NULL,
    [object_key] VARCHAR(512) NOT NULL,
    [state] VARCHAR(20) NOT NULL,
    [expires_at] DATETIME2(3) NOT NULL,
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_IMAGE_UPLOAD PRIMARY KEY ([id]),
    CONSTRAINT UQ_IMAGE_UPLOAD_0 UNIQUE ([object_key]),
    CONSTRAINT CK_IMAGE_UPLOAD_0 CHECK ((state=''ATTACHED'' AND clothing_id IS NOT NULL) OR (state IN (''PENDING'',''EXPIRED'',''DETACHED'') AND clothing_id IS NULL))
);

CREATE TABLE dbo.[RULE_VERSION] (
    [id] BIGINT IDENTITY(1,1) NOT NULL,
    [version_name] VARCHAR(50) NOT NULL,
    [active] BIT NOT NULL DEFAULT (0),
    [published_at] DATETIME2(3) NULL,
    [config_json] NVARCHAR(MAX) NOT NULL,
    CONSTRAINT PK_RULE_VERSION PRIMARY KEY ([id]),
    CONSTRAINT UQ_RULE_VERSION_0 UNIQUE ([version_name]),
    CONSTRAINT CK_RULE_VERSION_0 CHECK (ISJSON(config_json)=1),
    CONSTRAINT CK_RULE_VERSION_1 CHECK (active=0 OR published_at IS NOT NULL)
);

CREATE TABLE dbo.[RULE_WEIGHT] (
    [version_id] BIGINT NOT NULL,
    [factor] VARCHAR(20) NOT NULL,
    [points] TINYINT NOT NULL,
    CONSTRAINT PK_RULE_WEIGHT PRIMARY KEY ([version_id], [factor]),
    CONSTRAINT CK_RULE_WEIGHT_0 CHECK ([factor] IN (''COLOR'',''TONE'',''TEMPERATURE'',''STYLE'',''FIT'',''WEATHER'',''PATTERN'')),
    CONSTRAINT CK_RULE_WEIGHT_1 CHECK (points<=100)
);

CREATE TABLE dbo.[COLOR_PAIR] (
    [version_id] BIGINT NOT NULL,
    [color_a_id] BIGINT NOT NULL,
    [color_b_id] BIGINT NOT NULL,
    [score] TINYINT NOT NULL,
    CONSTRAINT PK_COLOR_PAIR PRIMARY KEY ([version_id], [color_a_id], [color_b_id]),
    CONSTRAINT CK_COLOR_PAIR_0 CHECK (color_a_id<=color_b_id AND score<=10)
);

CREATE TABLE dbo.[FIT_PAIR] (
    [version_id] BIGINT NOT NULL,
    [style_code] VARCHAR(50) NOT NULL,
    [upper_fit] VARCHAR(20) NOT NULL,
    [lower_group] VARCHAR(20) NOT NULL,
    [lower_fit] VARCHAR(20) NOT NULL,
    [score] TINYINT NOT NULL,
    CONSTRAINT PK_FIT_PAIR PRIMARY KEY ([version_id], [style_code], [upper_fit], [lower_group], [lower_fit]),
    CONSTRAINT CK_FIT_PAIR_0 CHECK (score<=15),
    CONSTRAINT CK_FIT_PAIR_1 CHECK ([lower_group] IN (''PANTS'',''SKIRT''))
);

CREATE TABLE dbo.[REC_SESSION] (
    [id] BIGINT IDENTITY(1,1) NOT NULL,
    [member_id] BIGINT NOT NULL,
    [version_id] BIGINT NOT NULL,
    [wardrobe_version] BIGINT NOT NULL,
    [conditions_json] NVARCHAR(MAX) NOT NULL,
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [expires_at] DATETIME2(3) NOT NULL,
    CONSTRAINT PK_REC_SESSION PRIMARY KEY ([id]),
    CONSTRAINT CK_REC_SESSION_0 CHECK (ISJSON(conditions_json)=1),
    CONSTRAINT CK_REC_SESSION_1 CHECK (expires_at>created_at AND wardrobe_version>=0)
);

CREATE TABLE dbo.[REC_SEEN] (
    [session_id] BIGINT NOT NULL,
    [combination_key] VARCHAR(128) NOT NULL,
    CONSTRAINT PK_REC_SEEN PRIMARY KEY ([session_id], [combination_key]),
    CONSTRAINT CK_REC_SEEN_0 CHECK (LEN(combination_key)>0)
);

CREATE UNIQUE INDEX IX_IMAGE_UPLOAD_clothing_id ON dbo.[IMAGE_UPLOAD] ([clothing_id]) WHERE clothing_id IS NOT NULL;

CREATE UNIQUE INDEX IX_RULE_VERSION_active ON dbo.[RULE_VERSION] ([active]) WHERE active=1;

CREATE UNIQUE INDEX IX_COLOR_quick_order ON dbo.[COLOR] ([quick_order]) WHERE quick_order IS NOT NULL;

CREATE INDEX IX_CLOTHING_member_id_category_id_id ON dbo.[CLOTHING] ([member_id], [category_id], [id]);

CREATE INDEX IX_CLOTHING_member_id_color_id_id ON dbo.[CLOTHING] ([member_id], [color_id], [id]);

CREATE INDEX IX_CLOTHING_STYLE_style_id_clothing_id ON dbo.[CLOTHING_STYLE] ([style_id], [clothing_id]);

CREATE INDEX IX_CLOTHING_SEASON_season_code_clothing_id ON dbo.[CLOTHING_SEASON] ([season_code], [clothing_id]);

CREATE UNIQUE INDEX IX_LOGIN_ACCOUNT_member_id ON dbo.[LOGIN_ACCOUNT] ([member_id]) WHERE provider=''EMAIL'';

CREATE UNIQUE INDEX IX_REFRESH_SESSION_member_id_family_id ON dbo.[REFRESH_SESSION] ([member_id], [family_id]) WHERE revoked_at IS NULL;

CREATE INDEX IX_REFRESH_SESSION_member_id_expires_at ON dbo.[REFRESH_SESSION] ([member_id], [expires_at]);

CREATE INDEX IX_IMAGE_UPLOAD_state_expires_at ON dbo.[IMAGE_UPLOAD] ([state], [expires_at]);

CREATE INDEX IX_REC_SESSION_expires_at ON dbo.[REC_SESSION] ([expires_at]);

CREATE INDEX IX_BRAND_name ON dbo.[BRAND] ([name], [id]);
CREATE INDEX IX_PRODUCT_search ON dbo.[PRODUCT] ([brand_id], [active], [name]);
CREATE INDEX IX_CLOTHING_product ON dbo.[CLOTHING] ([product_id]) WHERE product_id IS NOT NULL;';
-- 2. Load and validate master data
EXEC sys.sp_executesql N'INSERT INTO dbo.[STYLE] ([id], [code], [name], [active], [sort_order]) VALUES
(1, N''MINIMAL'', N''미니멀'', 1, 10),
(2, N''CASUAL'', N''캐주얼'', 1, 20),
(3, N''STREET'', N''스트릿'', 1, 30),
(4, N''FORMAL'', N''포멀'', 1, 40),
(5, N''AMEKAJI'', N''아메카지'', 1, 50),
(6, N''BUSINESS_CASUAL'', N''비즈니스 캐주얼'', 1, 60),
(7, N''SPORTY'', N''스포티'', 1, 70),
(8, N''FEMININE'', N''페미닌'', 1, 80),
(9, N''CLASSIC'', N''클래식'', 1, 90);

INSERT INTO dbo.[WEAR_ROLE] ([id], [code], [name], [active], [sort_order]) VALUES
(1, N''INNER'', N''이너'', 1, 10),
(2, N''MAIN_TOP'', N''단품'', 1, 20),
(3, N''MID_LAYER'', N''중간 레이어'', 1, 30),
(4, N''OUTER'', N''아우터'', 1, 40),
(5, N''BOTTOM'', N''하의'', 1, 50),
(6, N''SHOES'', N''신발'', 1, 60),
(7, N''ONE_PIECE'', N''일체형'', 1, 70);

INSERT INTO dbo.[CATEGORY] ([id], [parent_id], [code], [name], [depth], [active], [default_thickness], [default_warmth], [fit_group], [length_mode], [length_group], [fixed_length_code], [sort_order]) VALUES
(1, NULL, N''TOP'', N''상의'', 1, 1, NULL, NULL, NULL, NULL, NULL, NULL, 10),
(2, 1, N''CAT_002'', N''티셔츠'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 20),
(3, 2, N''CAT_003'', N''반팔티'', 3, 1, 2, 2, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 30),
(4, 2, N''CAT_004'', N''긴팔티'', 3, 1, 2, 2, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 40),
(5, 2, N''CAT_005'', N''민소매'', 3, 1, 1, 1, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 50),
(6, 2, N''CAT_006'', N''폴로티'', 3, 1, 2, 2, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 60),
(7, 1, N''CAT_007'', N''셔츠'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 70),
(8, 7, N''CAT_008'', N''기본 셔츠'', 3, 1, 2, 2, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 80),
(9, 7, N''OXFORD_SHIRT'', N''옥스퍼드 셔츠'', 3, 1, 2, 2, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 90),
(10, 7, N''CAT_010'', N''데님 셔츠'', 3, 1, 3, 2, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 100),
(11, 7, N''CAT_011'', N''오버셔츠'', 3, 1, 3, 3, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 110),
(12, 1, N''CAT_012'', N''니트'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 120),
(13, 12, N''CAT_013'', N''라운드넥'', 3, 1, 3, 3, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 130),
(14, 12, N''CAT_014'', N''브이넥'', 3, 1, 3, 3, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 140),
(15, 12, N''CAT_015'', N''터틀넥'', 3, 1, 3, 4, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 150),
(16, 12, N''CAT_016'', N''니트 베스트'', 3, 1, 3, 3, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 160),
(17, 1, N''CAT_017'', N''스웨트'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 170),
(18, 17, N''CAT_018'', N''맨투맨'', 3, 1, 3, 3, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 180),
(19, 17, N''CAT_019'', N''후드티'', 3, 1, 3, 3, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 190),
(20, 17, N''CAT_020'', N''후드집업'', 3, 1, 3, 3, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 200),
(21, 1, N''CAT_021'', N''가디건'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 210),
(22, 21, N''CAT_022'', N''기본 가디건'', 3, 1, 3, 3, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 220),
(23, 21, N''CAT_023'', N''집업 가디건'', 3, 1, 3, 3, N''UPPER'', N''OPTIONAL'', N''TOP'', NULL, 230),
(24, NULL, N''OUTER'', N''아우터'', 1, 1, NULL, NULL, NULL, NULL, NULL, NULL, 240),
(25, 24, N''CAT_025'', N''코트'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 250),
(26, 25, N''CAT_026'', N''싱글코트'', 3, 1, 4, 4, N''UPPER'', N''OPTIONAL'', N''OUTER'', NULL, 260),
(27, 25, N''CAT_027'', N''더블코트'', 3, 1, 4, 4, N''UPPER'', N''OPTIONAL'', N''OUTER'', NULL, 270),
(28, 25, N''CAT_028'', N''더플코트'', 3, 1, 4, 4, N''UPPER'', N''OPTIONAL'', N''OUTER'', NULL, 280),
(29, 25, N''CAT_029'', N''트렌치코트'', 3, 1, 3, 2, N''UPPER'', N''OPTIONAL'', N''OUTER'', NULL, 290),
(30, 24, N''CAT_030'', N''자켓'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 300),
(31, 30, N''CAT_031'', N''블레이저'', 3, 1, 3, 2, N''UPPER'', N''OPTIONAL'', N''OUTER'', NULL, 310),
(32, 30, N''CAT_032'', N''데님자켓'', 3, 1, 4, 2, N''UPPER'', N''OPTIONAL'', N''OUTER'', NULL, 320),
(33, 30, N''CAT_033'', N''가죽자켓'', 3, 1, 3, 3, N''UPPER'', N''OPTIONAL'', N''OUTER'', NULL, 330),
(34, 30, N''CAT_034'', N''봄버자켓'', 3, 1, 3, 3, N''UPPER'', N''OPTIONAL'', N''OUTER'', NULL, 340),
(35, 24, N''CAT_035'', N''패딩'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 350),
(36, 35, N''CAT_036'', N''숏패딩'', 3, 1, 4, 5, N''UPPER'', N''FIXED'', N''OUTER'', N''SHORT'', 360),
(37, 35, N''CAT_037'', N''롱패딩'', 3, 1, 5, 5, N''UPPER'', N''FIXED'', N''OUTER'', N''LONG'', 370),
(38, 35, N''CAT_038'', N''경량패딩'', 3, 1, 2, 4, N''UPPER'', N''OPTIONAL'', N''OUTER'', NULL, 380),
(39, 24, N''CAT_039'', N''점퍼'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 390),
(40, 39, N''CAT_040'', N''바람막이'', 3, 1, 1, 2, N''UPPER'', N''OPTIONAL'', N''OUTER'', NULL, 400),
(41, 39, N''CAT_041'', N''야상'', 3, 1, 3, 3, N''UPPER'', N''OPTIONAL'', N''OUTER'', NULL, 410),
(42, 39, N''CAT_042'', N''플리스'', 3, 1, 3, 4, N''UPPER'', N''OPTIONAL'', N''OUTER'', NULL, 420),
(43, NULL, N''BOTTOM'', N''하의'', 1, 1, NULL, NULL, NULL, NULL, NULL, NULL, 430),
(44, 43, N''CAT_044'', N''데님'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 440),
(45, 44, N''CAT_045'', N''일반 데님'', 3, 1, 3, 2, N''PANTS'', N''OPTIONAL'', N''PANTS'', NULL, 450),
(46, 44, N''CAT_046'', N''생지 데님'', 3, 1, 3, 2, N''PANTS'', N''OPTIONAL'', N''PANTS'', NULL, 460),
(47, 44, N''CAT_047'', N''워싱 데님'', 3, 1, 3, 2, N''PANTS'', N''OPTIONAL'', N''PANTS'', NULL, 470),
(48, 43, N''CAT_048'', N''슬랙스'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 480),
(49, 48, N''CAT_049'', N''일반 슬랙스'', 3, 1, 2, 2, N''PANTS'', N''OPTIONAL'', N''PANTS'', NULL, 490),
(50, 48, N''CAT_050'', N''밴딩 슬랙스'', 3, 1, 2, 2, N''PANTS'', N''OPTIONAL'', N''PANTS'', NULL, 500),
(51, 43, N''CAT_051'', N''코튼 팬츠'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 510),
(52, 51, N''CAT_052'', N''치노팬츠'', 3, 1, 3, 2, N''PANTS'', N''OPTIONAL'', N''PANTS'', NULL, 520),
(53, 51, N''CAT_053'', N''카고팬츠'', 3, 1, 3, 2, N''PANTS'', N''OPTIONAL'', N''PANTS'', NULL, 530),
(54, 43, N''CAT_054'', N''트레이닝'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 540),
(55, 54, N''CAT_055'', N''스웨트팬츠'', 3, 1, 3, 3, N''PANTS'', N''OPTIONAL'', N''PANTS'', NULL, 550),
(56, 54, N''CAT_056'', N''조거팬츠'', 3, 1, 3, 3, N''PANTS'', N''OPTIONAL'', N''PANTS'', NULL, 560),
(57, 43, N''CAT_057'', N''반바지'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 570),
(58, 57, N''CAT_058'', N''데님 쇼츠'', 3, 1, 3, 1, N''PANTS'', N''FIXED'', N''PANTS'', N''SHORT'', 580),
(59, 57, N''CAT_059'', N''코튼 쇼츠'', 3, 1, 2, 1, N''PANTS'', N''FIXED'', N''PANTS'', N''SHORT'', 590),
(60, 57, N''CAT_060'', N''버뮤다팬츠'', 3, 1, 2, 1, N''PANTS'', N''FIXED'', N''PANTS'', N''SHORT'', 600),
(61, 43, N''CAT_061'', N''스커트'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 610),
(62, 61, N''CAT_062'', N''미니'', 3, 1, 2, 1, N''SKIRT'', N''FIXED'', N''SKIRT_DRESS'', N''MINI'', 620),
(63, 61, N''CAT_063'', N''미디'', 3, 1, 2, 2, N''SKIRT'', N''FIXED'', N''SKIRT_DRESS'', N''MIDI'', 630),
(64, 61, N''CAT_064'', N''롱'', 3, 1, 2, 2, N''SKIRT'', N''FIXED'', N''SKIRT_DRESS'', N''LONG'', 640),
(65, NULL, N''SHOES'', N''신발'', 1, 1, NULL, NULL, NULL, NULL, NULL, NULL, 650),
(66, 65, N''CAT_066'', N''운동화'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 660),
(67, 66, N''CAT_067'', N''스니커즈'', 3, 1, NULL, NULL, N''NONE'', N''NONE'', NULL, NULL, 670),
(68, 66, N''CAT_068'', N''러닝화'', 3, 1, NULL, NULL, N''NONE'', N''NONE'', NULL, NULL, 680),
(69, 66, N''CAT_069'', N''캔버스화'', 3, 1, NULL, NULL, N''NONE'', N''NONE'', NULL, NULL, 690),
(70, 65, N''CAT_070'', N''구두'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 700),
(71, 70, N''CAT_071'', N''더비슈즈'', 3, 1, NULL, NULL, N''NONE'', N''NONE'', NULL, NULL, 710),
(72, 70, N''CAT_072'', N''로퍼'', 3, 1, NULL, NULL, N''NONE'', N''NONE'', NULL, NULL, 720),
(73, 70, N''CAT_073'', N''옥스퍼드화'', 3, 1, NULL, NULL, N''NONE'', N''NONE'', NULL, NULL, 730),
(74, 65, N''CAT_074'', N''부츠'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 740),
(75, 74, N''CAT_075'', N''첼시부츠'', 3, 1, NULL, NULL, N''NONE'', N''NONE'', NULL, NULL, 750),
(76, 74, N''CAT_076'', N''워커'', 3, 1, NULL, NULL, N''NONE'', N''NONE'', NULL, NULL, 760),
(77, 65, N''CAT_077'', N''샌들'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 770),
(78, 77, N''CAT_078'', N''샌들'', 3, 1, NULL, NULL, N''NONE'', N''NONE'', NULL, NULL, 780),
(79, 77, N''CAT_079'', N''슬리퍼'', 3, 1, NULL, NULL, N''NONE'', N''NONE'', NULL, NULL, 790),
(80, 77, N''CAT_080'', N''쪼리'', 3, 1, NULL, NULL, N''NONE'', N''NONE'', NULL, NULL, 800),
(81, NULL, N''ONE_PIECE'', N''일체형'', 1, 1, NULL, NULL, NULL, NULL, NULL, NULL, 810),
(82, 81, N''CAT_082'', N''원피스'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 820),
(83, 82, N''CAT_083'', N''미니'', 3, 1, 2, 1, N''NONE'', N''FIXED'', N''SKIRT_DRESS'', N''MINI'', 830),
(84, 82, N''CAT_084'', N''미디'', 3, 1, 2, 2, N''NONE'', N''FIXED'', N''SKIRT_DRESS'', N''MIDI'', 840),
(85, 82, N''CAT_085'', N''롱'', 3, 1, 2, 2, N''NONE'', N''FIXED'', N''SKIRT_DRESS'', N''LONG'', 850),
(86, 81, N''CAT_086'', N''점프슈트'', 2, 1, NULL, NULL, NULL, NULL, NULL, NULL, 860),
(87, 86, N''CAT_087'', N''점프슈트'', 3, 1, 3, 2, N''NONE'', N''NONE'', NULL, NULL, 870),
(88, 86, N''CAT_088'', N''오버롤'', 3, 1, 3, 2, N''NONE'', N''NONE'', NULL, NULL, 880);

INSERT INTO dbo.[CATEGORY_ROLE] ([category_id], [role_id], [is_default]) VALUES
(3, 1, 1),
(3, 2, 1),
(4, 1, 1),
(4, 2, 1),
(5, 1, 1),
(5, 2, 1),
(6, 2, 1),
(6, 1, 0),
(8, 1, 1),
(8, 2, 1),
(8, 3, 0),
(9, 1, 1),
(9, 2, 1),
(9, 3, 0),
(10, 1, 1),
(10, 2, 1),
(10, 3, 0),
(11, 3, 1),
(11, 4, 1),
(11, 2, 0),
(13, 2, 1),
(13, 3, 1),
(13, 1, 0),
(14, 2, 1),
(14, 3, 1),
(14, 1, 0),
(15, 1, 1),
(15, 2, 1),
(15, 3, 0),
(16, 3, 1),
(18, 2, 1),
(18, 3, 1),
(19, 2, 1),
(19, 3, 1),
(20, 3, 1),
(20, 4, 1),
(22, 3, 1),
(22, 4, 1),
(23, 3, 1),
(23, 4, 1),
(26, 4, 1),
(27, 4, 1),
(28, 4, 1),
(29, 4, 1),
(31, 4, 1),
(32, 4, 1),
(33, 4, 1),
(34, 4, 1),
(36, 4, 1),
(37, 4, 1),
(38, 4, 1),
(38, 3, 0),
(40, 4, 1),
(41, 4, 1),
(42, 4, 1),
(45, 5, 1),
(46, 5, 1),
(47, 5, 1),
(49, 5, 1),
(50, 5, 1),
(52, 5, 1),
(53, 5, 1),
(55, 5, 1),
(56, 5, 1),
(58, 5, 1),
(59, 5, 1),
(60, 5, 1),
(62, 5, 1),
(63, 5, 1),
(64, 5, 1),
(67, 6, 1),
(68, 6, 1),
(69, 6, 1),
(71, 6, 1),
(72, 6, 1),
(73, 6, 1),
(75, 6, 1),
(76, 6, 1),
(78, 6, 1),
(79, 6, 1),
(80, 6, 1),
(83, 7, 1),
(84, 7, 1),
(85, 7, 1),
(87, 7, 1),
(88, 7, 1);

INSERT INTO dbo.[COLOR] ([id], [code], [name], [hex], [hue_group], [lightness], [saturation], [quick_order], [active], [sort_order]) VALUES
(1, N''BLACK'', N''블랙'', N''#18191C'', N''NEUTRAL'', 10, 8, 1, 1, 10),
(2, N''CHARCOAL'', N''차콜'', N''#41454B'', N''NEUTRAL'', 27, 7, 4, 1, 20),
(3, N''GRAY'', N''그레이'', N''#898D93'', N''NEUTRAL'', 56, 4, 3, 1, 30),
(4, N''LIGHT_GRAY'', N''라이트그레이'', N''#D4D6DA'', N''NEUTRAL'', 84, 7, NULL, 1, 40),
(5, N''WHITE'', N''화이트'', N''#FFFFFF'', N''NEUTRAL'', 100, 0, 2, 1, 50),
(6, N''IVORY'', N''아이보리'', N''#FAF5E7'', N''EARTH'', 94, 66, 5, 1, 60),
(7, N''CREAM'', N''크림'', N''#F1E2BF'', N''EARTH'', 85, 64, NULL, 1, 70),
(8, N''BEIGE'', N''베이지'', N''#D6BE99'', N''EARTH'', 72, 43, 6, 1, 80),
(9, N''CAMEL'', N''카멜'', N''#B88852'', N''EARTH'', 52, 42, NULL, 1, 90),
(10, N''BROWN'', N''브라운'', N''#744B35'', N''EARTH'', 33, 37, 7, 1, 100),
(11, N''SKY_BLUE'', N''스카이블루'', N''#A6D3F2'', N''BLUE'', 80, 75, 9, 1, 110),
(12, N''BLUE'', N''블루'', N''#366BCC'', N''BLUE'', 51, 60, NULL, 1, 120),
(13, N''NAVY'', N''네이비'', N''#1C2B49'', N''BLUE'', 20, 45, 8, 1, 130),
(14, N''LIGHT_DENIM'', N''연청'', N''#A4BDD1'', N''BLUE'', 73, 33, NULL, 1, 140),
(15, N''MID_DENIM'', N''중청'', N''#557DA1'', N''BLUE'', 48, 31, 10, 1, 150),
(16, N''DARK_DENIM'', N''진청'', N''#294660'', N''BLUE'', 27, 40, NULL, 1, 160),
(17, N''MINT'', N''민트'', N''#A3DAC6'', N''GREEN'', 75, 43, NULL, 1, 170),
(18, N''GREEN'', N''그린'', N''#348558'', N''GREEN'', 36, 44, NULL, 1, 180),
(19, N''OLIVE'', N''올리브'', N''#777B42'', N''GREEN'', 37, 30, NULL, 1, 190),
(20, N''KHAKI'', N''카키'', N''#787357'', N''GREEN'', 41, 16, NULL, 1, 200),
(21, N''FOREST'', N''딥그린'', N''#214C3E'', N''GREEN'', 21, 39, NULL, 1, 210),
(22, N''PINK'', N''핑크'', N''#F1B3C5'', N''RED'', 82, 69, NULL, 1, 220),
(23, N''RED'', N''레드'', N''#CF3642'', N''RED'', 51, 61, NULL, 1, 230),
(24, N''BURGUNDY'', N''버건디'', N''#762538'', N''RED'', 30, 52, NULL, 1, 240),
(25, N''CORAL'', N''코랄'', N''#EF8273'', N''WARM'', 69, 79, NULL, 1, 250),
(26, N''ORANGE'', N''오렌지'', N''#E37931'', N''WARM'', 54, 76, NULL, 1, 260),
(27, N''MUSTARD'', N''머스타드'', N''#C69B31'', N''WARM'', 48, 60, NULL, 1, 270),
(28, N''YELLOW'', N''옐로우'', N''#F3D55C'', N''WARM'', 66, 86, NULL, 1, 280),
(29, N''LAVENDER'', N''라벤더'', N''#C5B5E6'', N''PURPLE'', 81, 49, NULL, 1, 290),
(30, N''PURPLE'', N''퍼플'', N''#7752A0'', N''PURPLE'', 47, 32, NULL, 1, 300);

INSERT INTO dbo.[PATTERN_TYPE] ([id], [code], [name], [default_strength], [active], [sort_order]) VALUES
(1, N''SOLID'', N''무지'', 0, 1, 10),
(2, N''STRIPE'', N''스트라이프'', 2, 1, 20),
(3, N''CHECK'', N''체크'', 2, 1, 30),
(4, N''DOT'', N''도트'', 2, 1, 40),
(5, N''GRAPHIC'', N''그래픽·프린팅'', 3, 1, 50),
(6, N''LOGO'', N''로고'', 1, 1, 60),
(7, N''FLORAL'', N''플라워'', 2, 1, 70),
(8, N''CAMOUFLAGE'', N''카모플라주'', 3, 1, 80),
(9, N''ANIMAL'', N''애니멀'', 3, 1, 90),
(10, N''ARGYLE'', N''아가일'', 2, 1, 100),
(11, N''GEOMETRIC'', N''기하학'', 2, 1, 110),
(12, N''OTHER'', N''기타'', 2, 1, 120);

INSERT INTO dbo.[MATERIAL_TYPE] ([id], [code], [name], [active], [sort_order]) VALUES
(1, N''COTTON'', N''면'', 1, 10),
(2, N''POLYESTER'', N''폴리에스터'', 1, 20),
(3, N''NYLON'', N''나일론'', 1, 30),
(4, N''WOOL'', N''울'', 1, 40),
(5, N''CASHMERE'', N''캐시미어'', 1, 50),
(6, N''LINEN'', N''린넨'', 1, 60),
(7, N''DENIM'', N''데님'', 1, 70),
(8, N''LEATHER'', N''가죽'', 1, 80),
(9, N''SUEDE'', N''스웨이드'', 1, 90),
(10, N''SILK'', N''실크'', 1, 100),
(11, N''ACRYLIC'', N''아크릴'', 1, 110),
(12, N''RAYON'', N''레이온'', 1, 120),
(13, N''FLEECE'', N''플리스'', 1, 130),
(14, N''OTHER'', N''기타'', 1, 140);

INSERT INTO dbo.[RULE_VERSION] ([version_name], [active], [config_json]) VALUES
(N''initial-01'', 0, N''{"weather":{"version":"weather-0.9","dry":10,"conditions":["RAIN","SNOW"],"fixedScores":{"UNKNOWN":5,"WATER_REPELLENT":8,"WATERPROOF":10},"noneByMaterial":{"COTTON":3,"POLYESTER":5,"NYLON":5,"WOOL":4,"CASHMERE":2,"LINEN":3,"DENIM":3,"LEATHER":3,"SUEDE":2,"SILK":2,"ACRYLIC":4,"RAYON":3,"FLEECE":4,"OTHER":5},"noneFallback":5},"pattern":[{"pattern_a":"SOLID","strength_a":"0","pattern_b":"SOLID","strength_b":"0","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"STRIPE","strength_b":"1","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"STRIPE","strength_b":"2","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"STRIPE","strength_b":"3","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"CHECK","strength_b":"1","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"CHECK","strength_b":"2","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"CHECK","strength_b":"3","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"DOT","strength_b":"1","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"DOT","strength_b":"2","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"DOT","strength_b":"3","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"GRAPHIC","strength_b":"1","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"GRAPHIC","strength_b":"2","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"GRAPHIC","strength_b":"3","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"LOGO","strength_b":"1","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"LOGO","strength_b":"2","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"LOGO","strength_b":"3","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"FLORAL","strength_b":"1","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"FLORAL","strength_b":"2","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"FLORAL","strength_b":"3","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"ANIMAL","strength_b":"1","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"ANIMAL","strength_b":"2","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"ANIMAL","strength_b":"3","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"ARGYLE","strength_b":"1","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"ARGYLE","strength_b":"2","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"ARGYLE","strength_b":"3","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"GEOMETRIC","strength_b":"1","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"GEOMETRIC","strength_b":"2","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"GEOMETRIC","strength_b":"3","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"OTHER","strength_b":"1","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"OTHER","strength_b":"2","points":"5"},{"pattern_a":"SOLID","strength_a":"0","pattern_b":"OTHER","strength_b":"3","points":"5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"STRIPE","strength_b":"1","points":"5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"STRIPE","strength_b":"2","points":"5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"STRIPE","strength_b":"3","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"CHECK","strength_b":"1","points":"5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"CHECK","strength_b":"2","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"CHECK","strength_b":"3","points":"4"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"DOT","strength_b":"1","points":"5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"DOT","strength_b":"2","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"DOT","strength_b":"3","points":"4"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"GRAPHIC","strength_b":"1","points":"5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"GRAPHIC","strength_b":"2","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"GRAPHIC","strength_b":"3","points":"4"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"LOGO","strength_b":"1","points":"5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"LOGO","strength_b":"2","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"LOGO","strength_b":"3","points":"4"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"FLORAL","strength_b":"1","points":"5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"FLORAL","strength_b":"2","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"FLORAL","strength_b":"3","points":"4"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"4"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"ANIMAL","strength_b":"1","points":"5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"ANIMAL","strength_b":"2","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"ANIMAL","strength_b":"3","points":"4"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"ARGYLE","strength_b":"1","points":"5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"ARGYLE","strength_b":"2","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"ARGYLE","strength_b":"3","points":"4"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"1","points":"5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"2","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"3","points":"4"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"OTHER","strength_b":"1","points":"5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"OTHER","strength_b":"2","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"1","pattern_b":"OTHER","strength_b":"3","points":"4"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"STRIPE","strength_b":"2","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"STRIPE","strength_b":"3","points":"4"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"CHECK","strength_b":"1","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"CHECK","strength_b":"2","points":"3.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"CHECK","strength_b":"3","points":"3"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"DOT","strength_b":"1","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"DOT","strength_b":"2","points":"3.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"DOT","strength_b":"3","points":"3"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"GRAPHIC","strength_b":"1","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"GRAPHIC","strength_b":"2","points":"3.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"GRAPHIC","strength_b":"3","points":"3"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"LOGO","strength_b":"1","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"LOGO","strength_b":"2","points":"3.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"LOGO","strength_b":"3","points":"3"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"FLORAL","strength_b":"1","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"FLORAL","strength_b":"2","points":"3.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"FLORAL","strength_b":"3","points":"3"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"3.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"3"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"ANIMAL","strength_b":"1","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"ANIMAL","strength_b":"2","points":"3.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"ANIMAL","strength_b":"3","points":"3"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"ARGYLE","strength_b":"1","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"ARGYLE","strength_b":"2","points":"3.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"ARGYLE","strength_b":"3","points":"3"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"1","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"2","points":"3.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"3","points":"3"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"OTHER","strength_b":"1","points":"4.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"OTHER","strength_b":"2","points":"3.5"},{"pattern_a":"STRIPE","strength_a":"2","pattern_b":"OTHER","strength_b":"3","points":"3"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"STRIPE","strength_b":"3","points":"3"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"CHECK","strength_b":"1","points":"4"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"CHECK","strength_b":"2","points":"3"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"CHECK","strength_b":"3","points":"2"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"DOT","strength_b":"1","points":"4"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"DOT","strength_b":"2","points":"3"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"DOT","strength_b":"3","points":"2"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"GRAPHIC","strength_b":"1","points":"4"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"GRAPHIC","strength_b":"2","points":"3"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"GRAPHIC","strength_b":"3","points":"2"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"LOGO","strength_b":"1","points":"4"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"LOGO","strength_b":"2","points":"3"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"LOGO","strength_b":"3","points":"2"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"FLORAL","strength_b":"1","points":"4"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"FLORAL","strength_b":"2","points":"3"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"FLORAL","strength_b":"3","points":"2"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"4"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"3"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"2"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"ANIMAL","strength_b":"1","points":"4"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"ANIMAL","strength_b":"2","points":"3"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"ANIMAL","strength_b":"3","points":"2"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"ARGYLE","strength_b":"1","points":"4"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"ARGYLE","strength_b":"2","points":"3"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"ARGYLE","strength_b":"3","points":"2"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"1","points":"4"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"2","points":"3"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"3","points":"2"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"OTHER","strength_b":"1","points":"4"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"OTHER","strength_b":"2","points":"3"},{"pattern_a":"STRIPE","strength_a":"3","pattern_b":"OTHER","strength_b":"3","points":"2"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"CHECK","strength_b":"1","points":"5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"CHECK","strength_b":"2","points":"5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"CHECK","strength_b":"3","points":"4.5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"DOT","strength_b":"1","points":"5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"DOT","strength_b":"2","points":"4.5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"DOT","strength_b":"3","points":"4"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"GRAPHIC","strength_b":"1","points":"5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"GRAPHIC","strength_b":"2","points":"4.5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"GRAPHIC","strength_b":"3","points":"4"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"LOGO","strength_b":"1","points":"5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"LOGO","strength_b":"2","points":"4.5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"LOGO","strength_b":"3","points":"4"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"FLORAL","strength_b":"1","points":"5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"FLORAL","strength_b":"2","points":"4.5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"FLORAL","strength_b":"3","points":"4"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"4.5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"4"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"ANIMAL","strength_b":"1","points":"5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"ANIMAL","strength_b":"2","points":"4.5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"ANIMAL","strength_b":"3","points":"4"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"ARGYLE","strength_b":"1","points":"5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"ARGYLE","strength_b":"2","points":"4.5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"ARGYLE","strength_b":"3","points":"4"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"1","points":"5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"2","points":"4.5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"3","points":"4"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"OTHER","strength_b":"1","points":"5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"OTHER","strength_b":"2","points":"4.5"},{"pattern_a":"CHECK","strength_a":"1","pattern_b":"OTHER","strength_b":"3","points":"4"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"CHECK","strength_b":"2","points":"4.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"CHECK","strength_b":"3","points":"4"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"DOT","strength_b":"1","points":"4.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"DOT","strength_b":"2","points":"3.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"DOT","strength_b":"3","points":"3"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"GRAPHIC","strength_b":"1","points":"4.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"GRAPHIC","strength_b":"2","points":"3.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"GRAPHIC","strength_b":"3","points":"3"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"LOGO","strength_b":"1","points":"4.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"LOGO","strength_b":"2","points":"3.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"LOGO","strength_b":"3","points":"3"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"FLORAL","strength_b":"1","points":"4.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"FLORAL","strength_b":"2","points":"3.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"FLORAL","strength_b":"3","points":"3"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"4.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"3.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"3"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"ANIMAL","strength_b":"1","points":"4.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"ANIMAL","strength_b":"2","points":"3.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"ANIMAL","strength_b":"3","points":"3"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"ARGYLE","strength_b":"1","points":"4.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"ARGYLE","strength_b":"2","points":"3.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"ARGYLE","strength_b":"3","points":"3"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"1","points":"4.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"2","points":"3.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"3","points":"3"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"OTHER","strength_b":"1","points":"4.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"OTHER","strength_b":"2","points":"3.5"},{"pattern_a":"CHECK","strength_a":"2","pattern_b":"OTHER","strength_b":"3","points":"3"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"CHECK","strength_b":"3","points":"3"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"DOT","strength_b":"1","points":"4"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"DOT","strength_b":"2","points":"3"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"DOT","strength_b":"3","points":"2"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"GRAPHIC","strength_b":"1","points":"4"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"GRAPHIC","strength_b":"2","points":"3"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"GRAPHIC","strength_b":"3","points":"2"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"LOGO","strength_b":"1","points":"4"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"LOGO","strength_b":"2","points":"3"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"LOGO","strength_b":"3","points":"2"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"FLORAL","strength_b":"1","points":"4"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"FLORAL","strength_b":"2","points":"3"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"FLORAL","strength_b":"3","points":"2"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"4"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"3"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"2"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"ANIMAL","strength_b":"1","points":"4"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"ANIMAL","strength_b":"2","points":"3"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"ANIMAL","strength_b":"3","points":"2"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"ARGYLE","strength_b":"1","points":"4"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"ARGYLE","strength_b":"2","points":"3"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"ARGYLE","strength_b":"3","points":"2"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"1","points":"4"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"2","points":"3"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"3","points":"2"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"OTHER","strength_b":"1","points":"4"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"OTHER","strength_b":"2","points":"3"},{"pattern_a":"CHECK","strength_a":"3","pattern_b":"OTHER","strength_b":"3","points":"2"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"DOT","strength_b":"1","points":"5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"DOT","strength_b":"2","points":"5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"DOT","strength_b":"3","points":"4.5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"GRAPHIC","strength_b":"1","points":"5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"GRAPHIC","strength_b":"2","points":"4.5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"GRAPHIC","strength_b":"3","points":"4"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"LOGO","strength_b":"1","points":"5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"LOGO","strength_b":"2","points":"4.5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"LOGO","strength_b":"3","points":"4"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"FLORAL","strength_b":"1","points":"5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"FLORAL","strength_b":"2","points":"4.5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"FLORAL","strength_b":"3","points":"4"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"4.5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"4"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"ANIMAL","strength_b":"1","points":"5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"ANIMAL","strength_b":"2","points":"4.5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"ANIMAL","strength_b":"3","points":"4"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"ARGYLE","strength_b":"1","points":"5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"ARGYLE","strength_b":"2","points":"4.5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"ARGYLE","strength_b":"3","points":"4"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"1","points":"5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"2","points":"4.5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"3","points":"4"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"OTHER","strength_b":"1","points":"5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"OTHER","strength_b":"2","points":"4.5"},{"pattern_a":"DOT","strength_a":"1","pattern_b":"OTHER","strength_b":"3","points":"4"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"DOT","strength_b":"2","points":"4.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"DOT","strength_b":"3","points":"4"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"GRAPHIC","strength_b":"1","points":"4.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"GRAPHIC","strength_b":"2","points":"3.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"GRAPHIC","strength_b":"3","points":"3"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"LOGO","strength_b":"1","points":"4.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"LOGO","strength_b":"2","points":"3.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"LOGO","strength_b":"3","points":"3"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"FLORAL","strength_b":"1","points":"4.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"FLORAL","strength_b":"2","points":"3.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"FLORAL","strength_b":"3","points":"3"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"4.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"3.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"3"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"ANIMAL","strength_b":"1","points":"4.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"ANIMAL","strength_b":"2","points":"3.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"ANIMAL","strength_b":"3","points":"3"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"ARGYLE","strength_b":"1","points":"4.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"ARGYLE","strength_b":"2","points":"3.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"ARGYLE","strength_b":"3","points":"3"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"1","points":"4.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"2","points":"3.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"3","points":"3"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"OTHER","strength_b":"1","points":"4.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"OTHER","strength_b":"2","points":"3.5"},{"pattern_a":"DOT","strength_a":"2","pattern_b":"OTHER","strength_b":"3","points":"3"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"DOT","strength_b":"3","points":"3"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"GRAPHIC","strength_b":"1","points":"4"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"GRAPHIC","strength_b":"2","points":"3"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"GRAPHIC","strength_b":"3","points":"2"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"LOGO","strength_b":"1","points":"4"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"LOGO","strength_b":"2","points":"3"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"LOGO","strength_b":"3","points":"2"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"FLORAL","strength_b":"1","points":"4"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"FLORAL","strength_b":"2","points":"3"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"FLORAL","strength_b":"3","points":"2"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"4"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"3"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"2"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"ANIMAL","strength_b":"1","points":"4"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"ANIMAL","strength_b":"2","points":"3"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"ANIMAL","strength_b":"3","points":"2"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"ARGYLE","strength_b":"1","points":"4"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"ARGYLE","strength_b":"2","points":"3"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"ARGYLE","strength_b":"3","points":"2"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"1","points":"4"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"2","points":"3"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"3","points":"2"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"OTHER","strength_b":"1","points":"4"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"OTHER","strength_b":"2","points":"3"},{"pattern_a":"DOT","strength_a":"3","pattern_b":"OTHER","strength_b":"3","points":"2"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"GRAPHIC","strength_b":"1","points":"5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"GRAPHIC","strength_b":"2","points":"5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"GRAPHIC","strength_b":"3","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"LOGO","strength_b":"1","points":"5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"LOGO","strength_b":"2","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"LOGO","strength_b":"3","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"FLORAL","strength_b":"1","points":"5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"FLORAL","strength_b":"2","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"FLORAL","strength_b":"3","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"ANIMAL","strength_b":"1","points":"5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"ANIMAL","strength_b":"2","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"ANIMAL","strength_b":"3","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"ARGYLE","strength_b":"1","points":"5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"ARGYLE","strength_b":"2","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"ARGYLE","strength_b":"3","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"1","points":"5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"2","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"3","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"OTHER","strength_b":"1","points":"5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"OTHER","strength_b":"2","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"1","pattern_b":"OTHER","strength_b":"3","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"GRAPHIC","strength_b":"2","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"GRAPHIC","strength_b":"3","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"LOGO","strength_b":"1","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"LOGO","strength_b":"2","points":"3.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"LOGO","strength_b":"3","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"FLORAL","strength_b":"1","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"FLORAL","strength_b":"2","points":"3.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"FLORAL","strength_b":"3","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"3.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"ANIMAL","strength_b":"1","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"ANIMAL","strength_b":"2","points":"3.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"ANIMAL","strength_b":"3","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"ARGYLE","strength_b":"1","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"ARGYLE","strength_b":"2","points":"3.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"ARGYLE","strength_b":"3","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"1","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"2","points":"3.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"3","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"OTHER","strength_b":"1","points":"4.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"OTHER","strength_b":"2","points":"3.5"},{"pattern_a":"GRAPHIC","strength_a":"2","pattern_b":"OTHER","strength_b":"3","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"GRAPHIC","strength_b":"3","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"LOGO","strength_b":"1","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"LOGO","strength_b":"2","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"LOGO","strength_b":"3","points":"2"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"FLORAL","strength_b":"1","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"FLORAL","strength_b":"2","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"FLORAL","strength_b":"3","points":"2"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"2"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"ANIMAL","strength_b":"1","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"ANIMAL","strength_b":"2","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"ANIMAL","strength_b":"3","points":"2"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"ARGYLE","strength_b":"1","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"ARGYLE","strength_b":"2","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"ARGYLE","strength_b":"3","points":"2"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"1","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"2","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"3","points":"2"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"OTHER","strength_b":"1","points":"4"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"OTHER","strength_b":"2","points":"3"},{"pattern_a":"GRAPHIC","strength_a":"3","pattern_b":"OTHER","strength_b":"3","points":"2"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"LOGO","strength_b":"1","points":"5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"LOGO","strength_b":"2","points":"5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"LOGO","strength_b":"3","points":"4.5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"FLORAL","strength_b":"1","points":"5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"FLORAL","strength_b":"2","points":"4.5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"FLORAL","strength_b":"3","points":"4"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"4.5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"4"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"ANIMAL","strength_b":"1","points":"5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"ANIMAL","strength_b":"2","points":"4.5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"ANIMAL","strength_b":"3","points":"4"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"ARGYLE","strength_b":"1","points":"5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"ARGYLE","strength_b":"2","points":"4.5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"ARGYLE","strength_b":"3","points":"4"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"1","points":"5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"2","points":"4.5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"3","points":"4"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"OTHER","strength_b":"1","points":"5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"OTHER","strength_b":"2","points":"4.5"},{"pattern_a":"LOGO","strength_a":"1","pattern_b":"OTHER","strength_b":"3","points":"4"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"LOGO","strength_b":"2","points":"4.5"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"LOGO","strength_b":"3","points":"4"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"FLORAL","strength_b":"1","points":"4.5"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"FLORAL","strength_b":"2","points":"3.5"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"FLORAL","strength_b":"3","points":"3"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"4.5"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"3.5"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"3"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"ANIMAL","strength_b":"1","points":"4.5"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"ANIMAL","strength_b":"2","points":"3.5"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"ANIMAL","strength_b":"3","points":"3"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"ARGYLE","strength_b":"1","points":"4.5"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"ARGYLE","strength_b":"2","points":"3.5"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"ARGYLE","strength_b":"3","points":"3"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"1","points":"4.5"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"2","points":"3.5"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"3","points":"3"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"OTHER","strength_b":"1","points":"4.5"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"OTHER","strength_b":"2","points":"3.5"},{"pattern_a":"LOGO","strength_a":"2","pattern_b":"OTHER","strength_b":"3","points":"3"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"LOGO","strength_b":"3","points":"3"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"FLORAL","strength_b":"1","points":"4"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"FLORAL","strength_b":"2","points":"3"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"FLORAL","strength_b":"3","points":"2"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"4"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"3"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"2"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"ANIMAL","strength_b":"1","points":"4"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"ANIMAL","strength_b":"2","points":"3"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"ANIMAL","strength_b":"3","points":"2"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"ARGYLE","strength_b":"1","points":"4"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"ARGYLE","strength_b":"2","points":"3"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"ARGYLE","strength_b":"3","points":"2"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"1","points":"4"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"2","points":"3"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"3","points":"2"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"OTHER","strength_b":"1","points":"4"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"OTHER","strength_b":"2","points":"3"},{"pattern_a":"LOGO","strength_a":"3","pattern_b":"OTHER","strength_b":"3","points":"2"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"FLORAL","strength_b":"1","points":"5"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"FLORAL","strength_b":"2","points":"5"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"FLORAL","strength_b":"3","points":"4.5"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"5"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"4.5"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"4"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"ANIMAL","strength_b":"1","points":"5"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"ANIMAL","strength_b":"2","points":"4.5"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"ANIMAL","strength_b":"3","points":"4"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"ARGYLE","strength_b":"1","points":"5"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"ARGYLE","strength_b":"2","points":"4.5"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"ARGYLE","strength_b":"3","points":"4"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"1","points":"5"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"2","points":"4.5"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"3","points":"4"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"OTHER","strength_b":"1","points":"5"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"OTHER","strength_b":"2","points":"4.5"},{"pattern_a":"FLORAL","strength_a":"1","pattern_b":"OTHER","strength_b":"3","points":"4"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"FLORAL","strength_b":"2","points":"4.5"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"FLORAL","strength_b":"3","points":"4"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"4.5"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"3.5"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"3"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"ANIMAL","strength_b":"1","points":"4.5"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"ANIMAL","strength_b":"2","points":"3.5"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"ANIMAL","strength_b":"3","points":"3"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"ARGYLE","strength_b":"1","points":"4.5"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"ARGYLE","strength_b":"2","points":"3.5"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"ARGYLE","strength_b":"3","points":"3"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"1","points":"4.5"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"2","points":"3.5"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"3","points":"3"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"OTHER","strength_b":"1","points":"4.5"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"OTHER","strength_b":"2","points":"3.5"},{"pattern_a":"FLORAL","strength_a":"2","pattern_b":"OTHER","strength_b":"3","points":"3"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"FLORAL","strength_b":"3","points":"3"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"4"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"3"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"2"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"ANIMAL","strength_b":"1","points":"4"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"ANIMAL","strength_b":"2","points":"3"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"ANIMAL","strength_b":"3","points":"2"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"ARGYLE","strength_b":"1","points":"4"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"ARGYLE","strength_b":"2","points":"3"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"ARGYLE","strength_b":"3","points":"2"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"1","points":"4"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"2","points":"3"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"3","points":"2"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"OTHER","strength_b":"1","points":"4"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"OTHER","strength_b":"2","points":"3"},{"pattern_a":"FLORAL","strength_a":"3","pattern_b":"OTHER","strength_b":"3","points":"2"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"1","points":"5"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"5"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"4.5"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"ANIMAL","strength_b":"1","points":"5"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"ANIMAL","strength_b":"2","points":"4.5"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"ANIMAL","strength_b":"3","points":"4"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"ARGYLE","strength_b":"1","points":"5"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"ARGYLE","strength_b":"2","points":"4.5"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"ARGYLE","strength_b":"3","points":"4"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"1","points":"5"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"2","points":"4.5"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"3","points":"4"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"OTHER","strength_b":"1","points":"5"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"OTHER","strength_b":"2","points":"4.5"},{"pattern_a":"CAMOUFLAGE","strength_a":"1","pattern_b":"OTHER","strength_b":"3","points":"4"},{"pattern_a":"CAMOUFLAGE","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"2","points":"4.5"},{"pattern_a":"CAMOUFLAGE","strength_a":"2","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"4"},{"pattern_a":"CAMOUFLAGE","strength_a":"2","pattern_b":"ANIMAL","strength_b":"1","points":"4.5"},{"pattern_a":"CAMOUFLAGE","strength_a":"2","pattern_b":"ANIMAL","strength_b":"2","points":"3.5"},{"pattern_a":"CAMOUFLAGE","strength_a":"2","pattern_b":"ANIMAL","strength_b":"3","points":"3"},{"pattern_a":"CAMOUFLAGE","strength_a":"2","pattern_b":"ARGYLE","strength_b":"1","points":"4.5"},{"pattern_a":"CAMOUFLAGE","strength_a":"2","pattern_b":"ARGYLE","strength_b":"2","points":"3.5"},{"pattern_a":"CAMOUFLAGE","strength_a":"2","pattern_b":"ARGYLE","strength_b":"3","points":"3"},{"pattern_a":"CAMOUFLAGE","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"1","points":"4.5"},{"pattern_a":"CAMOUFLAGE","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"2","points":"3.5"},{"pattern_a":"CAMOUFLAGE","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"3","points":"3"},{"pattern_a":"CAMOUFLAGE","strength_a":"2","pattern_b":"OTHER","strength_b":"1","points":"4.5"},{"pattern_a":"CAMOUFLAGE","strength_a":"2","pattern_b":"OTHER","strength_b":"2","points":"3.5"},{"pattern_a":"CAMOUFLAGE","strength_a":"2","pattern_b":"OTHER","strength_b":"3","points":"3"},{"pattern_a":"CAMOUFLAGE","strength_a":"3","pattern_b":"CAMOUFLAGE","strength_b":"3","points":"3"},{"pattern_a":"CAMOUFLAGE","strength_a":"3","pattern_b":"ANIMAL","strength_b":"1","points":"4"},{"pattern_a":"CAMOUFLAGE","strength_a":"3","pattern_b":"ANIMAL","strength_b":"2","points":"3"},{"pattern_a":"CAMOUFLAGE","strength_a":"3","pattern_b":"ANIMAL","strength_b":"3","points":"2"},{"pattern_a":"CAMOUFLAGE","strength_a":"3","pattern_b":"ARGYLE","strength_b":"1","points":"4"},{"pattern_a":"CAMOUFLAGE","strength_a":"3","pattern_b":"ARGYLE","strength_b":"2","points":"3"},{"pattern_a":"CAMOUFLAGE","strength_a":"3","pattern_b":"ARGYLE","strength_b":"3","points":"2"},{"pattern_a":"CAMOUFLAGE","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"1","points":"4"},{"pattern_a":"CAMOUFLAGE","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"2","points":"3"},{"pattern_a":"CAMOUFLAGE","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"3","points":"2"},{"pattern_a":"CAMOUFLAGE","strength_a":"3","pattern_b":"OTHER","strength_b":"1","points":"4"},{"pattern_a":"CAMOUFLAGE","strength_a":"3","pattern_b":"OTHER","strength_b":"2","points":"3"},{"pattern_a":"CAMOUFLAGE","strength_a":"3","pattern_b":"OTHER","strength_b":"3","points":"2"},{"pattern_a":"ANIMAL","strength_a":"1","pattern_b":"ANIMAL","strength_b":"1","points":"5"},{"pattern_a":"ANIMAL","strength_a":"1","pattern_b":"ANIMAL","strength_b":"2","points":"5"},{"pattern_a":"ANIMAL","strength_a":"1","pattern_b":"ANIMAL","strength_b":"3","points":"4.5"},{"pattern_a":"ANIMAL","strength_a":"1","pattern_b":"ARGYLE","strength_b":"1","points":"5"},{"pattern_a":"ANIMAL","strength_a":"1","pattern_b":"ARGYLE","strength_b":"2","points":"4.5"},{"pattern_a":"ANIMAL","strength_a":"1","pattern_b":"ARGYLE","strength_b":"3","points":"4"},{"pattern_a":"ANIMAL","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"1","points":"5"},{"pattern_a":"ANIMAL","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"2","points":"4.5"},{"pattern_a":"ANIMAL","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"3","points":"4"},{"pattern_a":"ANIMAL","strength_a":"1","pattern_b":"OTHER","strength_b":"1","points":"5"},{"pattern_a":"ANIMAL","strength_a":"1","pattern_b":"OTHER","strength_b":"2","points":"4.5"},{"pattern_a":"ANIMAL","strength_a":"1","pattern_b":"OTHER","strength_b":"3","points":"4"},{"pattern_a":"ANIMAL","strength_a":"2","pattern_b":"ANIMAL","strength_b":"2","points":"4.5"},{"pattern_a":"ANIMAL","strength_a":"2","pattern_b":"ANIMAL","strength_b":"3","points":"4"},{"pattern_a":"ANIMAL","strength_a":"2","pattern_b":"ARGYLE","strength_b":"1","points":"4.5"},{"pattern_a":"ANIMAL","strength_a":"2","pattern_b":"ARGYLE","strength_b":"2","points":"3.5"},{"pattern_a":"ANIMAL","strength_a":"2","pattern_b":"ARGYLE","strength_b":"3","points":"3"},{"pattern_a":"ANIMAL","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"1","points":"4.5"},{"pattern_a":"ANIMAL","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"2","points":"3.5"},{"pattern_a":"ANIMAL","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"3","points":"3"},{"pattern_a":"ANIMAL","strength_a":"2","pattern_b":"OTHER","strength_b":"1","points":"4.5"},{"pattern_a":"ANIMAL","strength_a":"2","pattern_b":"OTHER","strength_b":"2","points":"3.5"},{"pattern_a":"ANIMAL","strength_a":"2","pattern_b":"OTHER","strength_b":"3","points":"3"},{"pattern_a":"ANIMAL","strength_a":"3","pattern_b":"ANIMAL","strength_b":"3","points":"3"},{"pattern_a":"ANIMAL","strength_a":"3","pattern_b":"ARGYLE","strength_b":"1","points":"4"},{"pattern_a":"ANIMAL","strength_a":"3","pattern_b":"ARGYLE","strength_b":"2","points":"3"},{"pattern_a":"ANIMAL","strength_a":"3","pattern_b":"ARGYLE","strength_b":"3","points":"2"},{"pattern_a":"ANIMAL","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"1","points":"4"},{"pattern_a":"ANIMAL","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"2","points":"3"},{"pattern_a":"ANIMAL","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"3","points":"2"},{"pattern_a":"ANIMAL","strength_a":"3","pattern_b":"OTHER","strength_b":"1","points":"4"},{"pattern_a":"ANIMAL","strength_a":"3","pattern_b":"OTHER","strength_b":"2","points":"3"},{"pattern_a":"ANIMAL","strength_a":"3","pattern_b":"OTHER","strength_b":"3","points":"2"},{"pattern_a":"ARGYLE","strength_a":"1","pattern_b":"ARGYLE","strength_b":"1","points":"5"},{"pattern_a":"ARGYLE","strength_a":"1","pattern_b":"ARGYLE","strength_b":"2","points":"5"},{"pattern_a":"ARGYLE","strength_a":"1","pattern_b":"ARGYLE","strength_b":"3","points":"4.5"},{"pattern_a":"ARGYLE","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"1","points":"5"},{"pattern_a":"ARGYLE","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"2","points":"4.5"},{"pattern_a":"ARGYLE","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"3","points":"4"},{"pattern_a":"ARGYLE","strength_a":"1","pattern_b":"OTHER","strength_b":"1","points":"5"},{"pattern_a":"ARGYLE","strength_a":"1","pattern_b":"OTHER","strength_b":"2","points":"4.5"},{"pattern_a":"ARGYLE","strength_a":"1","pattern_b":"OTHER","strength_b":"3","points":"4"},{"pattern_a":"ARGYLE","strength_a":"2","pattern_b":"ARGYLE","strength_b":"2","points":"4.5"},{"pattern_a":"ARGYLE","strength_a":"2","pattern_b":"ARGYLE","strength_b":"3","points":"4"},{"pattern_a":"ARGYLE","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"1","points":"4.5"},{"pattern_a":"ARGYLE","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"2","points":"3.5"},{"pattern_a":"ARGYLE","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"3","points":"3"},{"pattern_a":"ARGYLE","strength_a":"2","pattern_b":"OTHER","strength_b":"1","points":"4.5"},{"pattern_a":"ARGYLE","strength_a":"2","pattern_b":"OTHER","strength_b":"2","points":"3.5"},{"pattern_a":"ARGYLE","strength_a":"2","pattern_b":"OTHER","strength_b":"3","points":"3"},{"pattern_a":"ARGYLE","strength_a":"3","pattern_b":"ARGYLE","strength_b":"3","points":"3"},{"pattern_a":"ARGYLE","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"1","points":"4"},{"pattern_a":"ARGYLE","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"2","points":"3"},{"pattern_a":"ARGYLE","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"3","points":"2"},{"pattern_a":"ARGYLE","strength_a":"3","pattern_b":"OTHER","strength_b":"1","points":"4"},{"pattern_a":"ARGYLE","strength_a":"3","pattern_b":"OTHER","strength_b":"2","points":"3"},{"pattern_a":"ARGYLE","strength_a":"3","pattern_b":"OTHER","strength_b":"3","points":"2"},{"pattern_a":"GEOMETRIC","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"1","points":"5"},{"pattern_a":"GEOMETRIC","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"2","points":"5"},{"pattern_a":"GEOMETRIC","strength_a":"1","pattern_b":"GEOMETRIC","strength_b":"3","points":"4.5"},{"pattern_a":"GEOMETRIC","strength_a":"1","pattern_b":"OTHER","strength_b":"1","points":"5"},{"pattern_a":"GEOMETRIC","strength_a":"1","pattern_b":"OTHER","strength_b":"2","points":"4.5"},{"pattern_a":"GEOMETRIC","strength_a":"1","pattern_b":"OTHER","strength_b":"3","points":"4"},{"pattern_a":"GEOMETRIC","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"2","points":"4.5"},{"pattern_a":"GEOMETRIC","strength_a":"2","pattern_b":"GEOMETRIC","strength_b":"3","points":"4"},{"pattern_a":"GEOMETRIC","strength_a":"2","pattern_b":"OTHER","strength_b":"1","points":"4.5"},{"pattern_a":"GEOMETRIC","strength_a":"2","pattern_b":"OTHER","strength_b":"2","points":"3.5"},{"pattern_a":"GEOMETRIC","strength_a":"2","pattern_b":"OTHER","strength_b":"3","points":"3"},{"pattern_a":"GEOMETRIC","strength_a":"3","pattern_b":"GEOMETRIC","strength_b":"3","points":"3"},{"pattern_a":"GEOMETRIC","strength_a":"3","pattern_b":"OTHER","strength_b":"1","points":"4"},{"pattern_a":"GEOMETRIC","strength_a":"3","pattern_b":"OTHER","strength_b":"2","points":"3"},{"pattern_a":"GEOMETRIC","strength_a":"3","pattern_b":"OTHER","strength_b":"3","points":"2"},{"pattern_a":"OTHER","strength_a":"1","pattern_b":"OTHER","strength_b":"1","points":"5"},{"pattern_a":"OTHER","strength_a":"1","pattern_b":"OTHER","strength_b":"2","points":"4.5"},{"pattern_a":"OTHER","strength_a":"1","pattern_b":"OTHER","strength_b":"3","points":"4"},{"pattern_a":"OTHER","strength_a":"2","pattern_b":"OTHER","strength_b":"2","points":"3.5"},{"pattern_a":"OTHER","strength_a":"2","pattern_b":"OTHER","strength_b":"3","points":"3"},{"pattern_a":"OTHER","strength_a":"3","pattern_b":"OTHER","strength_b":"3","points":"2"}],"algorithm":"rank-1"}'');

DECLARE @vid BIGINT = CONVERT(BIGINT, SCOPE_IDENTITY());

INSERT INTO dbo.[RULE_WEIGHT] ([version_id], [factor], [points]) VALUES
(@vid, N''COLOR'', 20),
(@vid, N''TONE'', 10),
(@vid, N''TEMPERATURE'', 20),
(@vid, N''STYLE'', 20),
(@vid, N''FIT'', 15),
(@vid, N''WEATHER'', 10),
(@vid, N''PATTERN'', 5);

INSERT INTO dbo.[COLOR_PAIR] ([version_id], [color_a_id], [color_b_id], [score]) VALUES
(@vid, 1, 1, 9),
(@vid, 1, 2, 9),
(@vid, 1, 3, 9),
(@vid, 1, 4, 9),
(@vid, 1, 5, 9),
(@vid, 1, 6, 9),
(@vid, 1, 7, 9),
(@vid, 1, 8, 9),
(@vid, 1, 9, 9),
(@vid, 1, 10, 9),
(@vid, 1, 11, 9),
(@vid, 1, 12, 9),
(@vid, 1, 13, 9),
(@vid, 1, 14, 9),
(@vid, 1, 15, 9),
(@vid, 1, 16, 9),
(@vid, 1, 17, 9),
(@vid, 1, 18, 9),
(@vid, 1, 19, 9),
(@vid, 1, 20, 9),
(@vid, 1, 21, 9),
(@vid, 1, 22, 9),
(@vid, 1, 23, 9),
(@vid, 1, 24, 9),
(@vid, 1, 25, 9),
(@vid, 1, 26, 9),
(@vid, 1, 27, 9),
(@vid, 1, 28, 9),
(@vid, 1, 29, 9),
(@vid, 1, 30, 9),
(@vid, 2, 2, 9),
(@vid, 2, 3, 9),
(@vid, 2, 4, 9),
(@vid, 2, 5, 9),
(@vid, 2, 6, 9),
(@vid, 2, 7, 9),
(@vid, 2, 8, 9),
(@vid, 2, 9, 9),
(@vid, 2, 10, 9),
(@vid, 2, 11, 9),
(@vid, 2, 12, 9),
(@vid, 2, 13, 9),
(@vid, 2, 14, 9),
(@vid, 2, 15, 9),
(@vid, 2, 16, 9),
(@vid, 2, 17, 9),
(@vid, 2, 18, 9),
(@vid, 2, 19, 9),
(@vid, 2, 20, 9),
(@vid, 2, 21, 9),
(@vid, 2, 22, 9),
(@vid, 2, 23, 9),
(@vid, 2, 24, 9),
(@vid, 2, 25, 9),
(@vid, 2, 26, 9),
(@vid, 2, 27, 9),
(@vid, 2, 28, 9),
(@vid, 2, 29, 9),
(@vid, 2, 30, 9),
(@vid, 3, 3, 9),
(@vid, 3, 4, 9),
(@vid, 3, 5, 9),
(@vid, 3, 6, 9),
(@vid, 3, 7, 9),
(@vid, 3, 8, 9),
(@vid, 3, 9, 9),
(@vid, 3, 10, 9),
(@vid, 3, 11, 9),
(@vid, 3, 12, 9),
(@vid, 3, 13, 9),
(@vid, 3, 14, 9),
(@vid, 3, 15, 9),
(@vid, 3, 16, 9),
(@vid, 3, 17, 9),
(@vid, 3, 18, 9),
(@vid, 3, 19, 9),
(@vid, 3, 20, 9),
(@vid, 3, 21, 9),
(@vid, 3, 22, 9),
(@vid, 3, 23, 9),
(@vid, 3, 24, 9),
(@vid, 3, 25, 9),
(@vid, 3, 26, 9),
(@vid, 3, 27, 9),
(@vid, 3, 28, 9),
(@vid, 3, 29, 9),
(@vid, 3, 30, 9),
(@vid, 4, 4, 9),
(@vid, 4, 5, 9),
(@vid, 4, 6, 9),
(@vid, 4, 7, 9),
(@vid, 4, 8, 9),
(@vid, 4, 9, 9),
(@vid, 4, 10, 9),
(@vid, 4, 11, 9),
(@vid, 4, 12, 9),
(@vid, 4, 13, 9),
(@vid, 4, 14, 9),
(@vid, 4, 15, 9),
(@vid, 4, 16, 9),
(@vid, 4, 17, 9),
(@vid, 4, 18, 9),
(@vid, 4, 19, 9),
(@vid, 4, 20, 9),
(@vid, 4, 21, 9),
(@vid, 4, 22, 9),
(@vid, 4, 23, 9),
(@vid, 4, 24, 9),
(@vid, 4, 25, 9),
(@vid, 4, 26, 9),
(@vid, 4, 27, 9),
(@vid, 4, 28, 9),
(@vid, 4, 29, 9),
(@vid, 4, 30, 9),
(@vid, 5, 5, 9),
(@vid, 5, 6, 9),
(@vid, 5, 7, 9),
(@vid, 5, 8, 9),
(@vid, 5, 9, 9),
(@vid, 5, 10, 9),
(@vid, 5, 11, 9),
(@vid, 5, 12, 9),
(@vid, 5, 13, 9),
(@vid, 5, 14, 9),
(@vid, 5, 15, 9),
(@vid, 5, 16, 9),
(@vid, 5, 17, 9),
(@vid, 5, 18, 9),
(@vid, 5, 19, 9),
(@vid, 5, 20, 9),
(@vid, 5, 21, 9),
(@vid, 5, 22, 9),
(@vid, 5, 23, 9),
(@vid, 5, 24, 9),
(@vid, 5, 25, 9),
(@vid, 5, 26, 9),
(@vid, 5, 27, 9),
(@vid, 5, 28, 9),
(@vid, 5, 29, 9),
(@vid, 5, 30, 9),
(@vid, 6, 6, 9),
(@vid, 6, 7, 9),
(@vid, 6, 8, 9),
(@vid, 6, 9, 9),
(@vid, 6, 10, 9),
(@vid, 6, 11, 9),
(@vid, 6, 12, 9),
(@vid, 6, 13, 9),
(@vid, 6, 14, 9),
(@vid, 6, 15, 9),
(@vid, 6, 16, 9),
(@vid, 6, 17, 9),
(@vid, 6, 18, 9),
(@vid, 6, 19, 9),
(@vid, 6, 20, 9),
(@vid, 6, 21, 9),
(@vid, 6, 22, 7),
(@vid, 6, 23, 7),
(@vid, 6, 24, 7),
(@vid, 6, 25, 7),
(@vid, 6, 26, 7),
(@vid, 6, 27, 7),
(@vid, 6, 28, 7),
(@vid, 6, 29, 7),
(@vid, 6, 30, 7),
(@vid, 7, 7, 9),
(@vid, 7, 8, 9),
(@vid, 7, 9, 9),
(@vid, 7, 10, 9),
(@vid, 7, 11, 9),
(@vid, 7, 12, 9),
(@vid, 7, 13, 9),
(@vid, 7, 14, 9),
(@vid, 7, 15, 9),
(@vid, 7, 16, 9),
(@vid, 7, 17, 9),
(@vid, 7, 18, 9),
(@vid, 7, 19, 9),
(@vid, 7, 20, 9),
(@vid, 7, 21, 9),
(@vid, 7, 22, 7),
(@vid, 7, 23, 7),
(@vid, 7, 24, 7),
(@vid, 7, 25, 7),
(@vid, 7, 26, 7),
(@vid, 7, 27, 7),
(@vid, 7, 28, 7),
(@vid, 7, 29, 7),
(@vid, 7, 30, 7),
(@vid, 8, 8, 9),
(@vid, 8, 9, 9),
(@vid, 8, 10, 9),
(@vid, 8, 11, 9),
(@vid, 8, 12, 9),
(@vid, 8, 13, 9),
(@vid, 8, 14, 9),
(@vid, 8, 15, 9),
(@vid, 8, 16, 9),
(@vid, 8, 17, 9),
(@vid, 8, 18, 9),
(@vid, 8, 19, 9),
(@vid, 8, 20, 9),
(@vid, 8, 21, 9),
(@vid, 8, 22, 7),
(@vid, 8, 23, 7),
(@vid, 8, 24, 7),
(@vid, 8, 25, 7),
(@vid, 8, 26, 7),
(@vid, 8, 27, 7),
(@vid, 8, 28, 7),
(@vid, 8, 29, 7),
(@vid, 8, 30, 7),
(@vid, 9, 9, 9),
(@vid, 9, 10, 9),
(@vid, 9, 11, 9),
(@vid, 9, 12, 9),
(@vid, 9, 13, 9),
(@vid, 9, 14, 9),
(@vid, 9, 15, 9),
(@vid, 9, 16, 9),
(@vid, 9, 17, 9),
(@vid, 9, 18, 9),
(@vid, 9, 19, 9),
(@vid, 9, 20, 9),
(@vid, 9, 21, 9),
(@vid, 9, 22, 7),
(@vid, 9, 23, 7),
(@vid, 9, 24, 7),
(@vid, 9, 25, 7),
(@vid, 9, 26, 7),
(@vid, 9, 27, 7),
(@vid, 9, 28, 7),
(@vid, 9, 29, 7),
(@vid, 9, 30, 7),
(@vid, 10, 10, 9),
(@vid, 10, 11, 9),
(@vid, 10, 12, 9),
(@vid, 10, 13, 9),
(@vid, 10, 14, 9),
(@vid, 10, 15, 9),
(@vid, 10, 16, 9),
(@vid, 10, 17, 9),
(@vid, 10, 18, 9),
(@vid, 10, 19, 9),
(@vid, 10, 20, 9),
(@vid, 10, 21, 9),
(@vid, 10, 22, 7),
(@vid, 10, 23, 7),
(@vid, 10, 24, 7),
(@vid, 10, 25, 7),
(@vid, 10, 26, 7),
(@vid, 10, 27, 7),
(@vid, 10, 28, 7),
(@vid, 10, 29, 7),
(@vid, 10, 30, 7),
(@vid, 11, 11, 9),
(@vid, 11, 12, 9),
(@vid, 11, 13, 9),
(@vid, 11, 14, 9),
(@vid, 11, 15, 9),
(@vid, 11, 16, 9),
(@vid, 11, 17, 7),
(@vid, 11, 18, 7),
(@vid, 11, 19, 7),
(@vid, 11, 20, 7),
(@vid, 11, 21, 7),
(@vid, 11, 22, 7),
(@vid, 11, 23, 7),
(@vid, 11, 24, 7),
(@vid, 11, 25, 7),
(@vid, 11, 26, 7),
(@vid, 11, 27, 7),
(@vid, 11, 28, 7),
(@vid, 11, 29, 7),
(@vid, 11, 30, 7),
(@vid, 12, 12, 9),
(@vid, 12, 13, 9),
(@vid, 12, 14, 9),
(@vid, 12, 15, 9),
(@vid, 12, 16, 9),
(@vid, 12, 17, 7),
(@vid, 12, 18, 7),
(@vid, 12, 19, 7),
(@vid, 12, 20, 7),
(@vid, 12, 21, 7),
(@vid, 12, 22, 7),
(@vid, 12, 23, 7),
(@vid, 12, 24, 7),
(@vid, 12, 25, 7),
(@vid, 12, 26, 7),
(@vid, 12, 27, 7),
(@vid, 12, 28, 7),
(@vid, 12, 29, 7),
(@vid, 12, 30, 7),
(@vid, 13, 13, 9),
(@vid, 13, 14, 9),
(@vid, 13, 15, 9),
(@vid, 13, 16, 9),
(@vid, 13, 17, 7),
(@vid, 13, 18, 7),
(@vid, 13, 19, 7),
(@vid, 13, 20, 7),
(@vid, 13, 21, 7),
(@vid, 13, 22, 7),
(@vid, 13, 23, 7),
(@vid, 13, 24, 7),
(@vid, 13, 25, 7),
(@vid, 13, 26, 7),
(@vid, 13, 27, 7),
(@vid, 13, 28, 7),
(@vid, 13, 29, 7),
(@vid, 13, 30, 7),
(@vid, 14, 14, 9),
(@vid, 14, 15, 9),
(@vid, 14, 16, 9),
(@vid, 14, 17, 7),
(@vid, 14, 18, 7),
(@vid, 14, 19, 7),
(@vid, 14, 20, 7),
(@vid, 14, 21, 7),
(@vid, 14, 22, 7),
(@vid, 14, 23, 7),
(@vid, 14, 24, 7),
(@vid, 14, 25, 7),
(@vid, 14, 26, 7),
(@vid, 14, 27, 7),
(@vid, 14, 28, 7),
(@vid, 14, 29, 7),
(@vid, 14, 30, 7),
(@vid, 15, 15, 9),
(@vid, 15, 16, 9),
(@vid, 15, 17, 7),
(@vid, 15, 18, 7),
(@vid, 15, 19, 7),
(@vid, 15, 20, 7),
(@vid, 15, 21, 7),
(@vid, 15, 22, 7),
(@vid, 15, 23, 7),
(@vid, 15, 24, 7),
(@vid, 15, 25, 7),
(@vid, 15, 26, 7),
(@vid, 15, 27, 7),
(@vid, 15, 28, 7),
(@vid, 15, 29, 7),
(@vid, 15, 30, 7),
(@vid, 16, 16, 9),
(@vid, 16, 17, 7),
(@vid, 16, 18, 7),
(@vid, 16, 19, 7),
(@vid, 16, 20, 7),
(@vid, 16, 21, 7),
(@vid, 16, 22, 7),
(@vid, 16, 23, 7),
(@vid, 16, 24, 7),
(@vid, 16, 25, 7),
(@vid, 16, 26, 7),
(@vid, 16, 27, 7),
(@vid, 16, 28, 7),
(@vid, 16, 29, 7),
(@vid, 16, 30, 7),
(@vid, 17, 17, 9),
(@vid, 17, 18, 9),
(@vid, 17, 19, 9),
(@vid, 17, 20, 9),
(@vid, 17, 21, 9),
(@vid, 17, 22, 7),
(@vid, 17, 23, 7),
(@vid, 17, 24, 7),
(@vid, 17, 25, 7),
(@vid, 17, 26, 7),
(@vid, 17, 27, 7),
(@vid, 17, 28, 7),
(@vid, 17, 29, 7),
(@vid, 17, 30, 7),
(@vid, 18, 18, 9),
(@vid, 18, 19, 9),
(@vid, 18, 20, 9),
(@vid, 18, 21, 9),
(@vid, 18, 22, 7),
(@vid, 18, 23, 7),
(@vid, 18, 24, 7),
(@vid, 18, 25, 7),
(@vid, 18, 26, 7),
(@vid, 18, 27, 7),
(@vid, 18, 28, 7),
(@vid, 18, 29, 7),
(@vid, 18, 30, 7),
(@vid, 19, 19, 9),
(@vid, 19, 20, 9),
(@vid, 19, 21, 9),
(@vid, 19, 22, 7),
(@vid, 19, 23, 7),
(@vid, 19, 24, 7),
(@vid, 19, 25, 7),
(@vid, 19, 26, 7),
(@vid, 19, 27, 7),
(@vid, 19, 28, 7),
(@vid, 19, 29, 7),
(@vid, 19, 30, 7),
(@vid, 20, 20, 9),
(@vid, 20, 21, 9),
(@vid, 20, 22, 7),
(@vid, 20, 23, 7),
(@vid, 20, 24, 7),
(@vid, 20, 25, 7),
(@vid, 20, 26, 7),
(@vid, 20, 27, 7),
(@vid, 20, 28, 7),
(@vid, 20, 29, 7),
(@vid, 20, 30, 7),
(@vid, 21, 21, 9),
(@vid, 21, 22, 7),
(@vid, 21, 23, 7),
(@vid, 21, 24, 7),
(@vid, 21, 25, 7),
(@vid, 21, 26, 7),
(@vid, 21, 27, 7),
(@vid, 21, 28, 7),
(@vid, 21, 29, 7),
(@vid, 21, 30, 7),
(@vid, 22, 22, 9),
(@vid, 22, 23, 9),
(@vid, 22, 24, 9),
(@vid, 22, 25, 7),
(@vid, 22, 26, 7),
(@vid, 22, 27, 7),
(@vid, 22, 28, 7),
(@vid, 22, 29, 7),
(@vid, 22, 30, 7),
(@vid, 23, 23, 9),
(@vid, 23, 24, 9),
(@vid, 23, 25, 7),
(@vid, 23, 26, 7),
(@vid, 23, 27, 7),
(@vid, 23, 28, 7),
(@vid, 23, 29, 7),
(@vid, 23, 30, 7),
(@vid, 24, 24, 9),
(@vid, 24, 25, 7),
(@vid, 24, 26, 7),
(@vid, 24, 27, 7),
(@vid, 24, 28, 7),
(@vid, 24, 29, 7),
(@vid, 24, 30, 7),
(@vid, 25, 25, 9),
(@vid, 25, 26, 9),
(@vid, 25, 27, 9),
(@vid, 25, 28, 9),
(@vid, 25, 29, 7),
(@vid, 25, 30, 7),
(@vid, 26, 26, 9),
(@vid, 26, 27, 9),
(@vid, 26, 28, 9),
(@vid, 26, 29, 7),
(@vid, 26, 30, 7),
(@vid, 27, 27, 9),
(@vid, 27, 28, 9),
(@vid, 27, 29, 7),
(@vid, 27, 30, 7),
(@vid, 28, 28, 9),
(@vid, 28, 29, 7),
(@vid, 28, 30, 7),
(@vid, 29, 29, 9),
(@vid, 29, 30, 9),
(@vid, 30, 30, 9);

INSERT INTO dbo.[FIT_PAIR] ([version_id], [style_code], [upper_fit], [lower_group], [lower_fit], [score]) VALUES
(@vid, N''BASE'', N''SLIM'', N''PANTS'', N''SKINNY'', 11),
(@vid, N''BASE'', N''SLIM'', N''PANTS'', N''SLIM'', 13),
(@vid, N''BASE'', N''SLIM'', N''PANTS'', N''STRAIGHT'', 14),
(@vid, N''BASE'', N''SLIM'', N''PANTS'', N''TAPERED'', 13),
(@vid, N''BASE'', N''SLIM'', N''PANTS'', N''SEMI_WIDE'', 12),
(@vid, N''BASE'', N''SLIM'', N''PANTS'', N''WIDE'', 12),
(@vid, N''BASE'', N''SLIM'', N''PANTS'', N''BALLOON'', 9),
(@vid, N''BASE'', N''SLIM'', N''SKIRT'', N''H_LINE'', 14),
(@vid, N''BASE'', N''SLIM'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''BASE'', N''SLIM'', N''SKIRT'', N''FLARE'', 12),
(@vid, N''BASE'', N''REGULAR'', N''PANTS'', N''SKINNY'', 11),
(@vid, N''BASE'', N''REGULAR'', N''PANTS'', N''SLIM'', 13),
(@vid, N''BASE'', N''REGULAR'', N''PANTS'', N''STRAIGHT'', 15),
(@vid, N''BASE'', N''REGULAR'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''BASE'', N''REGULAR'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''BASE'', N''REGULAR'', N''PANTS'', N''WIDE'', 12),
(@vid, N''BASE'', N''REGULAR'', N''PANTS'', N''BALLOON'', 10),
(@vid, N''BASE'', N''REGULAR'', N''SKIRT'', N''H_LINE'', 14),
(@vid, N''BASE'', N''REGULAR'', N''SKIRT'', N''A_LINE'', 15),
(@vid, N''BASE'', N''REGULAR'', N''SKIRT'', N''FLARE'', 14),
(@vid, N''BASE'', N''SEMI_OVER'', N''PANTS'', N''SKINNY'', 10),
(@vid, N''BASE'', N''SEMI_OVER'', N''PANTS'', N''SLIM'', 12),
(@vid, N''BASE'', N''SEMI_OVER'', N''PANTS'', N''STRAIGHT'', 14),
(@vid, N''BASE'', N''SEMI_OVER'', N''PANTS'', N''TAPERED'', 13),
(@vid, N''BASE'', N''SEMI_OVER'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''BASE'', N''SEMI_OVER'', N''PANTS'', N''WIDE'', 13),
(@vid, N''BASE'', N''SEMI_OVER'', N''PANTS'', N''BALLOON'', 10),
(@vid, N''BASE'', N''SEMI_OVER'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''BASE'', N''SEMI_OVER'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''BASE'', N''SEMI_OVER'', N''SKIRT'', N''FLARE'', 12),
(@vid, N''BASE'', N''OVER'', N''PANTS'', N''SKINNY'', 9),
(@vid, N''BASE'', N''OVER'', N''PANTS'', N''SLIM'', 11),
(@vid, N''BASE'', N''OVER'', N''PANTS'', N''STRAIGHT'', 12),
(@vid, N''BASE'', N''OVER'', N''PANTS'', N''TAPERED'', 12),
(@vid, N''BASE'', N''OVER'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''BASE'', N''OVER'', N''PANTS'', N''WIDE'', 14),
(@vid, N''BASE'', N''OVER'', N''PANTS'', N''BALLOON'', 13),
(@vid, N''BASE'', N''OVER'', N''SKIRT'', N''H_LINE'', 12),
(@vid, N''BASE'', N''OVER'', N''SKIRT'', N''A_LINE'', 11),
(@vid, N''BASE'', N''OVER'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''BASE'', N''LOOSE'', N''PANTS'', N''SKINNY'', 9),
(@vid, N''BASE'', N''LOOSE'', N''PANTS'', N''SLIM'', 11),
(@vid, N''BASE'', N''LOOSE'', N''PANTS'', N''STRAIGHT'', 12),
(@vid, N''BASE'', N''LOOSE'', N''PANTS'', N''TAPERED'', 13),
(@vid, N''BASE'', N''LOOSE'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''BASE'', N''LOOSE'', N''PANTS'', N''WIDE'', 13),
(@vid, N''BASE'', N''LOOSE'', N''PANTS'', N''BALLOON'', 12),
(@vid, N''BASE'', N''LOOSE'', N''SKIRT'', N''H_LINE'', 12),
(@vid, N''BASE'', N''LOOSE'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''BASE'', N''LOOSE'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''MINIMAL'', N''SLIM'', N''PANTS'', N''SKINNY'', 11),
(@vid, N''MINIMAL'', N''SLIM'', N''PANTS'', N''SLIM'', 13),
(@vid, N''MINIMAL'', N''SLIM'', N''PANTS'', N''STRAIGHT'', 14),
(@vid, N''MINIMAL'', N''SLIM'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''MINIMAL'', N''SLIM'', N''PANTS'', N''SEMI_WIDE'', 13),
(@vid, N''MINIMAL'', N''SLIM'', N''PANTS'', N''WIDE'', 11),
(@vid, N''MINIMAL'', N''SLIM'', N''PANTS'', N''BALLOON'', 8),
(@vid, N''MINIMAL'', N''SLIM'', N''SKIRT'', N''H_LINE'', 15),
(@vid, N''MINIMAL'', N''SLIM'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''MINIMAL'', N''SLIM'', N''SKIRT'', N''FLARE'', 12),
(@vid, N''MINIMAL'', N''REGULAR'', N''PANTS'', N''SKINNY'', 10),
(@vid, N''MINIMAL'', N''REGULAR'', N''PANTS'', N''SLIM'', 13),
(@vid, N''MINIMAL'', N''REGULAR'', N''PANTS'', N''STRAIGHT'', 15),
(@vid, N''MINIMAL'', N''REGULAR'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''MINIMAL'', N''REGULAR'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''MINIMAL'', N''REGULAR'', N''PANTS'', N''WIDE'', 13),
(@vid, N''MINIMAL'', N''REGULAR'', N''PANTS'', N''BALLOON'', 10),
(@vid, N''MINIMAL'', N''REGULAR'', N''SKIRT'', N''H_LINE'', 14),
(@vid, N''MINIMAL'', N''REGULAR'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''MINIMAL'', N''REGULAR'', N''SKIRT'', N''FLARE'', 14),
(@vid, N''MINIMAL'', N''SEMI_OVER'', N''PANTS'', N''SKINNY'', 9),
(@vid, N''MINIMAL'', N''SEMI_OVER'', N''PANTS'', N''SLIM'', 12),
(@vid, N''MINIMAL'', N''SEMI_OVER'', N''PANTS'', N''STRAIGHT'', 14),
(@vid, N''MINIMAL'', N''SEMI_OVER'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''MINIMAL'', N''SEMI_OVER'', N''PANTS'', N''SEMI_WIDE'', 15),
(@vid, N''MINIMAL'', N''SEMI_OVER'', N''PANTS'', N''WIDE'', 13),
(@vid, N''MINIMAL'', N''SEMI_OVER'', N''PANTS'', N''BALLOON'', 9),
(@vid, N''MINIMAL'', N''SEMI_OVER'', N''SKIRT'', N''H_LINE'', 14),
(@vid, N''MINIMAL'', N''SEMI_OVER'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''MINIMAL'', N''SEMI_OVER'', N''SKIRT'', N''FLARE'', 12),
(@vid, N''MINIMAL'', N''OVER'', N''PANTS'', N''SKINNY'', 8),
(@vid, N''MINIMAL'', N''OVER'', N''PANTS'', N''SLIM'', 9),
(@vid, N''MINIMAL'', N''OVER'', N''PANTS'', N''STRAIGHT'', 12),
(@vid, N''MINIMAL'', N''OVER'', N''PANTS'', N''TAPERED'', 11),
(@vid, N''MINIMAL'', N''OVER'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''MINIMAL'', N''OVER'', N''PANTS'', N''WIDE'', 12),
(@vid, N''MINIMAL'', N''OVER'', N''PANTS'', N''BALLOON'', 9),
(@vid, N''MINIMAL'', N''OVER'', N''SKIRT'', N''H_LINE'', 12),
(@vid, N''MINIMAL'', N''OVER'', N''SKIRT'', N''A_LINE'', 11),
(@vid, N''MINIMAL'', N''OVER'', N''SKIRT'', N''FLARE'', 10),
(@vid, N''MINIMAL'', N''LOOSE'', N''PANTS'', N''SKINNY'', 8),
(@vid, N''MINIMAL'', N''LOOSE'', N''PANTS'', N''SLIM'', 9),
(@vid, N''MINIMAL'', N''LOOSE'', N''PANTS'', N''STRAIGHT'', 12),
(@vid, N''MINIMAL'', N''LOOSE'', N''PANTS'', N''TAPERED'', 13),
(@vid, N''MINIMAL'', N''LOOSE'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''MINIMAL'', N''LOOSE'', N''PANTS'', N''WIDE'', 12),
(@vid, N''MINIMAL'', N''LOOSE'', N''PANTS'', N''BALLOON'', 9),
(@vid, N''MINIMAL'', N''LOOSE'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''MINIMAL'', N''LOOSE'', N''SKIRT'', N''A_LINE'', 12),
(@vid, N''MINIMAL'', N''LOOSE'', N''SKIRT'', N''FLARE'', 12),
(@vid, N''CASUAL'', N''SLIM'', N''PANTS'', N''SKINNY'', 11),
(@vid, N''CASUAL'', N''SLIM'', N''PANTS'', N''SLIM'', 13),
(@vid, N''CASUAL'', N''SLIM'', N''PANTS'', N''STRAIGHT'', 14),
(@vid, N''CASUAL'', N''SLIM'', N''PANTS'', N''TAPERED'', 13),
(@vid, N''CASUAL'', N''SLIM'', N''PANTS'', N''SEMI_WIDE'', 12),
(@vid, N''CASUAL'', N''SLIM'', N''PANTS'', N''WIDE'', 13),
(@vid, N''CASUAL'', N''SLIM'', N''PANTS'', N''BALLOON'', 10),
(@vid, N''CASUAL'', N''SLIM'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''CASUAL'', N''SLIM'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''CASUAL'', N''SLIM'', N''SKIRT'', N''FLARE'', 14),
(@vid, N''CASUAL'', N''REGULAR'', N''PANTS'', N''SKINNY'', 11),
(@vid, N''CASUAL'', N''REGULAR'', N''PANTS'', N''SLIM'', 13),
(@vid, N''CASUAL'', N''REGULAR'', N''PANTS'', N''STRAIGHT'', 15),
(@vid, N''CASUAL'', N''REGULAR'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''CASUAL'', N''REGULAR'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''CASUAL'', N''REGULAR'', N''PANTS'', N''WIDE'', 14),
(@vid, N''CASUAL'', N''REGULAR'', N''PANTS'', N''BALLOON'', 12),
(@vid, N''CASUAL'', N''REGULAR'', N''SKIRT'', N''H_LINE'', 14),
(@vid, N''CASUAL'', N''REGULAR'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''CASUAL'', N''REGULAR'', N''SKIRT'', N''FLARE'', 15),
(@vid, N''CASUAL'', N''SEMI_OVER'', N''PANTS'', N''SKINNY'', 10),
(@vid, N''CASUAL'', N''SEMI_OVER'', N''PANTS'', N''SLIM'', 12),
(@vid, N''CASUAL'', N''SEMI_OVER'', N''PANTS'', N''STRAIGHT'', 13),
(@vid, N''CASUAL'', N''SEMI_OVER'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''CASUAL'', N''SEMI_OVER'', N''PANTS'', N''SEMI_WIDE'', 15),
(@vid, N''CASUAL'', N''SEMI_OVER'', N''PANTS'', N''WIDE'', 15),
(@vid, N''CASUAL'', N''SEMI_OVER'', N''PANTS'', N''BALLOON'', 13),
(@vid, N''CASUAL'', N''SEMI_OVER'', N''SKIRT'', N''H_LINE'', 14),
(@vid, N''CASUAL'', N''SEMI_OVER'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''CASUAL'', N''SEMI_OVER'', N''SKIRT'', N''FLARE'', 14),
(@vid, N''CASUAL'', N''OVER'', N''PANTS'', N''SKINNY'', 10),
(@vid, N''CASUAL'', N''OVER'', N''PANTS'', N''SLIM'', 11),
(@vid, N''CASUAL'', N''OVER'', N''PANTS'', N''STRAIGHT'', 12),
(@vid, N''CASUAL'', N''OVER'', N''PANTS'', N''TAPERED'', 12),
(@vid, N''CASUAL'', N''OVER'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''CASUAL'', N''OVER'', N''PANTS'', N''WIDE'', 15),
(@vid, N''CASUAL'', N''OVER'', N''PANTS'', N''BALLOON'', 14),
(@vid, N''CASUAL'', N''OVER'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''CASUAL'', N''OVER'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''CASUAL'', N''OVER'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''CASUAL'', N''LOOSE'', N''PANTS'', N''SKINNY'', 9),
(@vid, N''CASUAL'', N''LOOSE'', N''PANTS'', N''SLIM'', 11),
(@vid, N''CASUAL'', N''LOOSE'', N''PANTS'', N''STRAIGHT'', 13),
(@vid, N''CASUAL'', N''LOOSE'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''CASUAL'', N''LOOSE'', N''PANTS'', N''SEMI_WIDE'', 15),
(@vid, N''CASUAL'', N''LOOSE'', N''PANTS'', N''WIDE'', 14),
(@vid, N''CASUAL'', N''LOOSE'', N''PANTS'', N''BALLOON'', 14),
(@vid, N''CASUAL'', N''LOOSE'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''CASUAL'', N''LOOSE'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''CASUAL'', N''LOOSE'', N''SKIRT'', N''FLARE'', 14),
(@vid, N''STREET'', N''SLIM'', N''PANTS'', N''SKINNY'', 13),
(@vid, N''STREET'', N''SLIM'', N''PANTS'', N''SLIM'', 12),
(@vid, N''STREET'', N''SLIM'', N''PANTS'', N''STRAIGHT'', 12),
(@vid, N''STREET'', N''SLIM'', N''PANTS'', N''TAPERED'', 10),
(@vid, N''STREET'', N''SLIM'', N''PANTS'', N''SEMI_WIDE'', 13),
(@vid, N''STREET'', N''SLIM'', N''PANTS'', N''WIDE'', 15),
(@vid, N''STREET'', N''SLIM'', N''PANTS'', N''BALLOON'', 14),
(@vid, N''STREET'', N''SLIM'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''STREET'', N''SLIM'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''STREET'', N''SLIM'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''STREET'', N''REGULAR'', N''PANTS'', N''SKINNY'', 11),
(@vid, N''STREET'', N''REGULAR'', N''PANTS'', N''SLIM'', 12),
(@vid, N''STREET'', N''REGULAR'', N''PANTS'', N''STRAIGHT'', 12),
(@vid, N''STREET'', N''REGULAR'', N''PANTS'', N''TAPERED'', 11),
(@vid, N''STREET'', N''REGULAR'', N''PANTS'', N''SEMI_WIDE'', 13),
(@vid, N''STREET'', N''REGULAR'', N''PANTS'', N''WIDE'', 14),
(@vid, N''STREET'', N''REGULAR'', N''PANTS'', N''BALLOON'', 14),
(@vid, N''STREET'', N''REGULAR'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''STREET'', N''REGULAR'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''STREET'', N''REGULAR'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''STREET'', N''SEMI_OVER'', N''PANTS'', N''SKINNY'', 10),
(@vid, N''STREET'', N''SEMI_OVER'', N''PANTS'', N''SLIM'', 12),
(@vid, N''STREET'', N''SEMI_OVER'', N''PANTS'', N''STRAIGHT'', 12),
(@vid, N''STREET'', N''SEMI_OVER'', N''PANTS'', N''TAPERED'', 12),
(@vid, N''STREET'', N''SEMI_OVER'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''STREET'', N''SEMI_OVER'', N''PANTS'', N''WIDE'', 15),
(@vid, N''STREET'', N''SEMI_OVER'', N''PANTS'', N''BALLOON'', 15),
(@vid, N''STREET'', N''SEMI_OVER'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''STREET'', N''SEMI_OVER'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''STREET'', N''SEMI_OVER'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''STREET'', N''OVER'', N''PANTS'', N''SKINNY'', 10),
(@vid, N''STREET'', N''OVER'', N''PANTS'', N''SLIM'', 11),
(@vid, N''STREET'', N''OVER'', N''PANTS'', N''STRAIGHT'', 12),
(@vid, N''STREET'', N''OVER'', N''PANTS'', N''TAPERED'', 12),
(@vid, N''STREET'', N''OVER'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''STREET'', N''OVER'', N''PANTS'', N''WIDE'', 15),
(@vid, N''STREET'', N''OVER'', N''PANTS'', N''BALLOON'', 15),
(@vid, N''STREET'', N''OVER'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''STREET'', N''OVER'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''STREET'', N''OVER'', N''SKIRT'', N''FLARE'', 14),
(@vid, N''STREET'', N''LOOSE'', N''PANTS'', N''SKINNY'', 9),
(@vid, N''STREET'', N''LOOSE'', N''PANTS'', N''SLIM'', 11),
(@vid, N''STREET'', N''LOOSE'', N''PANTS'', N''STRAIGHT'', 11),
(@vid, N''STREET'', N''LOOSE'', N''PANTS'', N''TAPERED'', 11),
(@vid, N''STREET'', N''LOOSE'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''STREET'', N''LOOSE'', N''PANTS'', N''WIDE'', 15),
(@vid, N''STREET'', N''LOOSE'', N''PANTS'', N''BALLOON'', 15),
(@vid, N''STREET'', N''LOOSE'', N''SKIRT'', N''H_LINE'', 14),
(@vid, N''STREET'', N''LOOSE'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''STREET'', N''LOOSE'', N''SKIRT'', N''FLARE'', 14),
(@vid, N''FORMAL'', N''SLIM'', N''PANTS'', N''SKINNY'', 9),
(@vid, N''FORMAL'', N''SLIM'', N''PANTS'', N''SLIM'', 14),
(@vid, N''FORMAL'', N''SLIM'', N''PANTS'', N''STRAIGHT'', 15),
(@vid, N''FORMAL'', N''SLIM'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''FORMAL'', N''SLIM'', N''PANTS'', N''SEMI_WIDE'', 11),
(@vid, N''FORMAL'', N''SLIM'', N''PANTS'', N''WIDE'', 10),
(@vid, N''FORMAL'', N''SLIM'', N''PANTS'', N''BALLOON'', 8),
(@vid, N''FORMAL'', N''SLIM'', N''SKIRT'', N''H_LINE'', 15),
(@vid, N''FORMAL'', N''SLIM'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''FORMAL'', N''SLIM'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''FORMAL'', N''REGULAR'', N''PANTS'', N''SKINNY'', 9),
(@vid, N''FORMAL'', N''REGULAR'', N''PANTS'', N''SLIM'', 14),
(@vid, N''FORMAL'', N''REGULAR'', N''PANTS'', N''STRAIGHT'', 15),
(@vid, N''FORMAL'', N''REGULAR'', N''PANTS'', N''TAPERED'', 15),
(@vid, N''FORMAL'', N''REGULAR'', N''PANTS'', N''SEMI_WIDE'', 12),
(@vid, N''FORMAL'', N''REGULAR'', N''PANTS'', N''WIDE'', 11),
(@vid, N''FORMAL'', N''REGULAR'', N''PANTS'', N''BALLOON'', 8),
(@vid, N''FORMAL'', N''REGULAR'', N''SKIRT'', N''H_LINE'', 15),
(@vid, N''FORMAL'', N''REGULAR'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''FORMAL'', N''REGULAR'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''FORMAL'', N''SEMI_OVER'', N''PANTS'', N''SKINNY'', 8),
(@vid, N''FORMAL'', N''SEMI_OVER'', N''PANTS'', N''SLIM'', 11),
(@vid, N''FORMAL'', N''SEMI_OVER'', N''PANTS'', N''STRAIGHT'', 13),
(@vid, N''FORMAL'', N''SEMI_OVER'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''FORMAL'', N''SEMI_OVER'', N''PANTS'', N''SEMI_WIDE'', 12),
(@vid, N''FORMAL'', N''SEMI_OVER'', N''PANTS'', N''WIDE'', 10),
(@vid, N''FORMAL'', N''SEMI_OVER'', N''PANTS'', N''BALLOON'', 8),
(@vid, N''FORMAL'', N''SEMI_OVER'', N''SKIRT'', N''H_LINE'', 14),
(@vid, N''FORMAL'', N''SEMI_OVER'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''FORMAL'', N''SEMI_OVER'', N''SKIRT'', N''FLARE'', 12),
(@vid, N''FORMAL'', N''OVER'', N''PANTS'', N''SKINNY'', 8),
(@vid, N''FORMAL'', N''OVER'', N''PANTS'', N''SLIM'', 9),
(@vid, N''FORMAL'', N''OVER'', N''PANTS'', N''STRAIGHT'', 10),
(@vid, N''FORMAL'', N''OVER'', N''PANTS'', N''TAPERED'', 11),
(@vid, N''FORMAL'', N''OVER'', N''PANTS'', N''SEMI_WIDE'', 11),
(@vid, N''FORMAL'', N''OVER'', N''PANTS'', N''WIDE'', 10),
(@vid, N''FORMAL'', N''OVER'', N''PANTS'', N''BALLOON'', 8),
(@vid, N''FORMAL'', N''OVER'', N''SKIRT'', N''H_LINE'', 11),
(@vid, N''FORMAL'', N''OVER'', N''SKIRT'', N''A_LINE'', 10),
(@vid, N''FORMAL'', N''OVER'', N''SKIRT'', N''FLARE'', 10),
(@vid, N''FORMAL'', N''LOOSE'', N''PANTS'', N''SKINNY'', 8),
(@vid, N''FORMAL'', N''LOOSE'', N''PANTS'', N''SLIM'', 9),
(@vid, N''FORMAL'', N''LOOSE'', N''PANTS'', N''STRAIGHT'', 10),
(@vid, N''FORMAL'', N''LOOSE'', N''PANTS'', N''TAPERED'', 11),
(@vid, N''FORMAL'', N''LOOSE'', N''PANTS'', N''SEMI_WIDE'', 11),
(@vid, N''FORMAL'', N''LOOSE'', N''PANTS'', N''WIDE'', 10),
(@vid, N''FORMAL'', N''LOOSE'', N''PANTS'', N''BALLOON'', 8),
(@vid, N''FORMAL'', N''LOOSE'', N''SKIRT'', N''H_LINE'', 11),
(@vid, N''FORMAL'', N''LOOSE'', N''SKIRT'', N''A_LINE'', 10),
(@vid, N''FORMAL'', N''LOOSE'', N''SKIRT'', N''FLARE'', 10),
(@vid, N''AMEKAJI'', N''SLIM'', N''PANTS'', N''SKINNY'', 9),
(@vid, N''AMEKAJI'', N''SLIM'', N''PANTS'', N''SLIM'', 11),
(@vid, N''AMEKAJI'', N''SLIM'', N''PANTS'', N''STRAIGHT'', 12),
(@vid, N''AMEKAJI'', N''SLIM'', N''PANTS'', N''TAPERED'', 13),
(@vid, N''AMEKAJI'', N''SLIM'', N''PANTS'', N''SEMI_WIDE'', 12),
(@vid, N''AMEKAJI'', N''SLIM'', N''PANTS'', N''WIDE'', 10),
(@vid, N''AMEKAJI'', N''SLIM'', N''PANTS'', N''BALLOON'', 9),
(@vid, N''AMEKAJI'', N''SLIM'', N''SKIRT'', N''H_LINE'', 12),
(@vid, N''AMEKAJI'', N''SLIM'', N''SKIRT'', N''A_LINE'', 11),
(@vid, N''AMEKAJI'', N''SLIM'', N''SKIRT'', N''FLARE'', 12),
(@vid, N''AMEKAJI'', N''REGULAR'', N''PANTS'', N''SKINNY'', 9),
(@vid, N''AMEKAJI'', N''REGULAR'', N''PANTS'', N''SLIM'', 13),
(@vid, N''AMEKAJI'', N''REGULAR'', N''PANTS'', N''STRAIGHT'', 15),
(@vid, N''AMEKAJI'', N''REGULAR'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''AMEKAJI'', N''REGULAR'', N''PANTS'', N''SEMI_WIDE'', 15),
(@vid, N''AMEKAJI'', N''REGULAR'', N''PANTS'', N''WIDE'', 13),
(@vid, N''AMEKAJI'', N''REGULAR'', N''PANTS'', N''BALLOON'', 12),
(@vid, N''AMEKAJI'', N''REGULAR'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''AMEKAJI'', N''REGULAR'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''AMEKAJI'', N''REGULAR'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''AMEKAJI'', N''SEMI_OVER'', N''PANTS'', N''SKINNY'', 9),
(@vid, N''AMEKAJI'', N''SEMI_OVER'', N''PANTS'', N''SLIM'', 12),
(@vid, N''AMEKAJI'', N''SEMI_OVER'', N''PANTS'', N''STRAIGHT'', 14),
(@vid, N''AMEKAJI'', N''SEMI_OVER'', N''PANTS'', N''TAPERED'', 15),
(@vid, N''AMEKAJI'', N''SEMI_OVER'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''AMEKAJI'', N''SEMI_OVER'', N''PANTS'', N''WIDE'', 14),
(@vid, N''AMEKAJI'', N''SEMI_OVER'', N''PANTS'', N''BALLOON'', 14),
(@vid, N''AMEKAJI'', N''SEMI_OVER'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''AMEKAJI'', N''SEMI_OVER'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''AMEKAJI'', N''SEMI_OVER'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''AMEKAJI'', N''OVER'', N''PANTS'', N''SKINNY'', 8),
(@vid, N''AMEKAJI'', N''OVER'', N''PANTS'', N''SLIM'', 10),
(@vid, N''AMEKAJI'', N''OVER'', N''PANTS'', N''STRAIGHT'', 12),
(@vid, N''AMEKAJI'', N''OVER'', N''PANTS'', N''TAPERED'', 13),
(@vid, N''AMEKAJI'', N''OVER'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''AMEKAJI'', N''OVER'', N''PANTS'', N''WIDE'', 15),
(@vid, N''AMEKAJI'', N''OVER'', N''PANTS'', N''BALLOON'', 14),
(@vid, N''AMEKAJI'', N''OVER'', N''SKIRT'', N''H_LINE'', 12),
(@vid, N''AMEKAJI'', N''OVER'', N''SKIRT'', N''A_LINE'', 12),
(@vid, N''AMEKAJI'', N''OVER'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''AMEKAJI'', N''LOOSE'', N''PANTS'', N''SKINNY'', 8),
(@vid, N''AMEKAJI'', N''LOOSE'', N''PANTS'', N''SLIM'', 10),
(@vid, N''AMEKAJI'', N''LOOSE'', N''PANTS'', N''STRAIGHT'', 12),
(@vid, N''AMEKAJI'', N''LOOSE'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''AMEKAJI'', N''LOOSE'', N''PANTS'', N''SEMI_WIDE'', 15),
(@vid, N''AMEKAJI'', N''LOOSE'', N''PANTS'', N''WIDE'', 15),
(@vid, N''AMEKAJI'', N''LOOSE'', N''PANTS'', N''BALLOON'', 14),
(@vid, N''AMEKAJI'', N''LOOSE'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''AMEKAJI'', N''LOOSE'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''AMEKAJI'', N''LOOSE'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''BUSINESS_CASUAL'', N''SLIM'', N''PANTS'', N''SKINNY'', 10),
(@vid, N''BUSINESS_CASUAL'', N''SLIM'', N''PANTS'', N''SLIM'', 14),
(@vid, N''BUSINESS_CASUAL'', N''SLIM'', N''PANTS'', N''STRAIGHT'', 15),
(@vid, N''BUSINESS_CASUAL'', N''SLIM'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''BUSINESS_CASUAL'', N''SLIM'', N''PANTS'', N''SEMI_WIDE'', 12),
(@vid, N''BUSINESS_CASUAL'', N''SLIM'', N''PANTS'', N''WIDE'', 11),
(@vid, N''BUSINESS_CASUAL'', N''SLIM'', N''PANTS'', N''BALLOON'', 8),
(@vid, N''BUSINESS_CASUAL'', N''SLIM'', N''SKIRT'', N''H_LINE'', 15),
(@vid, N''BUSINESS_CASUAL'', N''SLIM'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''BUSINESS_CASUAL'', N''SLIM'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''BUSINESS_CASUAL'', N''REGULAR'', N''PANTS'', N''SKINNY'', 10),
(@vid, N''BUSINESS_CASUAL'', N''REGULAR'', N''PANTS'', N''SLIM'', 13),
(@vid, N''BUSINESS_CASUAL'', N''REGULAR'', N''PANTS'', N''STRAIGHT'', 15),
(@vid, N''BUSINESS_CASUAL'', N''REGULAR'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''BUSINESS_CASUAL'', N''REGULAR'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''BUSINESS_CASUAL'', N''REGULAR'', N''PANTS'', N''WIDE'', 13),
(@vid, N''BUSINESS_CASUAL'', N''REGULAR'', N''PANTS'', N''BALLOON'', 9),
(@vid, N''BUSINESS_CASUAL'', N''REGULAR'', N''SKIRT'', N''H_LINE'', 15),
(@vid, N''BUSINESS_CASUAL'', N''REGULAR'', N''SKIRT'', N''A_LINE'', 15),
(@vid, N''BUSINESS_CASUAL'', N''REGULAR'', N''SKIRT'', N''FLARE'', 14),
(@vid, N''BUSINESS_CASUAL'', N''SEMI_OVER'', N''PANTS'', N''SKINNY'', 9),
(@vid, N''BUSINESS_CASUAL'', N''SEMI_OVER'', N''PANTS'', N''SLIM'', 12),
(@vid, N''BUSINESS_CASUAL'', N''SEMI_OVER'', N''PANTS'', N''STRAIGHT'', 13),
(@vid, N''BUSINESS_CASUAL'', N''SEMI_OVER'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''BUSINESS_CASUAL'', N''SEMI_OVER'', N''PANTS'', N''SEMI_WIDE'', 13),
(@vid, N''BUSINESS_CASUAL'', N''SEMI_OVER'', N''PANTS'', N''WIDE'', 12),
(@vid, N''BUSINESS_CASUAL'', N''SEMI_OVER'', N''PANTS'', N''BALLOON'', 9),
(@vid, N''BUSINESS_CASUAL'', N''SEMI_OVER'', N''SKIRT'', N''H_LINE'', 14),
(@vid, N''BUSINESS_CASUAL'', N''SEMI_OVER'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''BUSINESS_CASUAL'', N''SEMI_OVER'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''BUSINESS_CASUAL'', N''OVER'', N''PANTS'', N''SKINNY'', 8),
(@vid, N''BUSINESS_CASUAL'', N''OVER'', N''PANTS'', N''SLIM'', 10),
(@vid, N''BUSINESS_CASUAL'', N''OVER'', N''PANTS'', N''STRAIGHT'', 11),
(@vid, N''BUSINESS_CASUAL'', N''OVER'', N''PANTS'', N''TAPERED'', 11),
(@vid, N''BUSINESS_CASUAL'', N''OVER'', N''PANTS'', N''SEMI_WIDE'', 12),
(@vid, N''BUSINESS_CASUAL'', N''OVER'', N''PANTS'', N''WIDE'', 10),
(@vid, N''BUSINESS_CASUAL'', N''OVER'', N''PANTS'', N''BALLOON'', 8),
(@vid, N''BUSINESS_CASUAL'', N''OVER'', N''SKIRT'', N''H_LINE'', 12),
(@vid, N''BUSINESS_CASUAL'', N''OVER'', N''SKIRT'', N''A_LINE'', 11),
(@vid, N''BUSINESS_CASUAL'', N''OVER'', N''SKIRT'', N''FLARE'', 11),
(@vid, N''BUSINESS_CASUAL'', N''LOOSE'', N''PANTS'', N''SKINNY'', 8),
(@vid, N''BUSINESS_CASUAL'', N''LOOSE'', N''PANTS'', N''SLIM'', 10),
(@vid, N''BUSINESS_CASUAL'', N''LOOSE'', N''PANTS'', N''STRAIGHT'', 11),
(@vid, N''BUSINESS_CASUAL'', N''LOOSE'', N''PANTS'', N''TAPERED'', 12),
(@vid, N''BUSINESS_CASUAL'', N''LOOSE'', N''PANTS'', N''SEMI_WIDE'', 12),
(@vid, N''BUSINESS_CASUAL'', N''LOOSE'', N''PANTS'', N''WIDE'', 10),
(@vid, N''BUSINESS_CASUAL'', N''LOOSE'', N''PANTS'', N''BALLOON'', 8),
(@vid, N''BUSINESS_CASUAL'', N''LOOSE'', N''SKIRT'', N''H_LINE'', 12),
(@vid, N''BUSINESS_CASUAL'', N''LOOSE'', N''SKIRT'', N''A_LINE'', 11),
(@vid, N''BUSINESS_CASUAL'', N''LOOSE'', N''SKIRT'', N''FLARE'', 11),
(@vid, N''SPORTY'', N''SLIM'', N''PANTS'', N''SKINNY'', 14),
(@vid, N''SPORTY'', N''SLIM'', N''PANTS'', N''SLIM'', 14),
(@vid, N''SPORTY'', N''SLIM'', N''PANTS'', N''STRAIGHT'', 13),
(@vid, N''SPORTY'', N''SLIM'', N''PANTS'', N''TAPERED'', 15),
(@vid, N''SPORTY'', N''SLIM'', N''PANTS'', N''SEMI_WIDE'', 12),
(@vid, N''SPORTY'', N''SLIM'', N''PANTS'', N''WIDE'', 12),
(@vid, N''SPORTY'', N''SLIM'', N''PANTS'', N''BALLOON'', 10),
(@vid, N''SPORTY'', N''SLIM'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''SPORTY'', N''SLIM'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''SPORTY'', N''SLIM'', N''SKIRT'', N''FLARE'', 14),
(@vid, N''SPORTY'', N''REGULAR'', N''PANTS'', N''SKINNY'', 13),
(@vid, N''SPORTY'', N''REGULAR'', N''PANTS'', N''SLIM'', 13),
(@vid, N''SPORTY'', N''REGULAR'', N''PANTS'', N''STRAIGHT'', 14),
(@vid, N''SPORTY'', N''REGULAR'', N''PANTS'', N''TAPERED'', 15),
(@vid, N''SPORTY'', N''REGULAR'', N''PANTS'', N''SEMI_WIDE'', 13),
(@vid, N''SPORTY'', N''REGULAR'', N''PANTS'', N''WIDE'', 13),
(@vid, N''SPORTY'', N''REGULAR'', N''PANTS'', N''BALLOON'', 12),
(@vid, N''SPORTY'', N''REGULAR'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''SPORTY'', N''REGULAR'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''SPORTY'', N''REGULAR'', N''SKIRT'', N''FLARE'', 14),
(@vid, N''SPORTY'', N''SEMI_OVER'', N''PANTS'', N''SKINNY'', 11),
(@vid, N''SPORTY'', N''SEMI_OVER'', N''PANTS'', N''SLIM'', 12),
(@vid, N''SPORTY'', N''SEMI_OVER'', N''PANTS'', N''STRAIGHT'', 13),
(@vid, N''SPORTY'', N''SEMI_OVER'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''SPORTY'', N''SEMI_OVER'', N''PANTS'', N''SEMI_WIDE'', 13),
(@vid, N''SPORTY'', N''SEMI_OVER'', N''PANTS'', N''WIDE'', 14),
(@vid, N''SPORTY'', N''SEMI_OVER'', N''PANTS'', N''BALLOON'', 14),
(@vid, N''SPORTY'', N''SEMI_OVER'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''SPORTY'', N''SEMI_OVER'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''SPORTY'', N''SEMI_OVER'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''SPORTY'', N''OVER'', N''PANTS'', N''SKINNY'', 10),
(@vid, N''SPORTY'', N''OVER'', N''PANTS'', N''SLIM'', 12),
(@vid, N''SPORTY'', N''OVER'', N''PANTS'', N''STRAIGHT'', 11),
(@vid, N''SPORTY'', N''OVER'', N''PANTS'', N''TAPERED'', 13),
(@vid, N''SPORTY'', N''OVER'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''SPORTY'', N''OVER'', N''PANTS'', N''WIDE'', 15),
(@vid, N''SPORTY'', N''OVER'', N''PANTS'', N''BALLOON'', 14),
(@vid, N''SPORTY'', N''OVER'', N''SKIRT'', N''H_LINE'', 12),
(@vid, N''SPORTY'', N''OVER'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''SPORTY'', N''OVER'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''SPORTY'', N''LOOSE'', N''PANTS'', N''SKINNY'', 10),
(@vid, N''SPORTY'', N''LOOSE'', N''PANTS'', N''SLIM'', 12),
(@vid, N''SPORTY'', N''LOOSE'', N''PANTS'', N''STRAIGHT'', 11),
(@vid, N''SPORTY'', N''LOOSE'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''SPORTY'', N''LOOSE'', N''PANTS'', N''SEMI_WIDE'', 13),
(@vid, N''SPORTY'', N''LOOSE'', N''PANTS'', N''WIDE'', 14),
(@vid, N''SPORTY'', N''LOOSE'', N''PANTS'', N''BALLOON'', 14),
(@vid, N''SPORTY'', N''LOOSE'', N''SKIRT'', N''H_LINE'', 12),
(@vid, N''SPORTY'', N''LOOSE'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''SPORTY'', N''LOOSE'', N''SKIRT'', N''FLARE'', 13),
(@vid, N''FEMININE'', N''SLIM'', N''PANTS'', N''SKINNY'', 13),
(@vid, N''FEMININE'', N''SLIM'', N''PANTS'', N''SLIM'', 14),
(@vid, N''FEMININE'', N''SLIM'', N''PANTS'', N''STRAIGHT'', 14),
(@vid, N''FEMININE'', N''SLIM'', N''PANTS'', N''TAPERED'', 13),
(@vid, N''FEMININE'', N''SLIM'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''FEMININE'', N''SLIM'', N''PANTS'', N''WIDE'', 13),
(@vid, N''FEMININE'', N''SLIM'', N''PANTS'', N''BALLOON'', 12),
(@vid, N''FEMININE'', N''SLIM'', N''SKIRT'', N''H_LINE'', 15),
(@vid, N''FEMININE'', N''SLIM'', N''SKIRT'', N''A_LINE'', 15),
(@vid, N''FEMININE'', N''SLIM'', N''SKIRT'', N''FLARE'', 15),
(@vid, N''FEMININE'', N''REGULAR'', N''PANTS'', N''SKINNY'', 11),
(@vid, N''FEMININE'', N''REGULAR'', N''PANTS'', N''SLIM'', 13),
(@vid, N''FEMININE'', N''REGULAR'', N''PANTS'', N''STRAIGHT'', 14),
(@vid, N''FEMININE'', N''REGULAR'', N''PANTS'', N''TAPERED'', 13),
(@vid, N''FEMININE'', N''REGULAR'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''FEMININE'', N''REGULAR'', N''PANTS'', N''WIDE'', 14),
(@vid, N''FEMININE'', N''REGULAR'', N''PANTS'', N''BALLOON'', 13),
(@vid, N''FEMININE'', N''REGULAR'', N''SKIRT'', N''H_LINE'', 15),
(@vid, N''FEMININE'', N''REGULAR'', N''SKIRT'', N''A_LINE'', 15),
(@vid, N''FEMININE'', N''REGULAR'', N''SKIRT'', N''FLARE'', 15),
(@vid, N''FEMININE'', N''SEMI_OVER'', N''PANTS'', N''SKINNY'', 10),
(@vid, N''FEMININE'', N''SEMI_OVER'', N''PANTS'', N''SLIM'', 12),
(@vid, N''FEMININE'', N''SEMI_OVER'', N''PANTS'', N''STRAIGHT'', 12),
(@vid, N''FEMININE'', N''SEMI_OVER'', N''PANTS'', N''TAPERED'', 13),
(@vid, N''FEMININE'', N''SEMI_OVER'', N''PANTS'', N''SEMI_WIDE'', 13),
(@vid, N''FEMININE'', N''SEMI_OVER'', N''PANTS'', N''WIDE'', 13),
(@vid, N''FEMININE'', N''SEMI_OVER'', N''PANTS'', N''BALLOON'', 12),
(@vid, N''FEMININE'', N''SEMI_OVER'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''FEMININE'', N''SEMI_OVER'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''FEMININE'', N''SEMI_OVER'', N''SKIRT'', N''FLARE'', 15),
(@vid, N''FEMININE'', N''OVER'', N''PANTS'', N''SKINNY'', 10),
(@vid, N''FEMININE'', N''OVER'', N''PANTS'', N''SLIM'', 11),
(@vid, N''FEMININE'', N''OVER'', N''PANTS'', N''STRAIGHT'', 11),
(@vid, N''FEMININE'', N''OVER'', N''PANTS'', N''TAPERED'', 12),
(@vid, N''FEMININE'', N''OVER'', N''PANTS'', N''SEMI_WIDE'', 13),
(@vid, N''FEMININE'', N''OVER'', N''PANTS'', N''WIDE'', 13),
(@vid, N''FEMININE'', N''OVER'', N''PANTS'', N''BALLOON'', 12),
(@vid, N''FEMININE'', N''OVER'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''FEMININE'', N''OVER'', N''SKIRT'', N''A_LINE'', 13),
(@vid, N''FEMININE'', N''OVER'', N''SKIRT'', N''FLARE'', 14),
(@vid, N''FEMININE'', N''LOOSE'', N''PANTS'', N''SKINNY'', 9),
(@vid, N''FEMININE'', N''LOOSE'', N''PANTS'', N''SLIM'', 11),
(@vid, N''FEMININE'', N''LOOSE'', N''PANTS'', N''STRAIGHT'', 12),
(@vid, N''FEMININE'', N''LOOSE'', N''PANTS'', N''TAPERED'', 13),
(@vid, N''FEMININE'', N''LOOSE'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''FEMININE'', N''LOOSE'', N''PANTS'', N''WIDE'', 13),
(@vid, N''FEMININE'', N''LOOSE'', N''PANTS'', N''BALLOON'', 12),
(@vid, N''FEMININE'', N''LOOSE'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''FEMININE'', N''LOOSE'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''FEMININE'', N''LOOSE'', N''SKIRT'', N''FLARE'', 14),
(@vid, N''CLASSIC'', N''SLIM'', N''PANTS'', N''SKINNY'', 10),
(@vid, N''CLASSIC'', N''SLIM'', N''PANTS'', N''SLIM'', 14),
(@vid, N''CLASSIC'', N''SLIM'', N''PANTS'', N''STRAIGHT'', 15),
(@vid, N''CLASSIC'', N''SLIM'', N''PANTS'', N''TAPERED'', 13),
(@vid, N''CLASSIC'', N''SLIM'', N''PANTS'', N''SEMI_WIDE'', 12),
(@vid, N''CLASSIC'', N''SLIM'', N''PANTS'', N''WIDE'', 11),
(@vid, N''CLASSIC'', N''SLIM'', N''PANTS'', N''BALLOON'', 8),
(@vid, N''CLASSIC'', N''SLIM'', N''SKIRT'', N''H_LINE'', 15),
(@vid, N''CLASSIC'', N''SLIM'', N''SKIRT'', N''A_LINE'', 15),
(@vid, N''CLASSIC'', N''SLIM'', N''SKIRT'', N''FLARE'', 14),
(@vid, N''CLASSIC'', N''REGULAR'', N''PANTS'', N''SKINNY'', 10),
(@vid, N''CLASSIC'', N''REGULAR'', N''PANTS'', N''SLIM'', 13),
(@vid, N''CLASSIC'', N''REGULAR'', N''PANTS'', N''STRAIGHT'', 15),
(@vid, N''CLASSIC'', N''REGULAR'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''CLASSIC'', N''REGULAR'', N''PANTS'', N''SEMI_WIDE'', 14),
(@vid, N''CLASSIC'', N''REGULAR'', N''PANTS'', N''WIDE'', 12),
(@vid, N''CLASSIC'', N''REGULAR'', N''PANTS'', N''BALLOON'', 9),
(@vid, N''CLASSIC'', N''REGULAR'', N''SKIRT'', N''H_LINE'', 15),
(@vid, N''CLASSIC'', N''REGULAR'', N''SKIRT'', N''A_LINE'', 15),
(@vid, N''CLASSIC'', N''REGULAR'', N''SKIRT'', N''FLARE'', 15),
(@vid, N''CLASSIC'', N''SEMI_OVER'', N''PANTS'', N''SKINNY'', 9),
(@vid, N''CLASSIC'', N''SEMI_OVER'', N''PANTS'', N''SLIM'', 12),
(@vid, N''CLASSIC'', N''SEMI_OVER'', N''PANTS'', N''STRAIGHT'', 13),
(@vid, N''CLASSIC'', N''SEMI_OVER'', N''PANTS'', N''TAPERED'', 14),
(@vid, N''CLASSIC'', N''SEMI_OVER'', N''PANTS'', N''SEMI_WIDE'', 13),
(@vid, N''CLASSIC'', N''SEMI_OVER'', N''PANTS'', N''WIDE'', 12),
(@vid, N''CLASSIC'', N''SEMI_OVER'', N''PANTS'', N''BALLOON'', 9),
(@vid, N''CLASSIC'', N''SEMI_OVER'', N''SKIRT'', N''H_LINE'', 14),
(@vid, N''CLASSIC'', N''SEMI_OVER'', N''SKIRT'', N''A_LINE'', 14),
(@vid, N''CLASSIC'', N''SEMI_OVER'', N''SKIRT'', N''FLARE'', 14),
(@vid, N''CLASSIC'', N''OVER'', N''PANTS'', N''SKINNY'', 8),
(@vid, N''CLASSIC'', N''OVER'', N''PANTS'', N''SLIM'', 9),
(@vid, N''CLASSIC'', N''OVER'', N''PANTS'', N''STRAIGHT'', 11),
(@vid, N''CLASSIC'', N''OVER'', N''PANTS'', N''TAPERED'', 12),
(@vid, N''CLASSIC'', N''OVER'', N''PANTS'', N''SEMI_WIDE'', 13),
(@vid, N''CLASSIC'', N''OVER'', N''PANTS'', N''WIDE'', 11),
(@vid, N''CLASSIC'', N''OVER'', N''PANTS'', N''BALLOON'', 8),
(@vid, N''CLASSIC'', N''OVER'', N''SKIRT'', N''H_LINE'', 12),
(@vid, N''CLASSIC'', N''OVER'', N''SKIRT'', N''A_LINE'', 12),
(@vid, N''CLASSIC'', N''OVER'', N''SKIRT'', N''FLARE'', 11),
(@vid, N''CLASSIC'', N''LOOSE'', N''PANTS'', N''SKINNY'', 8),
(@vid, N''CLASSIC'', N''LOOSE'', N''PANTS'', N''SLIM'', 10),
(@vid, N''CLASSIC'', N''LOOSE'', N''PANTS'', N''STRAIGHT'', 11),
(@vid, N''CLASSIC'', N''LOOSE'', N''PANTS'', N''TAPERED'', 12),
(@vid, N''CLASSIC'', N''LOOSE'', N''PANTS'', N''SEMI_WIDE'', 13),
(@vid, N''CLASSIC'', N''LOOSE'', N''PANTS'', N''WIDE'', 14),
(@vid, N''CLASSIC'', N''LOOSE'', N''PANTS'', N''BALLOON'', 9),
(@vid, N''CLASSIC'', N''LOOSE'', N''SKIRT'', N''H_LINE'', 13),
(@vid, N''CLASSIC'', N''LOOSE'', N''SKIRT'', N''A_LINE'', 12),
(@vid, N''CLASSIC'', N''LOOSE'', N''SKIRT'', N''FLARE'', 12);

IF (SELECT COUNT(*) FROM dbo.[STYLE]) <> 9 THROW 51001, ''STYLE count mismatch'', 1;

IF (SELECT COUNT(*) FROM dbo.[WEAR_ROLE]) <> 7 THROW 51001, ''WEAR_ROLE count mismatch'', 1;

IF (SELECT COUNT(*) FROM dbo.[CATEGORY]) <> 88 THROW 51001, ''CATEGORY count mismatch'', 1;

IF (SELECT COUNT(*) FROM dbo.[CATEGORY_ROLE]) <> 86 THROW 51001, ''CATEGORY_ROLE count mismatch'', 1;

IF (SELECT COUNT(*) FROM dbo.[COLOR]) <> 30 THROW 51001, ''COLOR count mismatch'', 1;

IF (SELECT COUNT(*) FROM dbo.[PATTERN_TYPE]) <> 12 THROW 51001, ''PATTERN_TYPE count mismatch'', 1;

IF (SELECT COUNT(*) FROM dbo.[MATERIAL_TYPE]) <> 14 THROW 51001, ''MATERIAL_TYPE count mismatch'', 1;

IF (SELECT COUNT(*) FROM dbo.[RULE_WEIGHT] WHERE version_id=@vid) <> 7 THROW 51001, ''RULE_WEIGHT count mismatch'', 1;

IF (SELECT COUNT(*) FROM dbo.[COLOR_PAIR] WHERE version_id=@vid) <> 465 THROW 51001, ''COLOR_PAIR count mismatch'', 1;

IF (SELECT COUNT(*) FROM dbo.[FIT_PAIR] WHERE version_id=@vid) <> 500 THROW 51001, ''FIT_PAIR count mismatch'', 1;

IF (SELECT SUM(points) FROM dbo.RULE_WEIGHT WHERE version_id=@vid) <> 100 THROW 51002, ''Weight mismatch'', 1;

IF EXISTS (
    SELECT 1 FROM dbo.COLOR_PAIR p
    WHERE p.version_id=@vid AND (
      NOT EXISTS (SELECT 1 FROM dbo.COLOR a WHERE a.id=p.color_a_id) OR
      NOT EXISTS (SELECT 1 FROM dbo.COLOR b WHERE b.id=p.color_b_id)))
    THROW 51101, ''Unmapped color in the active grid.'', 1;
IF EXISTS (
    SELECT 1 FROM dbo.FIT_PAIR f
    WHERE f.version_id=@vid AND (
      f.upper_fit NOT IN (''SLIM'',''REGULAR'',''SEMI_OVER'',''OVER'',''LOOSE'') OR
      (f.lower_group=''PANTS'' AND f.lower_fit NOT IN (''SKINNY'',''SLIM'',''STRAIGHT'',''TAPERED'',''SEMI_WIDE'',''WIDE'',''BALLOON'')) OR
      (f.lower_group=''SKIRT'' AND f.lower_fit NOT IN (''H_LINE'',''A_LINE'',''FLARE'')) OR
      (f.style_code<>''BASE'' AND NOT EXISTS (SELECT 1 FROM dbo.STYLE st WHERE st.code=f.style_code))))
    THROW 51102, ''Invalid fit grid key.'', 1;
IF EXISTS (SELECT 1 FROM dbo.STYLE WHERE code=''BASE'')
    THROW 51103, ''BASE is reserved for the default fit grid.'', 1;
DECLARE @config NVARCHAR(MAX)=(SELECT config_json FROM dbo.RULE_VERSION WHERE id=@vid);
IF (SELECT COUNT(*) FROM OPENJSON(@config, ''$.pattern''))<>595
    THROW 51104, ''Expected 595 pattern rows.'', 1;

UPDATE dbo.RULE_VERSION SET active=1, published_at=SYSUTCDATETIME() WHERE id=@vid;';
-- 3. Check initial data, schema, and logical links
EXEC sys.sp_executesql N'DECLARE @vid BIGINT = (SELECT id FROM dbo.RULE_VERSION WHERE active=1);
IF @vid IS NULL THROW 51003, ''No active rule'', 1;
IF (SELECT COUNT(*) FROM dbo.[STYLE]) <> 9 THROW 51001, ''STYLE count mismatch'', 1;
IF (SELECT COUNT(*) FROM dbo.[WEAR_ROLE]) <> 7 THROW 51001, ''WEAR_ROLE count mismatch'', 1;
IF (SELECT COUNT(*) FROM dbo.[CATEGORY]) <> 88 THROW 51001, ''CATEGORY count mismatch'', 1;
IF (SELECT COUNT(*) FROM dbo.[CATEGORY_ROLE]) <> 86 THROW 51001, ''CATEGORY_ROLE count mismatch'', 1;
IF (SELECT COUNT(*) FROM dbo.[COLOR]) <> 30 THROW 51001, ''COLOR count mismatch'', 1;
IF (SELECT COUNT(*) FROM dbo.[PATTERN_TYPE]) <> 12 THROW 51001, ''PATTERN_TYPE count mismatch'', 1;
IF (SELECT COUNT(*) FROM dbo.[MATERIAL_TYPE]) <> 14 THROW 51001, ''MATERIAL_TYPE count mismatch'', 1;
IF (SELECT COUNT(*) FROM dbo.[RULE_WEIGHT] WHERE version_id=@vid) <> 7 THROW 51001, ''RULE_WEIGHT count mismatch'', 1;
IF (SELECT COUNT(*) FROM dbo.[COLOR_PAIR] WHERE version_id=@vid) <> 465 THROW 51001, ''COLOR_PAIR count mismatch'', 1;
IF (SELECT COUNT(*) FROM dbo.[FIT_PAIR] WHERE version_id=@vid) <> 500 THROW 51001, ''FIT_PAIR count mismatch'', 1;
IF (SELECT SUM(points) FROM dbo.RULE_WEIGHT WHERE version_id=@vid) <> 100 THROW 51002, ''Weight mismatch'', 1;
IF EXISTS (SELECT 1 FROM dbo.CATEGORY c WHERE c.depth=3 AND NOT EXISTS
 (SELECT 1 FROM dbo.CATEGORY_ROLE r WHERE r.category_id=c.id AND r.is_default=1))
 THROW 51004, ''Missing default role'', 1;
IF EXISTS (SELECT 1 FROM dbo.FIT_PAIR p WHERE p.version_id=@vid AND p.style_code<>''BASE''
 AND NOT EXISTS (SELECT 1 FROM dbo.STYLE s WHERE s.code=p.style_code))
 THROW 51005, ''Unknown style'', 1;
IF EXISTS (SELECT 1 FROM dbo.CLOTHING c WHERE NOT EXISTS
 (SELECT 1 FROM dbo.CLOTHING_ROLE r WHERE r.clothing_id=c.id))
 THROW 51006, ''Missing clothing role'', 1;
IF EXISTS (SELECT 1 FROM dbo.CLOTHING c LEFT JOIN dbo.IMAGE_UPLOAD u ON u.clothing_id=c.id
 WHERE (c.image_type=''UPLOAD'' AND u.id IS NULL) OR (c.image_type<>''UPLOAD'' AND u.id IS NOT NULL))
 THROW 51007, ''Incorrect upload link'', 1;
SELECT depth, COUNT(*) AS category_count FROM dbo.CATEGORY GROUP BY depth ORDER BY depth;
SELECT factor, points FROM dbo.RULE_WEIGHT WHERE version_id=@vid ORDER BY factor;
IF EXISTS (SELECT 1 FROM dbo.MEMBER_STYLE GROUP BY member_id HAVING COUNT(*)<>MAX(priority))
 THROW 51008, ''Style rank gap'', 1;
IF EXISTS (SELECT 1 FROM dbo.[MEMBER] m WHERE m.status=''ACTIVE'' AND NOT EXISTS (SELECT 1 FROM dbo.LOGIN_ACCOUNT a WHERE a.member_id=m.id AND a.provider=''EMAIL''))
 THROW 51009, ''Missing email account'', 1;
IF EXISTS (SELECT 1 FROM dbo.REFRESH_SESSION GROUP BY member_id,family_id HAVING MIN(expires_at)<>MAX(expires_at))
 THROW 51010, ''Refresh expiry changed'', 1;
IF (SELECT COUNT(*) FROM dbo.CATEGORY WHERE depth=3)<>62 OR (SELECT COUNT(*) FROM dbo.CATEGORY WHERE depth=1)<>5
 THROW 51011, ''Category depth counts'', 1;
IF EXISTS (SELECT 1 FROM dbo.COLOR WHERE hex COLLATE Latin1_General_100_BIN2 NOT LIKE ''#[0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F]'')
 THROW 51012, ''Invalid hex code'', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.PATTERN_TYPE WHERE id=1 AND code=''SOLID'' AND default_strength=0)
 THROW 51013, ''Invalid SOLID reference'', 1;
IF EXISTS (SELECT 1 FROM dbo.CLOTHING c JOIN dbo.PATTERN_TYPE p ON p.id=c.pattern_id
 WHERE (p.code=''SOLID'' AND c.pattern_strength<>0) OR (p.code<>''SOLID'' AND c.pattern_strength=0))
 THROW 51014, ''Pattern mismatch'', 1;
IF EXISTS (
    SELECT 1 FROM dbo.COLOR_PAIR p
    WHERE p.version_id=@vid AND (
      NOT EXISTS (SELECT 1 FROM dbo.COLOR a WHERE a.id=p.color_a_id) OR
      NOT EXISTS (SELECT 1 FROM dbo.COLOR b WHERE b.id=p.color_b_id)))
    THROW 51101, ''Unmapped color in the active grid.'', 1;
IF EXISTS (
    SELECT 1 FROM dbo.FIT_PAIR f
    WHERE f.version_id=@vid AND (
      f.upper_fit NOT IN (''SLIM'',''REGULAR'',''SEMI_OVER'',''OVER'',''LOOSE'') OR
      (f.lower_group=''PANTS'' AND f.lower_fit NOT IN (''SKINNY'',''SLIM'',''STRAIGHT'',''TAPERED'',''SEMI_WIDE'',''WIDE'',''BALLOON'')) OR
      (f.lower_group=''SKIRT'' AND f.lower_fit NOT IN (''H_LINE'',''A_LINE'',''FLARE'')) OR
      (f.style_code<>''BASE'' AND NOT EXISTS (SELECT 1 FROM dbo.STYLE st WHERE st.code=f.style_code))))
    THROW 51102, ''Invalid fit grid key.'', 1;
IF EXISTS (SELECT 1 FROM dbo.STYLE WHERE code=''BASE'')
    THROW 51103, ''BASE is reserved for the default fit grid.'', 1;
DECLARE @config NVARCHAR(MAX)=(SELECT config_json FROM dbo.RULE_VERSION WHERE id=@vid);
IF (SELECT COUNT(*) FROM OPENJSON(@config, ''$.pattern''))<>595
    THROW 51104, ''Expected 595 pattern rows.'', 1;
SET NOCOUNT ON;
DECLARE @expected TABLE(table_name SYSNAME PRIMARY KEY);
INSERT INTO @expected (table_name) VALUES (N''MEMBER''), (N''LOGIN_ACCOUNT''), (N''REFRESH_SESSION''), (N''STYLE''), (N''MEMBER_STYLE''), (N''CATEGORY''), (N''WEAR_ROLE''), (N''CATEGORY_ROLE''), (N''COLOR''), (N''PATTERN_TYPE''), (N''MATERIAL_TYPE''), (N''BRAND''), (N''PRODUCT''), (N''CLOTHING''), (N''CLOTHING_STYLE''), (N''CLOTHING_ROLE''), (N''CLOTHING_SEASON''), (N''IMAGE_UPLOAD''), (N''RULE_VERSION''), (N''RULE_WEIGHT''), (N''COLOR_PAIR''), (N''FIT_PAIR''), (N''REC_SESSION''), (N''REC_SEEN'');
IF EXISTS (SELECT 1 FROM @expected e WHERE OBJECT_ID(N''dbo.''+QUOTENAME(e.table_name),N''U'') IS NULL)
 THROW 51120, ''Missing table.'', 1;
DECLARE @indexes TABLE(table_name SYSNAME, index_name SYSNAME);
INSERT INTO @indexes (table_name,index_name) VALUES (N''IMAGE_UPLOAD'',N''IX_IMAGE_UPLOAD_clothing_id''), (N''RULE_VERSION'',N''IX_RULE_VERSION_active''), (N''COLOR'',N''IX_COLOR_quick_order''), (N''CLOTHING'',N''IX_CLOTHING_member_id_category_id_id''), (N''CLOTHING'',N''IX_CLOTHING_member_id_color_id_id''), (N''CLOTHING_STYLE'',N''IX_CLOTHING_STYLE_style_id_clothing_id''), (N''CLOTHING_SEASON'',N''IX_CLOTHING_SEASON_season_code_clothing_id''), (N''LOGIN_ACCOUNT'',N''IX_LOGIN_ACCOUNT_member_id''), (N''REFRESH_SESSION'',N''IX_REFRESH_SESSION_member_id_family_id''), (N''REFRESH_SESSION'',N''IX_REFRESH_SESSION_member_id_expires_at''), (N''IMAGE_UPLOAD'',N''IX_IMAGE_UPLOAD_state_expires_at''), (N''REC_SESSION'',N''IX_REC_SESSION_expires_at''), (N''BRAND'',N''IX_BRAND_name''), (N''PRODUCT'',N''IX_PRODUCT_search''), (N''CLOTHING'',N''IX_CLOTHING_product'');
IF EXISTS (SELECT 1 FROM @indexes e WHERE NOT EXISTS (SELECT 1 FROM sys.indexes i WHERE
 i.object_id=OBJECT_ID(N''dbo.''+QUOTENAME(e.table_name)) AND i.name=e.index_name AND i.is_disabled=0))
 THROW 51121, ''Missing or disabled application index.'', 1;
IF EXISTS (SELECT 1 FROM sys.foreign_keys f JOIN @expected e ON f.parent_object_id=OBJECT_ID(N''dbo.''+QUOTENAME(e.table_name)))
 THROW 51122, ''Unexpected physical relationship constraint.'', 1;
IF EXISTS (SELECT 1 FROM (
SELECT rule_name, issue_count FROM (
SELECT ''LOGIN_ACCOUNT.member_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[LOGIN_ACCOUNT] c WHERE c.[member_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MEMBER] p WHERE p.id=c.[member_id])
UNION ALL
SELECT ''REFRESH_SESSION.member_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[REFRESH_SESSION] c WHERE c.[member_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MEMBER] p WHERE p.id=c.[member_id])
UNION ALL
SELECT ''MEMBER_STYLE.member_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[MEMBER_STYLE] c WHERE c.[member_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MEMBER] p WHERE p.id=c.[member_id])
UNION ALL
SELECT ''MEMBER_STYLE.style_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[MEMBER_STYLE] c WHERE c.[style_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[STYLE] p WHERE p.id=c.[style_id])
UNION ALL
SELECT ''CATEGORY.parent_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CATEGORY] c WHERE c.[parent_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CATEGORY] p WHERE p.id=c.[parent_id] AND p.depth=c.depth-1)
UNION ALL
SELECT ''CATEGORY_ROLE.category_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CATEGORY_ROLE] c WHERE c.[category_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CATEGORY] p WHERE p.id=c.[category_id] AND p.depth=3)
UNION ALL
SELECT ''CATEGORY_ROLE.role_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CATEGORY_ROLE] c WHERE c.[role_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[WEAR_ROLE] p WHERE p.id=c.[role_id])
UNION ALL
SELECT ''CLOTHING.member_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[member_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MEMBER] p WHERE p.id=c.[member_id])
UNION ALL
SELECT ''CLOTHING.category_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[category_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CATEGORY] p WHERE p.id=c.[category_id] AND p.depth=3)
UNION ALL
SELECT ''CLOTHING.color_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[color_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[COLOR] p WHERE p.id=c.[color_id])
UNION ALL
SELECT ''CLOTHING.secondary_color_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[secondary_color_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[COLOR] p WHERE p.id=c.[secondary_color_id])
UNION ALL
SELECT ''CLOTHING.pattern_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[pattern_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[PATTERN_TYPE] p WHERE p.id=c.[pattern_id])
UNION ALL
SELECT ''CLOTHING.material_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[material_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MATERIAL_TYPE] p WHERE p.id=c.[material_id])
UNION ALL
SELECT ''CLOTHING.secondary_material_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[secondary_material_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MATERIAL_TYPE] p WHERE p.id=c.[secondary_material_id])
UNION ALL
SELECT ''CLOTHING_STYLE.clothing_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING_STYLE] c WHERE c.[clothing_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CLOTHING] p WHERE p.id=c.[clothing_id])
UNION ALL
SELECT ''CLOTHING_STYLE.style_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING_STYLE] c WHERE c.[style_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[STYLE] p WHERE p.id=c.[style_id])
UNION ALL
SELECT ''CLOTHING_ROLE.clothing_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING_ROLE] c WHERE c.[clothing_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CLOTHING] p WHERE p.id=c.[clothing_id])
UNION ALL
SELECT ''CLOTHING_ROLE.role_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING_ROLE] c WHERE c.[role_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[WEAR_ROLE] p WHERE p.id=c.[role_id])
UNION ALL
SELECT ''CLOTHING_SEASON.clothing_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING_SEASON] c WHERE c.[clothing_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CLOTHING] p WHERE p.id=c.[clothing_id])
UNION ALL
SELECT ''IMAGE_UPLOAD.member_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[IMAGE_UPLOAD] c WHERE c.[member_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MEMBER] p WHERE p.id=c.[member_id])
UNION ALL
SELECT ''IMAGE_UPLOAD.clothing_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[IMAGE_UPLOAD] c WHERE c.[clothing_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CLOTHING] p WHERE p.id=c.[clothing_id] AND p.member_id=c.member_id)
UNION ALL
SELECT ''RULE_WEIGHT.version_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[RULE_WEIGHT] c WHERE c.[version_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[RULE_VERSION] p WHERE p.id=c.[version_id])
UNION ALL
SELECT ''COLOR_PAIR.version_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[COLOR_PAIR] c WHERE c.[version_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[RULE_VERSION] p WHERE p.id=c.[version_id])
UNION ALL
SELECT ''COLOR_PAIR.color_a_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[COLOR_PAIR] c WHERE c.[color_a_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[COLOR] p WHERE p.id=c.[color_a_id])
UNION ALL
SELECT ''COLOR_PAIR.color_b_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[COLOR_PAIR] c WHERE c.[color_b_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[COLOR] p WHERE p.id=c.[color_b_id])
UNION ALL
SELECT ''FIT_PAIR.version_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[FIT_PAIR] c WHERE c.[version_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[RULE_VERSION] p WHERE p.id=c.[version_id])
UNION ALL
SELECT ''REC_SESSION.member_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[REC_SESSION] c WHERE c.[member_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MEMBER] p WHERE p.id=c.[member_id])
UNION ALL
SELECT ''REC_SESSION.version_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[REC_SESSION] c WHERE c.[version_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[RULE_VERSION] p WHERE p.id=c.[version_id])
UNION ALL
SELECT ''REC_SEEN.session_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[REC_SEEN] c WHERE c.[session_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[REC_SESSION] p WHERE p.id=c.[session_id])
UNION ALL
SELECT ''CLOTHING.product_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[product_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[PRODUCT] p WHERE p.id=c.[product_id])
UNION ALL
SELECT ''PRODUCT.brand_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[PRODUCT] c WHERE c.[brand_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[BRAND] p WHERE p.id=c.[brand_id])
UNION ALL
SELECT ''PRODUCT.category_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[PRODUCT] c WHERE c.[category_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CATEGORY] p WHERE p.id=c.[category_id] AND p.depth=3)
UNION ALL
SELECT ''PRODUCT.color_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[PRODUCT] c WHERE c.[color_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[COLOR] p WHERE p.id=c.[color_id])
UNION ALL
SELECT ''PRODUCT.material_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[PRODUCT] c WHERE c.[material_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MATERIAL_TYPE] p WHERE p.id=c.[material_id])
UNION ALL
SELECT ''PRODUCT.secondary_material_id'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[PRODUCT] c WHERE c.[secondary_material_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MATERIAL_TYPE] p WHERE p.id=c.[secondary_material_id])
UNION ALL
SELECT ''CLOTHING_ROLE.allowed'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.CLOTHING_ROLE r JOIN dbo.CLOTHING c ON c.id=r.clothing_id WHERE NOT EXISTS (SELECT 1 FROM dbo.CATEGORY_ROLE a WHERE a.category_id=c.category_id AND a.role_id=r.role_id)
UNION ALL
SELECT ''CLOTHING.role_missing'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.CLOTHING c WHERE NOT EXISTS (SELECT 1 FROM dbo.CLOTHING_ROLE r WHERE r.clothing_id=c.id)
UNION ALL
SELECT ''CATEGORY.default_role'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.CATEGORY c WHERE c.depth=3 AND NOT EXISTS (SELECT 1 FROM dbo.CATEGORY_ROLE r WHERE r.category_id=c.id AND r.is_default=1)
UNION ALL
SELECT ''CLOTHING.upload'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.CLOTHING c LEFT JOIN dbo.IMAGE_UPLOAD u ON u.clothing_id=c.id WHERE (c.image_type=''UPLOAD'' AND u.id IS NULL) OR (c.image_type<>''UPLOAD'' AND u.id IS NOT NULL)
UNION ALL
SELECT ''FIT_PAIR.style_code'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.FIT_PAIR f WHERE f.style_code<>''BASE'' AND NOT EXISTS (SELECT 1 FROM dbo.STYLE s WHERE s.code=f.style_code)
UNION ALL
SELECT ''MEMBER.account'' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[MEMBER] m WHERE m.status=''ACTIVE'' AND NOT EXISTS (SELECT 1 FROM dbo.LOGIN_ACCOUNT a WHERE a.member_id=m.id)
UNION ALL
SELECT ''RULE_VERSION.active'', CAST(1 AS BIGINT) WHERE (SELECT COUNT(*) FROM dbo.RULE_VERSION WHERE active=1)<>1
UNION ALL
SELECT ''RULE_WEIGHT.total'',COUNT_BIG(*) FROM dbo.RULE_VERSION v
 WHERE v.published_at IS NOT NULL AND ((SELECT COUNT(*) FROM dbo.RULE_WEIGHT w WHERE w.version_id=v.id)<>7
 OR (SELECT SUM(w.points) FROM dbo.RULE_WEIGHT w WHERE w.version_id=v.id)<>100)
UNION ALL
SELECT ''REC_SESSION.unpublished'',COUNT_BIG(*) FROM dbo.REC_SESSION r
 JOIN dbo.RULE_VERSION v ON r.version_id=v.id WHERE v.published_at IS NULL
) audit_result WHERE issue_count>0
) AS failures)
 THROW 51123, ''Logical reference check failed. Run 04-audit.sql for details.'', 1;

';
 COMMIT TRANSACTION;
 SELECT 'PASS' AS result,DB_NAME() AS database_name,24 AS verified_tables,15 AS verified_indexes,0 AS link_errors;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK TRANSACTION;
 THROW;
END CATCH;
