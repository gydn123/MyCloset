DECLARE @vid BIGINT = (SELECT id FROM dbo.RULE_VERSION WHERE active=1);
IF @vid IS NULL THROW 51003, 'No active rule', 1;
IF (SELECT COUNT(*) FROM dbo.[STYLE]) <> 9 THROW 51001, 'STYLE count mismatch', 1;
IF (SELECT COUNT(*) FROM dbo.[WEAR_ROLE]) <> 7 THROW 51001, 'WEAR_ROLE count mismatch', 1;
IF (SELECT COUNT(*) FROM dbo.[CATEGORY]) <> 88 THROW 51001, 'CATEGORY count mismatch', 1;
IF (SELECT COUNT(*) FROM dbo.[CATEGORY_ROLE]) <> 86 THROW 51001, 'CATEGORY_ROLE count mismatch', 1;
IF (SELECT COUNT(*) FROM dbo.[COLOR]) <> 30 THROW 51001, 'COLOR count mismatch', 1;
IF (SELECT COUNT(*) FROM dbo.[PATTERN_TYPE]) <> 12 THROW 51001, 'PATTERN_TYPE count mismatch', 1;
IF (SELECT COUNT(*) FROM dbo.[MATERIAL_TYPE]) <> 14 THROW 51001, 'MATERIAL_TYPE count mismatch', 1;
IF (SELECT COUNT(*) FROM dbo.[RULE_WEIGHT] WHERE version_id=@vid) <> 7 THROW 51001, 'RULE_WEIGHT count mismatch', 1;
IF (SELECT COUNT(*) FROM dbo.[COLOR_PAIR] WHERE version_id=@vid) <> 465 THROW 51001, 'COLOR_PAIR count mismatch', 1;
IF (SELECT COUNT(*) FROM dbo.[FIT_PAIR] WHERE version_id=@vid) <> 500 THROW 51001, 'FIT_PAIR count mismatch', 1;
IF (SELECT SUM(points) FROM dbo.RULE_WEIGHT WHERE version_id=@vid) <> 100 THROW 51002, 'Weight mismatch', 1;
IF EXISTS (SELECT 1 FROM dbo.CATEGORY c WHERE c.depth=3 AND NOT EXISTS
 (SELECT 1 FROM dbo.CATEGORY_ROLE r WHERE r.category_id=c.id AND r.is_default=1))
 THROW 51004, 'Missing default role', 1;
IF EXISTS (SELECT 1 FROM dbo.FIT_PAIR p WHERE p.version_id=@vid AND p.style_code<>'BASE'
 AND NOT EXISTS (SELECT 1 FROM dbo.STYLE s WHERE s.code=p.style_code))
 THROW 51005, 'Unknown style', 1;
IF EXISTS (SELECT 1 FROM dbo.CLOTHING c WHERE NOT EXISTS
 (SELECT 1 FROM dbo.CLOTHING_ROLE r WHERE r.clothing_id=c.id))
 THROW 51006, 'Missing clothing role', 1;
IF EXISTS (SELECT 1 FROM dbo.CLOTHING c LEFT JOIN dbo.IMAGE_UPLOAD u ON u.clothing_id=c.id
 WHERE (c.image_type='UPLOAD' AND u.id IS NULL) OR (c.image_type<>'UPLOAD' AND u.id IS NOT NULL))
 THROW 51007, 'Incorrect upload link', 1;
SELECT depth, COUNT(*) AS category_count FROM dbo.CATEGORY GROUP BY depth ORDER BY depth;
SELECT factor, points FROM dbo.RULE_WEIGHT WHERE version_id=@vid ORDER BY factor;
IF EXISTS (SELECT 1 FROM dbo.MEMBER_STYLE GROUP BY member_id HAVING COUNT(*)<>MAX(priority))
 THROW 51008, 'Style rank gap', 1;
IF EXISTS (SELECT 1 FROM dbo.[MEMBER] m WHERE m.status='ACTIVE' AND NOT EXISTS (SELECT 1 FROM dbo.LOGIN_ACCOUNT a WHERE a.member_id=m.id AND a.provider='EMAIL'))
 THROW 51009, 'Missing email account', 1;
IF EXISTS (SELECT 1 FROM dbo.REFRESH_SESSION GROUP BY member_id,family_id HAVING MIN(expires_at)<>MAX(expires_at))
 THROW 51010, 'Refresh expiry changed', 1;
IF (SELECT COUNT(*) FROM dbo.CATEGORY WHERE depth=3)<>62 OR (SELECT COUNT(*) FROM dbo.CATEGORY WHERE depth=1)<>5
 THROW 51011, 'Category depth counts', 1;
IF EXISTS (SELECT 1 FROM dbo.COLOR WHERE hex COLLATE Latin1_General_100_BIN2 NOT LIKE '#[0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F][0-9A-F]')
 THROW 51012, 'Invalid hex code', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.PATTERN_TYPE WHERE id=1 AND code='SOLID' AND default_strength=0)
 THROW 51013, 'Invalid SOLID reference', 1;
IF EXISTS (SELECT 1 FROM dbo.CLOTHING c JOIN dbo.PATTERN_TYPE p ON p.id=c.pattern_id
 WHERE (p.code='SOLID' AND c.pattern_strength<>0) OR (p.code<>'SOLID' AND c.pattern_strength=0))
 THROW 51014, 'Pattern mismatch', 1;
IF EXISTS (
    SELECT 1 FROM dbo.COLOR_PAIR p
    WHERE p.version_id=@vid AND (
      NOT EXISTS (SELECT 1 FROM dbo.COLOR a WHERE a.id=p.color_a_id) OR
      NOT EXISTS (SELECT 1 FROM dbo.COLOR b WHERE b.id=p.color_b_id)))
    THROW 51101, 'Unmapped color in the active grid.', 1;
IF EXISTS (
    SELECT 1 FROM dbo.FIT_PAIR f
    WHERE f.version_id=@vid AND (
      f.upper_fit NOT IN ('SLIM','REGULAR','SEMI_OVER','OVER','LOOSE') OR
      (f.lower_group='PANTS' AND f.lower_fit NOT IN ('SKINNY','SLIM','STRAIGHT','TAPERED','SEMI_WIDE','WIDE','BALLOON')) OR
      (f.lower_group='SKIRT' AND f.lower_fit NOT IN ('H_LINE','A_LINE','FLARE')) OR
      (f.style_code<>'BASE' AND NOT EXISTS (SELECT 1 FROM dbo.STYLE st WHERE st.code=f.style_code))))
    THROW 51102, 'Invalid fit grid key.', 1;
IF EXISTS (SELECT 1 FROM dbo.STYLE WHERE code='BASE')
    THROW 51103, 'BASE is reserved for the default fit grid.', 1;
DECLARE @config NVARCHAR(MAX)=(SELECT config_json FROM dbo.RULE_VERSION WHERE id=@vid);
IF (SELECT COUNT(*) FROM OPENJSON(@config, '$.pattern'))<>595
    THROW 51104, 'Expected 595 pattern rows.', 1;
SET NOCOUNT ON;
DECLARE @expected TABLE(table_name SYSNAME PRIMARY KEY);
INSERT INTO @expected (table_name) VALUES (N'MEMBER'), (N'LOGIN_ACCOUNT'), (N'REFRESH_SESSION'), (N'STYLE'), (N'MEMBER_STYLE'), (N'CATEGORY'), (N'WEAR_ROLE'), (N'CATEGORY_ROLE'), (N'COLOR'), (N'PATTERN_TYPE'), (N'MATERIAL_TYPE'), (N'BRAND'), (N'PRODUCT'), (N'CLOTHING'), (N'CLOTHING_STYLE'), (N'CLOTHING_ROLE'), (N'CLOTHING_SEASON'), (N'IMAGE_UPLOAD'), (N'RULE_VERSION'), (N'RULE_WEIGHT'), (N'COLOR_PAIR'), (N'FIT_PAIR'), (N'REC_SESSION'), (N'REC_SEEN');
IF EXISTS (SELECT 1 FROM @expected e WHERE OBJECT_ID(N'dbo.'+QUOTENAME(e.table_name),N'U') IS NULL)
 THROW 51120, 'Missing table.', 1;
DECLARE @indexes TABLE(table_name SYSNAME, index_name SYSNAME);
INSERT INTO @indexes (table_name,index_name) VALUES (N'IMAGE_UPLOAD',N'IX_IMAGE_UPLOAD_clothing_id'), (N'RULE_VERSION',N'IX_RULE_VERSION_active'), (N'COLOR',N'IX_COLOR_quick_order'), (N'CLOTHING',N'IX_CLOTHING_member_id_category_id_id'), (N'CLOTHING',N'IX_CLOTHING_member_id_color_id_id'), (N'CLOTHING_STYLE',N'IX_CLOTHING_STYLE_style_id_clothing_id'), (N'CLOTHING_SEASON',N'IX_CLOTHING_SEASON_season_code_clothing_id'), (N'LOGIN_ACCOUNT',N'IX_LOGIN_ACCOUNT_member_id'), (N'REFRESH_SESSION',N'IX_REFRESH_SESSION_member_id_family_id'), (N'REFRESH_SESSION',N'IX_REFRESH_SESSION_member_id_expires_at'), (N'IMAGE_UPLOAD',N'IX_IMAGE_UPLOAD_state_expires_at'), (N'REC_SESSION',N'IX_REC_SESSION_expires_at'), (N'BRAND',N'IX_BRAND_name'), (N'PRODUCT',N'IX_PRODUCT_search'), (N'CLOTHING',N'IX_CLOTHING_product');
IF EXISTS (SELECT 1 FROM @indexes e WHERE NOT EXISTS (SELECT 1 FROM sys.indexes i WHERE
 i.object_id=OBJECT_ID(N'dbo.'+QUOTENAME(e.table_name)) AND i.name=e.index_name AND i.is_disabled=0))
 THROW 51121, 'Missing or disabled application index.', 1;
IF EXISTS (SELECT 1 FROM sys.foreign_keys f JOIN @expected e ON f.parent_object_id=OBJECT_ID(N'dbo.'+QUOTENAME(e.table_name)))
 THROW 51122, 'Unexpected physical relationship constraint.', 1;
IF EXISTS (SELECT 1 FROM (
SELECT rule_name, issue_count FROM (
SELECT 'LOGIN_ACCOUNT.member_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[LOGIN_ACCOUNT] c WHERE c.[member_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MEMBER] p WHERE p.id=c.[member_id])
UNION ALL
SELECT 'REFRESH_SESSION.member_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[REFRESH_SESSION] c WHERE c.[member_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MEMBER] p WHERE p.id=c.[member_id])
UNION ALL
SELECT 'MEMBER_STYLE.member_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[MEMBER_STYLE] c WHERE c.[member_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MEMBER] p WHERE p.id=c.[member_id])
UNION ALL
SELECT 'MEMBER_STYLE.style_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[MEMBER_STYLE] c WHERE c.[style_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[STYLE] p WHERE p.id=c.[style_id])
UNION ALL
SELECT 'CATEGORY.parent_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CATEGORY] c WHERE c.[parent_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CATEGORY] p WHERE p.id=c.[parent_id] AND p.depth=c.depth-1)
UNION ALL
SELECT 'CATEGORY_ROLE.category_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CATEGORY_ROLE] c WHERE c.[category_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CATEGORY] p WHERE p.id=c.[category_id] AND p.depth=3)
UNION ALL
SELECT 'CATEGORY_ROLE.role_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CATEGORY_ROLE] c WHERE c.[role_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[WEAR_ROLE] p WHERE p.id=c.[role_id])
UNION ALL
SELECT 'CLOTHING.member_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[member_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MEMBER] p WHERE p.id=c.[member_id])
UNION ALL
SELECT 'CLOTHING.category_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[category_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CATEGORY] p WHERE p.id=c.[category_id] AND p.depth=3)
UNION ALL
SELECT 'CLOTHING.color_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[color_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[COLOR] p WHERE p.id=c.[color_id])
UNION ALL
SELECT 'CLOTHING.secondary_color_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[secondary_color_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[COLOR] p WHERE p.id=c.[secondary_color_id])
UNION ALL
SELECT 'CLOTHING.pattern_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[pattern_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[PATTERN_TYPE] p WHERE p.id=c.[pattern_id])
UNION ALL
SELECT 'CLOTHING.material_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[material_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MATERIAL_TYPE] p WHERE p.id=c.[material_id])
UNION ALL
SELECT 'CLOTHING.secondary_material_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[secondary_material_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MATERIAL_TYPE] p WHERE p.id=c.[secondary_material_id])
UNION ALL
SELECT 'CLOTHING_STYLE.clothing_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING_STYLE] c WHERE c.[clothing_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CLOTHING] p WHERE p.id=c.[clothing_id])
UNION ALL
SELECT 'CLOTHING_STYLE.style_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING_STYLE] c WHERE c.[style_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[STYLE] p WHERE p.id=c.[style_id])
UNION ALL
SELECT 'CLOTHING_ROLE.clothing_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING_ROLE] c WHERE c.[clothing_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CLOTHING] p WHERE p.id=c.[clothing_id])
UNION ALL
SELECT 'CLOTHING_ROLE.role_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING_ROLE] c WHERE c.[role_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[WEAR_ROLE] p WHERE p.id=c.[role_id])
UNION ALL
SELECT 'CLOTHING_SEASON.clothing_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING_SEASON] c WHERE c.[clothing_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CLOTHING] p WHERE p.id=c.[clothing_id])
UNION ALL
SELECT 'IMAGE_UPLOAD.member_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[IMAGE_UPLOAD] c WHERE c.[member_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MEMBER] p WHERE p.id=c.[member_id])
UNION ALL
SELECT 'IMAGE_UPLOAD.clothing_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[IMAGE_UPLOAD] c WHERE c.[clothing_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CLOTHING] p WHERE p.id=c.[clothing_id] AND p.member_id=c.member_id)
UNION ALL
SELECT 'RULE_WEIGHT.version_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[RULE_WEIGHT] c WHERE c.[version_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[RULE_VERSION] p WHERE p.id=c.[version_id])
UNION ALL
SELECT 'COLOR_PAIR.version_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[COLOR_PAIR] c WHERE c.[version_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[RULE_VERSION] p WHERE p.id=c.[version_id])
UNION ALL
SELECT 'COLOR_PAIR.color_a_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[COLOR_PAIR] c WHERE c.[color_a_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[COLOR] p WHERE p.id=c.[color_a_id])
UNION ALL
SELECT 'COLOR_PAIR.color_b_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[COLOR_PAIR] c WHERE c.[color_b_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[COLOR] p WHERE p.id=c.[color_b_id])
UNION ALL
SELECT 'FIT_PAIR.version_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[FIT_PAIR] c WHERE c.[version_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[RULE_VERSION] p WHERE p.id=c.[version_id])
UNION ALL
SELECT 'REC_SESSION.member_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[REC_SESSION] c WHERE c.[member_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MEMBER] p WHERE p.id=c.[member_id])
UNION ALL
SELECT 'REC_SESSION.version_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[REC_SESSION] c WHERE c.[version_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[RULE_VERSION] p WHERE p.id=c.[version_id])
UNION ALL
SELECT 'REC_SEEN.session_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[REC_SEEN] c WHERE c.[session_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[REC_SESSION] p WHERE p.id=c.[session_id])
UNION ALL
SELECT 'CLOTHING.product_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[CLOTHING] c WHERE c.[product_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[PRODUCT] p WHERE p.id=c.[product_id])
UNION ALL
SELECT 'PRODUCT.brand_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[PRODUCT] c WHERE c.[brand_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[BRAND] p WHERE p.id=c.[brand_id])
UNION ALL
SELECT 'PRODUCT.category_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[PRODUCT] c WHERE c.[category_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[CATEGORY] p WHERE p.id=c.[category_id] AND p.depth=3)
UNION ALL
SELECT 'PRODUCT.color_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[PRODUCT] c WHERE c.[color_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[COLOR] p WHERE p.id=c.[color_id])
UNION ALL
SELECT 'PRODUCT.material_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[PRODUCT] c WHERE c.[material_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MATERIAL_TYPE] p WHERE p.id=c.[material_id])
UNION ALL
SELECT 'PRODUCT.secondary_material_id' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[PRODUCT] c WHERE c.[secondary_material_id] IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.[MATERIAL_TYPE] p WHERE p.id=c.[secondary_material_id])
UNION ALL
SELECT 'CLOTHING_ROLE.allowed' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.CLOTHING_ROLE r JOIN dbo.CLOTHING c ON c.id=r.clothing_id WHERE NOT EXISTS (SELECT 1 FROM dbo.CATEGORY_ROLE a WHERE a.category_id=c.category_id AND a.role_id=r.role_id)
UNION ALL
SELECT 'CLOTHING.role_missing' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.CLOTHING c WHERE NOT EXISTS (SELECT 1 FROM dbo.CLOTHING_ROLE r WHERE r.clothing_id=c.id)
UNION ALL
SELECT 'CATEGORY.default_role' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.CATEGORY c WHERE c.depth=3 AND NOT EXISTS (SELECT 1 FROM dbo.CATEGORY_ROLE r WHERE r.category_id=c.id AND r.is_default=1)
UNION ALL
SELECT 'CLOTHING.upload' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.CLOTHING c LEFT JOIN dbo.IMAGE_UPLOAD u ON u.clothing_id=c.id WHERE (c.image_type='UPLOAD' AND u.id IS NULL) OR (c.image_type<>'UPLOAD' AND u.id IS NOT NULL)
UNION ALL
SELECT 'FIT_PAIR.style_code' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.FIT_PAIR f WHERE f.style_code<>'BASE' AND NOT EXISTS (SELECT 1 FROM dbo.STYLE s WHERE s.code=f.style_code)
UNION ALL
SELECT 'MEMBER.account' AS rule_name, COUNT_BIG(*) AS issue_count FROM dbo.[MEMBER] m WHERE m.status='ACTIVE' AND NOT EXISTS (SELECT 1 FROM dbo.LOGIN_ACCOUNT a WHERE a.member_id=m.id)
UNION ALL
SELECT 'RULE_VERSION.active', CAST(1 AS BIGINT) WHERE (SELECT COUNT(*) FROM dbo.RULE_VERSION WHERE active=1)<>1
UNION ALL
SELECT 'RULE_WEIGHT.total',COUNT_BIG(*) FROM dbo.RULE_VERSION v
 WHERE v.published_at IS NOT NULL AND ((SELECT COUNT(*) FROM dbo.RULE_WEIGHT w WHERE w.version_id=v.id)<>7
 OR (SELECT SUM(w.points) FROM dbo.RULE_WEIGHT w WHERE w.version_id=v.id)<>100)
UNION ALL
SELECT 'REC_SESSION.unpublished',COUNT_BIG(*) FROM dbo.REC_SESSION r
 JOIN dbo.RULE_VERSION v ON r.version_id=v.id WHERE v.published_at IS NULL
) audit_result WHERE issue_count>0
) AS failures)
 THROW 51123, 'Logical reference check failed. Run 04-audit.sql for details.', 1;
SELECT 'PASS' AS initial_catalog;
