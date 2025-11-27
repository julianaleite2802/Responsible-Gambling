
WITH
-- normaliza as tabelas de referência
amr AS (
  SELECT DISTINCT REGEXP_REPLACE(cpf::varchar,'[^0-9]','') AS cpf
  FROM nsx_data_analytics.tmp_fk.tbl_amostra_modelo_jogo_responsavel
),
autoex AS (
  SELECT DISTINCT REGEXP_REPLACE(cpf_padronizado::varchar,'[^0-9]','') AS cpf
  FROM nsx_data_analytics.tmp_fk.flag_autoexclusao_ludopatia
),
novos AS (
  SELECT DISTINCT REGEXP_REPLACE(cpf_limpo::varchar,'[^0-9]','') AS cpf
  FROM nsx_data_analytics.tmp_fk.tabela_novos_cpfs_filtrada
),
jogo AS (
  SELECT DISTINCT REGEXP_REPLACE(cpf::varchar,'[^0-9]','') AS cpf
  FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel
  WHERE cpf IS NOT NULL
    AND REGEXP_REPLACE(cpf::varchar,'[^0-9]','') <> ''
)
-- seleciona apenas os “novos de verdade”
SELECT j.cpf
FROM jogo j
LEFT JOIN amr   a ON a.cpf  = j.cpf
LEFT JOIN autoex x ON x.cpf = j.cpf
LEFT JOIN novos n ON n.cpf  = j.cpf
WHERE a.cpf IS NULL      -- nunca usados no modelo
  AND x.cpf IS NULL      -- nunca pediram autoexclusão
  AND n.cpf IS NULL      -- não estão nos 491 já escolhidos
ORDER BY RANDOM()
LIMIT 500;


