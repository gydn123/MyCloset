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
) audit_result WHERE issue_count>0 ORDER BY rule_name;
