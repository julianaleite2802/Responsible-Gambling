WITH 
-- 1️⃣ CPFs que você quer testar
cpfs_teste AS (
    SELECT DISTINCT cpf_final AS cpf
    FROM nsx_data_analytics.tmp_fk.tabela_final_cpfs_teste
),

-- 2️⃣ Junta com os dados completos desses CPFs
dados_teste AS (
    SELECT 
        j.*
    FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel AS j
    INNER JOIN cpfs_teste AS c
        ON REGEXP_REPLACE(j.cpf::varchar, '[^0-9]', '') = REGEXP_REPLACE(c.cpf::varchar, '[^0-9]', '')
),

-- 3️⃣ Aplica as 3 regras de risco
regras_aplicadas AS (
    SELECT
        j.cpf,

        CASE 
            WHEN j.casino_variabilidade_quantidade_apostas > 267
                 AND j.casino_variabilidade_quantidade_apostas <= 4394
                 AND j.casino_valor_apostado >= 0.87
                 AND j.trajetoria_valor_apostado_casino IN ('stable', 'increasing')
            THEN 1 ELSE 0
        END AS flag_regra_1,

        CASE 
            WHEN j.casino_variabilidade_quantidade_apostas <= 267
                 AND j.sportsbooks_variabilidade_quantidade_apostas > 11.5
                 AND j.casino_media_quantidade_apostas_por_dia_ativo > 1.16
            THEN 1 ELSE 0
        END AS flag_regra_2,

        CASE 
            WHEN j.casino_valor_apostado > 0.87
                 AND j.casino_variabilidade_quantidade_apostas > 4394
            THEN 1 ELSE 0
        END AS flag_regra_3

    FROM dados_teste AS j
),

-- 4️⃣ Calcula o score final com base nas regras ativadas
score_final AS (
    SELECT
        cpf,
        flag_regra_1,
        flag_regra_2,
        flag_regra_3,
        CASE 
            WHEN flag_regra_1 = 0 AND flag_regra_2 = 0 AND flag_regra_3 = 0 THEN 0
            WHEN flag_regra_2 = 1 AND flag_regra_1 = 0 AND flag_regra_3 = 0 THEN 0.93
            WHEN flag_regra_1 = 1 OR flag_regra_3 = 1 THEN 1.00
            ELSE 0
        END AS score_predisposicao
    FROM regras_aplicadas
)

-- 5️⃣ Resultado final
SELECT *
FROM score_final
ORDER BY score_predisposicao DESC;

/*WITH cpfs_teste AS (
  SELECT DISTINCT cpf_final AS cpf
  FROM nsx_data_analytics.tmp_fk.tabela_final_cpfs_teste
),
dados_teste AS (
  SELECT j.*
  FROM nsx_data_analytics.tmp_fk.tbl_jogo_responsavel j
  JOIN cpfs_teste c
    ON REGEXP_REPLACE(j.cpf::varchar,'[^0-9]','') = REGEXP_REPLACE(c.cpf::varchar,'[^0-9]','')
),
regras AS (
  SELECT
    j.cpf,
    CASE WHEN casino_variabilidade_quantidade_apostas > 267
              AND casino_variabilidade_quantidade_apostas <= 4394
              AND casino_valor_apostado >= 0.87
              AND trajetoria_valor_apostado_casino IN ('stable','increasing')
         THEN 1 ELSE 0 END AS flag_regra_1,
    CASE WHEN casino_variabilidade_quantidade_apostas <= 267
              AND sportsbooks_variabilidade_quantidade_apostas > 11.5
              AND casino_media_quantidade_apostas_por_dia_ativo > 1.16
         THEN 1 ELSE 0 END AS flag_regra_2,
    CASE WHEN casino_valor_apostado > 0.87
              AND casino_variabilidade_quantidade_apostas > 4394
         THEN 1 ELSE 0 END AS flag_regra_3
  FROM dados_teste j
)
SELECT
  COUNT(*)                                        AS total_usuarios,      -- deve dar 942
  SUM(flag_regra_1)                               AS ativa_regra_1,
  SUM(flag_regra_2)                               AS ativa_regra_2,
  SUM(flag_regra_3)                               AS ativa_regra_3
FROM regras;*/


