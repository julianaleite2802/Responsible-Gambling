-- select * from nsx_data_analytics.tmp_fk.tbl_jogo_responsavel

- variabilidade na quantidade de apostas em cassino ≤ 267 apostas.
- variabilidade na quantidade de apostas em sportsbook  > 11,5 apostas.
- média de quantidade de apostas por dia ativo (no dia que o usuário apostou, quantas apostas ele fez) em cassino > 1,16.

/*WITH base AS (
  SELECT
  customer_id , 
  cpf,
  casino_variabilidade_quantidade_apostas,
    sportsbooks_variabilidade_quantidade_apostas,
    casino_media_quantidade_apostas_por_dia_ativo,
    CASE
      WHEN casino_variabilidade_quantidade_apostas <= 267
           AND sportsbooks_variabilidade_quantidade_apostas > 11.5
           AND casino_media_quantidade_apostas_por_dia_ativo > 1.16
      THEN 1 ELSE 0
    END AS regra_2
  FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel
)
SELECT
customer_id ,
cpf,
casino_variabilidade_quantidade_apostas,
  sportsbooks_variabilidade_quantidade_apostas,
  casino_media_quantidade_apostas_por_dia_ativo,
  regra_2
FROM base
WHERE regra_2 = 1;*/

SELECT 
  COUNT(*) AS total_regra_2
FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel
WHERE 
  casino_variabilidade_quantidade_apostas <= 267
  AND sportsbooks_variabilidade_quantidade_apostas > 11.5
  AND casino_media_quantidade_apostas_por_dia_ativo > 1.16;



