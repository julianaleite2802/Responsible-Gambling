/*WITH
-- 491 já filtrados
novos AS (
  SELECT DISTINCT REGEXP_REPLACE(cpf_limpo::varchar,'[^0-9]','') AS cpf
  FROM nsx_data_analytics.tmp_fk.tabela_novos_cpfs_filtrada
),

-- normalizações das tabelas de exclusão
amr AS (
  SELECT DISTINCT REGEXP_REPLACE(cpf::varchar,'[^0-9]','') AS cpf
  FROM nsx_data_analytics.tmp_fk.tbl_amostra_modelo_jogo_responsavel
),
autoex AS (
  SELECT DISTINCT REGEXP_REPLACE(cpf_padronizado::varchar,'[^0-9]','') AS cpf
  FROM nsx_data_analytics.tmp_fk.flag_autoexclusao_ludopatia
),

-- base grande normalizada
jogo AS (
  SELECT DISTINCT REGEXP_REPLACE(cpf::varchar,'[^0-9]','') AS cpf
  FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel
  WHERE cpf IS NOT NULL
    AND REGEXP_REPLACE(cpf::varchar,'[^0-9]','') <> ''
),

-- candidatos = não testados, sem autoexclusão, e não estão nos 491
candidatos AS (
  SELECT j.cpf
  FROM jogo j
  LEFT JOIN amr    a USING (cpf)
  LEFT JOIN autoex x USING (cpf)
  LEFT JOIN novos  n USING (cpf)
  WHERE a.cpf IS NULL AND x.cpf IS NULL AND n.cpf IS NULL
  QUALIFY ROW_NUMBER() OVER (ORDER BY RANDOM()) <= 500
),

final AS (
  SELECT cpf AS cpf_final FROM novos
  UNION ALL
  SELECT cpf AS cpf_final FROM candidatos
)
SELECT * FROM final;*/


