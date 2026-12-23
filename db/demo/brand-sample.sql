SET XACT_ABORT ON;
IF @@TRANCOUNT <> 0 THROW 51020, 'Use a dedicated connection.', 1;
BEGIN TRY
BEGIN TRANSACTION;
IF EXISTS (SELECT 1 FROM dbo.BRAND WHERE code='DEMO_MC') THROW 51021, 'Demo brand already exists.', 1;
DECLARE @category BIGINT=(SELECT id FROM dbo.CATEGORY WHERE code='OXFORD_SHIRT');
DECLARE @white BIGINT=(SELECT id FROM dbo.COLOR WHERE code='WHITE');
DECLARE @navy BIGINT=(SELECT id FROM dbo.COLOR WHERE code='NAVY');
DECLARE @cotton BIGINT=(SELECT id FROM dbo.MATERIAL_TYPE WHERE code='COTTON');
IF @category IS NULL OR @white IS NULL OR @navy IS NULL OR @cotton IS NULL
 THROW 51022, 'Load catalog first.', 1;
INSERT INTO dbo.BRAND (code,name) VALUES ('DEMO_MC',N'예시브랜드');
DECLARE @brand BIGINT=CONVERT(BIGINT,SCOPE_IDENTITY());
INSERT INTO dbo.PRODUCT (brand_id,product_code,variant_code,name,category_id,color_id,material_id)
VALUES (@brand,N'SH-01',N'WH',N'옥스퍼드 셔츠',@category,@white,@cotton),
       (@brand,N'SH-01',N'NV',N'옥스퍼드 셔츠',@category,@navy,@cotton);
SELECT b.name AS brand_name,p.id AS product_id,p.name,p.product_code,p.variant_code,c.name AS color_name
FROM dbo.PRODUCT p JOIN dbo.BRAND b ON b.id=p.brand_id LEFT JOIN dbo.COLOR c ON c.id=p.color_id
WHERE p.brand_id=@brand AND b.active=1 AND p.active=1 ORDER BY p.id;
COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE()<>0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
