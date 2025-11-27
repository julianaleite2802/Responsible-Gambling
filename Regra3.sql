/*WITH base AS (
  SELECT
    customer_id,
    cpf,
    casino_tamanho_media_aposta,
    casino_variabilidade_quantidade_apostas,
    CASE
      WHEN casino_tamanho_media_aposta > 0.87
           AND casino_variabilidade_quantidade_apostas > 4394
      THEN 1 ELSE 0
    END AS regra_3
  FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel
)
SELECT
  customer_id,
  cpf,
  casino_tamanho_media_aposta,
  casino_variabilidade_quantidade_apostas,
  regra_3
FROM base
WHERE regra_3 = 1;*/

SELECT 
  COUNT(*) AS total_regra_3
FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel
WHERE 
  casino_tamanho_media_aposta > 0.87
  AND casino_variabilidade_quantidade_apostas > 4394;


