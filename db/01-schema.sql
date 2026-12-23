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
BEGIN TRY
BEGIN TRANSACTION;

CREATE TABLE dbo.[MEMBER] (
    [id] BIGINT IDENTITY(1,1) NOT NULL,
    [nickname] NVARCHAR(50) NOT NULL,
    [preference_type] VARCHAR(20) NULL,
    [region_code] VARCHAR(40) NULL,
    [wardrobe_version] BIGINT NOT NULL DEFAULT (0),
    [status] VARCHAR(20) NOT NULL DEFAULT ('ACTIVE'),
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [updated_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [deleted_at] DATETIME2(3) NULL,
    CONSTRAINT PK_MEMBER PRIMARY KEY ([id]),
    CONSTRAINT CK_MEMBER_0 CHECK ([preference_type] IN ('MALE','FEMALE','UNISEX')),
    CONSTRAINT CK_MEMBER_1 CHECK (wardrobe_version>=0),
    CONSTRAINT CK_MEMBER_2 CHECK (LEN(LTRIM(RTRIM(nickname)))>0),
    CONSTRAINT CK_MEMBER_3 CHECK ([status] IN ('ACTIVE','SUSPENDED','WITHDRAWN')),
    CONSTRAINT CK_MEMBER_4 CHECK ((status='WITHDRAWN' AND deleted_at IS NOT NULL AND deleted_at>=created_at) OR (status<>'WITHDRAWN' AND deleted_at IS NULL)),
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
    CONSTRAINT CK_LOGIN_ACCOUNT_0 CHECK (provider='EMAIL'),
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
    CONSTRAINT CK_CATEGORY_2 CHECK ((depth<3 AND fit_group IS NULL AND length_mode IS NULL AND length_group IS NULL AND fixed_length_code IS NULL AND default_warmth IS NULL) OR (depth=3 AND fit_group IS NOT NULL AND length_mode IS NOT NULL AND ((length_mode='FIXED' AND length_group IS NOT NULL AND fixed_length_code IS NOT NULL) OR (length_mode='OPTIONAL' AND length_group IS NOT NULL AND fixed_length_code IS NULL) OR (length_mode='NONE' AND length_group IS NULL AND fixed_length_code IS NULL)))),
    CONSTRAINT CK_CATEGORY_3 CHECK ([fit_group] IN ('UPPER','PANTS','SKIRT','NONE')),
    CONSTRAINT CK_CATEGORY_4 CHECK ([length_group] IN ('TOP','OUTER','PANTS','SKIRT_DRESS')),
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
    CONSTRAINT CK_PATTERN_TYPE_0 CHECK ((code='SOLID' AND default_strength=0) OR (code<>'SOLID' AND default_strength BETWEEN 1 AND 3)),
    CONSTRAINT CK_PATTERN_TYPE_1 CHECK (sort_order>=0),
    CONSTRAINT CK_PATTERN_TYPE_2 CHECK (updated_at>=created_at),
    CONSTRAINT CK_PATTERN_TYPE_3 CHECK (LEN(LTRIM(RTRIM(code)))>0 AND LEN(LTRIM(RTRIM(name)))>0),
    CONSTRAINT CK_PATTERN_TYPE_4 CHECK ((id=1 AND code='SOLID') OR (id<>1 AND code<>'SOLID'))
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
    [season_mode] VARCHAR(6) NOT NULL DEFAULT ('AUTO'),
    [pattern_id] BIGINT NOT NULL,
    [pattern_strength] TINYINT NOT NULL,
    [fit] VARCHAR(20) NOT NULL,
    [length_code] VARCHAR(20) NULL,
    [material_id] BIGINT NULL,
    [secondary_material_id] BIGINT NULL,
    [water_resistance] VARCHAR(20) NOT NULL DEFAULT ('UNKNOWN'),
    [registration_type] VARCHAR(10) NOT NULL,
    [product_id] BIGINT NULL,
    [custom_brand] NVARCHAR(100) NULL,
    [custom_product_code] NVARCHAR(100) NULL,
    [image_type] VARCHAR(20) NOT NULL DEFAULT ('DEFAULT'),
    [size_label] NVARCHAR(50) NULL,
    [memo] NVARCHAR(1000) NULL,
    [created_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    [updated_at] DATETIME2(3) NOT NULL DEFAULT (SYSUTCDATETIME()),
    CONSTRAINT PK_CLOTHING PRIMARY KEY ([id]),
    CONSTRAINT CK_CLOTHING_1 CHECK ([type_code] IN ('MALE','FEMALE','UNISEX')),
    CONSTRAINT CK_CLOTHING_2 CHECK (color_id<>secondary_color_id),
    CONSTRAINT CK_CLOTHING_3 CHECK ((thickness IS NULL AND warmth IS NULL) OR (thickness IS NOT NULL AND warmth IS NOT NULL AND thickness BETWEEN 1 AND 5 AND warmth BETWEEN 1 AND 5)),
    CONSTRAINT CK_CLOTHING_4 CHECK ([season_mode] IN ('AUTO','MANUAL')),
    CONSTRAINT CK_CLOTHING_5 CHECK ((pattern_id=1 AND pattern_strength=0) OR (pattern_id<>1 AND pattern_strength BETWEEN 1 AND 3)),
    CONSTRAINT CK_CLOTHING_6 CHECK (secondary_material_id IS NULL OR (material_id IS NOT NULL AND material_id<>secondary_material_id)),
    CONSTRAINT CK_CLOTHING_7 CHECK ([water_resistance] IN ('UNKNOWN','NONE','WATER_REPELLENT','WATERPROOF')),
    CONSTRAINT CK_CLOTHING_8 CHECK (image_type IN ('DEFAULT','UPLOAD') OR (image_type='PRODUCT' AND registration_type='BRAND')),
    CONSTRAINT CK_CLOTHING_9 CHECK ((registration_type='BRAND' AND product_id IS NOT NULL AND custom_brand IS NULL AND custom_product_code IS NULL) OR (registration_type='CUSTOM' AND product_id IS NULL))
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
    CONSTRAINT CK_CLOTHING_SEASON_0 CHECK ([season_code] IN ('SPRING','SUMMER','FALL','WINTER'))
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
    CONSTRAINT CK_IMAGE_UPLOAD_0 CHECK ((state='ATTACHED' AND clothing_id IS NOT NULL) OR (state IN ('PENDING','EXPIRED','DETACHED') AND clothing_id IS NULL))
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
    CONSTRAINT CK_RULE_WEIGHT_0 CHECK ([factor] IN ('COLOR','TONE','TEMPERATURE','STYLE','FIT','WEATHER','PATTERN')),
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
    CONSTRAINT CK_FIT_PAIR_1 CHECK ([lower_group] IN ('PANTS','SKIRT'))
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

CREATE UNIQUE INDEX IX_LOGIN_ACCOUNT_member_id ON dbo.[LOGIN_ACCOUNT] ([member_id]) WHERE provider='EMAIL';

CREATE UNIQUE INDEX IX_REFRESH_SESSION_member_id_family_id ON dbo.[REFRESH_SESSION] ([member_id], [family_id]) WHERE revoked_at IS NULL;

CREATE INDEX IX_REFRESH_SESSION_member_id_expires_at ON dbo.[REFRESH_SESSION] ([member_id], [expires_at]);

CREATE INDEX IX_IMAGE_UPLOAD_state_expires_at ON dbo.[IMAGE_UPLOAD] ([state], [expires_at]);

CREATE INDEX IX_REC_SESSION_expires_at ON dbo.[REC_SESSION] ([expires_at]);

CREATE INDEX IX_BRAND_name ON dbo.[BRAND] ([name], [id]);
CREATE INDEX IX_PRODUCT_search ON dbo.[PRODUCT] ([brand_id], [active], [name]);
CREATE INDEX IX_CLOTHING_product ON dbo.[CLOTHING] ([product_id]) WHERE product_id IS NOT NULL;

COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
